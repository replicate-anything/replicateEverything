#' Package-backed replication helpers
#'
#' @name package_replication
#' @keywords internal
NULL

#' Whether replication metadata refers to an installed R package
#'
#' @param meta Parsed replication.yml contents.
#' @return Logical.
#' @keywords internal
is_package_replication <- function(meta) {
  pkg <- meta$paper$package %||% NULL
  if (is.null(pkg) || !nzchar(as.character(pkg[[1]]))) {
    return(FALSE)
  }
  # Yaml is the contract: file-path `code:` values use the standard study
  # runner even when the repo also has DESCRIPTION / paper.package.
  if (yaml_meta_uses_file_code_paths(meta)) {
    return(FALSE)
  }
  TRUE
}

#' Whether any yaml step `code:` value is a file path
#'
#' File paths contain `/` or a script extension (`.R`, `.do`, `.py`, `.ipynb`).
#' Bare function names (legacy package yaml) return `FALSE`.
#' @keywords internal
yaml_meta_uses_file_code_paths <- function(meta) {
  steps <- meta$steps %||% meta$replications %||% list()
  if (!length(steps)) {
    return(FALSE)
  }
  any(vapply(steps, function(step) {
    code <- as.character(step$code[[1]] %||% step$code %||% "")
    yaml_code_is_file_path(code)
  }, logical(1)))
}

#' @keywords internal
yaml_code_is_file_path <- function(code) {
  code <- as.character(code[[1]] %||% "")
  if (!nzchar(code)) {
    return(FALSE)
  }
  grepl("[/\\\\]", code) || grepl("\\.(R|r|do|py|ipynb)$", code)
}

#' Resolve GitHub repo slug for a package-backed replication
#'
#' Used when no local sibling package is found. Set \code{paper.package_repo}
#' or top-level \code{repo} in \code{replication.yml} (GitHub slug, e.g.
#' \code{replicate-anything/rep-10.1371-journal.pone.0278337}).
#'
#' @param meta Parsed replication.yml contents.
#' @param ctx Paper context from \code{paper_context()}.
#' @return Character repo slug.
#' @keywords internal
package_repo_slug <- function(meta, ctx) {
  from_meta <- meta$repo %||% meta$paper$package_repo %||% NULL
  if (!is.null(from_meta) && nzchar(as.character(from_meta[[1]]))) {
    return(as.character(from_meta[[1]]))
  }
  ctx$repo
}

#' Git ref for \code{remotes::install_github()}
#'
#' @param meta Parsed replication.yml contents.
#' @return Character branch, tag, or commit.
#' @keywords internal
package_repo_ref <- function(meta) {
  ref <- meta$paper$package_ref %||% meta$package_ref %||% "main"
  as.character(ref[[1]])
}

#' Whether to resolve study packages from sibling monorepo folders
#'
#' Off by default on servers; enable via \code{local.R} or
#' \code{replicateEverything.use_sibling_packages}.
#'
#' @keywords internal
sibling_packages_enabled <- function() {
  isTRUE(getOption("replicateEverything.use_sibling_packages", FALSE)) ||
    isTRUE(getOption("replicate_shiny.use_local_replicate_everything", FALSE)) ||
    !is.null(auto_detect_monorepo_root())
}

#' Count display (table/figure) entries in parsed study yaml
#'
#' Prefers unified \code{steps:}; falls back to legacy \code{replications:}.
#'
#' @param parsed Parsed yaml list.
#' @return Integer count.
#' @keywords internal
yaml_display_entry_count <- function(parsed) {
  if (is.null(parsed) || !is.list(parsed)) {
    return(0L)
  }
  steps <- parsed$steps %||% list()
  if (length(steps) > 0L) {
    return(sum(vapply(steps, function(x) {
      type <- tolower(as.character(x$type %||% ""))
      type %in% c("figure", "table")
    }, logical(1))))
  }
  reps <- parsed$replications %||% list()
  if (length(reps) == 0L) {
    return(0L)
  }
  sum(vapply(reps, function(x) {
    type <- as.character(x$type %||% "")
    type %in% c("figure", "table")
  }, logical(1)))
}

#' Probe a local path or HTTP(S) yaml URL
#'
#' Distinguishes network failure, HTTP 404/403, empty body, and parse errors
#' so callers can build specific user-facing messages.
#'
#' @param url Local path or HTTP(S) URL.
#' @return A list with \code{ok}, \code{status}, \code{status_code},
#'   \code{parsed}, and \code{parse_error}.
#' @keywords internal
yaml_url_probe <- function(url) {
  empty <- function(status, status_code = NA_integer_, parse_error = NULL) {
    list(
      ok = FALSE,
      status = status,
      status_code = status_code,
      parsed = NULL,
      parse_error = parse_error
    )
  }
  if (length(url) != 1L || is.na(url) || !nzchar(url)) {
    return(empty("empty url"))
  }
  if (!grepl("^https?://", url, ignore.case = TRUE)) {
    if (!file.exists(url)) {
      return(empty("missing (local file)"))
    }
    parsed <- tryCatch(
      yaml::read_yaml(url),
      error = function(e) e
    )
    if (inherits(parsed, "error")) {
      return(empty(
        "local file exists but yaml parse failed",
        parse_error = conditionMessage(parsed)
      ))
    }
    n <- yaml_display_entry_count(parsed)
    return(list(
      ok = TRUE,
      status = paste0("ok (local file, ", n, " display steps)"),
      status_code = NA_integer_,
      parsed = parsed,
      parse_error = NULL
    ))
  }
  resp <- tryCatch(
    httr::GET(
      url,
      httr::user_agent("replicateEverything"),
      httr::timeout(20)
    ),
    error = function(e) e
  )
  if (inherits(resp, "error")) {
    return(empty(paste0("network error: ", conditionMessage(resp))))
  }
  sc <- httr::status_code(resp)
  if (sc >= 400L) {
    hint <- if (sc %in% c(401L, 403L, 404L)) {
      " (repo missing, private, or wrong path/ref)"
    } else {
      ""
    }
    return(empty(paste0("HTTP ", sc, hint), status_code = sc))
  }
  txt <- httr::content(resp, as = "text", encoding = "UTF-8")
  if (length(txt) != 1L || !nzchar(trimws(txt))) {
    return(empty(paste0("HTTP ", sc, " but empty body"), status_code = sc))
  }
  parsed <- tryCatch(
    yaml::read_yaml(text = txt),
    error = function(e) e
  )
  if (inherits(parsed, "error")) {
    return(empty(
      paste0("HTTP ", sc, " but yaml parse failed"),
      status_code = sc,
      parse_error = conditionMessage(parsed)
    ))
  }
  n <- yaml_display_entry_count(parsed)
  list(
    ok = TRUE,
    status = paste0("ok (HTTP ", sc, ", ", n, " display steps)"),
    status_code = sc,
    parsed = parsed,
    parse_error = NULL
  )
}

#' Read yaml from an HTTP(S) URL without writing a temp file
#'
#' Avoids \code{download.file()} temp-path failures on some Shiny servers.
#'
#' @param url Character URL.
#' @return Parsed yaml list or \code{NULL}.
#' @keywords internal
read_yaml_url <- function(url) {
  probe <- yaml_url_probe(url)
  if (!isTRUE(probe$ok)) {
    return(NULL)
  }
  probe$parsed
}

#' Read text lines from a local path or HTTP(S) URL
#'
#' @param url Character URL or file path.
#' @return Character vector of lines, or empty if not found.
#' @keywords internal
read_lines_url <- function(url) {
  if (length(url) != 1L || is.na(url) || !nzchar(url)) {
    return(character(0))
  }
  if (!grepl("^https?://", url, ignore.case = TRUE)) {
    if (!file.exists(url)) {
      return(character(0))
    }
    return(readLines(url, warn = FALSE))
  }
  resp <- tryCatch(
    httr::GET(
      url,
      httr::user_agent("replicateEverything"),
      httr::timeout(20)
    ),
    error = function(e) NULL
  )
  if (is.null(resp) || httr::status_code(resp) >= 400L) {
    return(character(0))
  }
  txt <- httr::content(resp, as = "text", encoding = "UTF-8")
  if (length(txt) != 1L || !nzchar(txt)) {
    return(character(0))
  }
  strsplit(txt, "\n", fixed = TRUE)[[1]]
}

#' Raw GitHub URLs for a study package R source file
#'
#' @param name Base name without \code{.R} (e.g. \code{make_figure_1}).
#' @param repo GitHub slug.
#' @param ref Git ref.
#' @keywords internal
package_replication_code_urls <- function(name, repo, ref = "main") {
  vapply(
    c(
      paste0("inst/replication_code/", name, ".R"),
      paste0("R/", name, ".R")
    ),
    function(rel) {
      sprintf("https://raw.githubusercontent.com/%s/%s/%s", repo, ref, rel)
    },
    character(1)
  )
}

#' Read study package source from GitHub (no install required)
#'
#' @inheritParams package_replication_code_urls
#' @return Character lines or empty.
#' @keywords internal
read_package_repo_source <- function(name, repo, ref = "main") {
  for (url in package_replication_code_urls(name, repo, ref)) {
    lines <- read_lines_url(url)
    if (length(lines)) {
      return(lines)
    }
  }
  character(0)
}

#' Drop roxygen and export-alias lines from replication source for display
#'
#' @param lines Character vector.
#' @keywords internal
clean_replication_source_lines <- function(lines) {
  if (!length(lines)) {
    return(lines)
  }
  is_roxygen <- grepl("^\\s*#'", lines)
  is_alias <- grepl(
    "^\\s*(make_fig_|make_tab_|format_fig_|format_tab_)\\d+\\s*<-\\s*",
    lines
  )
  lines[!is_roxygen & !is_alias]
}

#' @keywords internal
is_package_dataset_name <- function(name) {
  is.character(name) &&
    length(name) == 1L &&
    nzchar(name) &&
    !grepl("[/\\\\]", name) &&
    !grepl("\\.[a-zA-Z0-9]+$", name)
}

#' Load a LazyData / exported object from a study package
#' @keywords internal
get_study_package_object <- function(name, package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop("Package ", package, " is not installed.", call. = FALSE)
  }
  eval(call("::", package, name), envir = parent.frame())
}

#' Package yaml step entries
#' @keywords internal
package_yaml_entries <- function(meta) {
  collect_study_step_entries(meta)
}

#' Find a prep/replication entry by id in package yaml
#' @keywords internal
find_package_yaml_entry <- function(meta, id) {
  entries <- package_yaml_entries(meta)
  match <- entries[vapply(entries, function(x) identical(x$id, id), logical(1))]
  if (length(match) == 0) {
    stop("Replication ", id, " not found in package replication.yml.", call. = FALSE)
  }
  match[[1]]
}

#' Read make_*/prep source from an installed study package
#' @keywords internal
read_installed_package_source <- function(name, package) {
  inst_path <- system.file("replication_code", paste0(name, ".R"), package = package)
  if (nzchar(inst_path) && file.exists(inst_path)) {
    return(readLines(inst_path, warn = FALSE))
  }
  if (requireNamespace(package, quietly = TRUE)) {
    dev_path <- file.path(
      getNamespaceInfo(asNamespace(package), "path"),
      "R",
      paste0(name, ".R")
    )
    if (file.exists(dev_path)) {
      return(readLines(dev_path, warn = FALSE))
    }
  }
  character(0)
}

#' Run a package-backed replication via study make_*/format_* (or legacy wrapper)
#'
#' Prefers a legacy study-package `run_replication()` only when present.
#' New study packages should not ship that verb — this function calls
#' exported `make_*` / `format_*` (and prep helpers) from the package namespace.
#'
#' @param package Study package name.
#' @param id Replication id from yaml.
#' @param meta Optional parsed package yaml (defaults to installed yaml).
#' @param install_deps Ignored for native runs; passed to legacy wrappers.
#' @return Analysis or display object (format_* applied when declared).
#' @keywords internal
run_package_replication <- function(package, id, meta = NULL, install_deps = FALSE) {
  package <- as.character(package[[1]])
  if (!replication_package_usable(package)) {
    stop("Replication package ", package, " is not installed.", call. = FALSE)
  }
  ns <- asNamespace(package)
  if (exists("run_replication", envir = ns, inherits = FALSE)) {
    return(call_replication_package(package, "run_replication", id, install_deps = install_deps))
  }

  if (is.null(meta)) {
    meta <- read_package_replication_meta(package)
  }
  entry <- find_package_yaml_entry(meta, id)

  make_name <- entry$code
  if (is.null(make_name) || !nzchar(as.character(make_name[[1]] %||% make_name))) {
    stop("Step '", entry$id %||% id, "' must declare code: (analysis function name).", call. = FALSE)
  }
  make_name <- as.character(make_name[[1]] %||% make_name)
  if (!exists(make_name, envir = ns, inherits = FALSE, mode = "function")) {
    stop(
      "Function ", make_name, " not found in package ", package, ".",
      call. = FALSE
    )
  }
  make_fn <- get(make_name, mode = "function", envir = ns)

  data_names <- entry$data
  if (is.null(data_names)) {
    obj <- make_fn()
  } else if (length(data_names) == 1L) {
    if (is_package_dataset_name(data_names[[1]])) {
      dataset <- get_study_package_object(data_names[[1]], package)
      obj <- make_fn(dataset)
    } else {
      obj <- make_fn(data_names[[1]])
    }
  } else {
    args <- lapply(data_names, function(nm) {
      if (is_package_dataset_name(nm)) {
        get_study_package_object(nm, package)
      } else {
        nm
      }
    })
    if (identical(make_name, "make_table_2")) {
      names(args) <- c("survey", "labels")
    }
    obj <- do.call(make_fn, args)
  }

  fmt_name <- entry$format %||% NULL
  if (is.null(fmt_name) || !nzchar(as.character(fmt_name[[1]]))) {
    return(obj)
  }
  fmt_name <- as.character(fmt_name[[1]])
  if (!exists(fmt_name, envir = ns, inherits = FALSE, mode = "function")) {
    stop(
      "Format function ", fmt_name, " not found in package ", package, ".",
      call. = FALSE
    )
  }
  get(fmt_name, mode = "function", envir = ns)(obj)
}

#' Build get_code output for a package-backed study from remote source
#'
#' @param meta Parsed replication metadata (with replications list).
#' @param ctx Paper context.
#' @param what Replication id.
#' @param package R package name.
#' @keywords internal
get_code_from_package_repo <- function(
  meta,
  ctx,
  what,
  package,
  mode = c("definitions", "run")
) {
  mode <- match.arg(mode)
  entry <- find_replication_entry(meta, what)
  source_name <- as.character(entry$code[[1]] %||% entry$code %||% "")
  if (!nzchar(source_name)) {
    stop("Step '", what, "' must declare code:.", call. = FALSE)
  }

  repo <- package_repo_slug(meta, ctx)
  ref <- package_repo_ref(meta)
  source_lines <- clean_replication_source_lines(
    read_installed_package_source(source_name, package)
  )
  if (!length(source_lines)) {
    source_lines <- clean_replication_source_lines(
      read_package_repo_source(source_name, repo, ref)
    )
  }
  if (!length(source_lines)) {
    stop(
      "Could not read ", source_name, " from installed package ", package,
      " or package repo ", repo, " (ref: ", ref,
      "). Tried inst/replication_code/ and R/.",
      call. = FALSE
    )
  }

  header <- c(
    paste0("# Replication: ", what),
    if (!is.null(entry$label) && nzchar(entry$label)) paste0("# ", entry$label) else NULL,
    if (!is.null(entry$description) && nzchar(entry$description)) {
      paste0("# ", entry$description)
    } else {
      NULL
    },
    ""
  )
  header <- header[!vapply(header, is.null, logical(1))]

  deps <- meta$paper$dependencies %||% list()
  dep_lines <- vapply(deps, function(x) {
    pkg <- as.character(x)
    if (length(pkg) != 1L || !nzchar(pkg)) return("")
    paste0("library(", pkg, ")")
  }, character(1))
  dep_lines <- dep_lines[nzchar(dep_lines)]

  setup_lines <- c(
    paste0(
      "library(", package, ")",
      "  # make_*, format_*, helpers, and packaged data"
    ),
    dep_lines,
    ""
  )

  data_names <- entry$data
  data_lines <- character(0)
  if (!is.null(data_names)) {
    if (length(data_names) == 1L && is_package_dataset_name(data_names[[1]])) {
      nm <- data_names[[1]]
      data_lines <- c(paste0(nm, " <- ", package, "::", nm), "")
    } else if (length(data_names) == 1L) {
      data_lines <- c(paste0("# data: ", data_names[[1]]), "")
    } else {
      arg_names <- if (identical(as.character(entry$code[[1]] %||% entry$code), "make_table_2")) {
        c("survey", "labels")
      } else {
        as.character(data_names)
      }
      for (i in seq_along(data_names)) {
        data_lines <- c(
          data_lines,
          paste0(arg_names[[i]], " <- ", package, "::", data_names[[i]])
        )
      }
      data_lines <- c(data_lines, "")
    }
  }

  make_fn <- as.character(entry$code[[1]] %||% entry$code %||% "")
  if (!nzchar(make_fn)) {
    stop("Step must declare code:.", call. = FALSE)
  }
  fmt <- entry$format %||% NULL
  call_line <- if (is.null(data_names)) {
    paste0(make_fn, "()")
  } else if (length(data_names) == 1L && is_package_dataset_name(data_names[[1]])) {
    paste0(make_fn, "(", data_names[[1]], ")")
  } else if (identical(make_fn, "make_table_2")) {
    paste0(
      make_fn,
      "(survey = ", data_names[[1]], ", labels = ", data_names[[2]], ")"
    )
  } else {
    paste0(make_fn, "(", paste(data_names, collapse = ", "), ")")
  }
  run_lines <- c(paste0("obj <- ", call_line))
  if (!is.null(fmt) && nzchar(fmt)) {
    run_lines <- c(run_lines, paste0("obj <- ", fmt, "(obj)"))
  }
  run_lines <- c(run_lines, "obj")

  out <- c(
    header,
    setup_lines,
    data_lines,
    paste0("# --- ", source_name, ".R (from ", repo, ") ---"),
    source_lines
  )
  if (identical(mode, "run")) {
    out <- c(
      out,
      "",
      "# --- run (from replication.yml) ---",
      run_lines
    )
  }
  out
}

#' Download a registry or package file to a temp path
#'
#' Uses \code{httr} for HTTP(S) URLs to avoid \code{download.file()} temp-path
#' failures on some Shiny servers.
#'
#' @param url HTTP(S) URL or local path.
#' @return Character path to temp file.
#' @keywords internal
download_registry_file <- function(url) {
  if (length(url) != 1L || is.na(url) || !nzchar(url)) {
    stop("Invalid download URL.", call. = FALSE)
  }
  ext <- tools::file_ext(sub(".*\\.", "", basename(url)))
  if (!nzchar(ext)) {
    ext <- "txt"
  }
  tmp <- tempfile(fileext = paste0(".", ext))
  if (grepl("^https?://", url, ignore.case = TRUE)) {
    resp <- tryCatch(
      httr::GET(
        url,
        httr::user_agent("replicateEverything"),
        httr::timeout(20)
      ),
      error = function(e) NULL
    )
    if (!is.null(resp) && httr::status_code(resp) < 400L) {
      writeBin(httr::content(resp, as = "raw"), tmp)
      return(tmp)
    }
  }
  utils::download.file(url, tmp, quiet = TRUE, mode = "wb")
  tmp
}

#' Raw GitHub URLs for a study package \code{replication.yml}
#'
#' @param repo GitHub slug \code{org/repo}.
#' @param ref Branch or tag.
#' @return Character vector of raw URLs (tried in order).
#' @keywords internal
package_replication_yaml_urls <- function(repo, ref = "main") {
  unique(c(
    sprintf("https://raw.githubusercontent.com/%s/%s/replication.yml", repo, ref),
    sprintf("https://raw.githubusercontent.com/%s/%s/inst/replication.yml", repo, ref)
  ))
}

#' Convert a raw GitHub URL to a browseable \code{/blob/} link
#'
#' @param url Raw \code{raw.githubusercontent.com} URL.
#' @return Browse URL or original \code{url}.
#' @keywords internal
raw_to_github_browse <- function(url) {
  if (length(url) != 1L || !nzchar(url) || !grepl("^https://raw\\.githubusercontent\\.com/", url)) {
    return(url)
  }
  rest <- sub("^https://raw\\.githubusercontent\\.com/", "", url)
  parts <- strsplit(rest, "/", fixed = TRUE)[[1]]
  if (length(parts) < 4L) {
    return(url)
  }
  paste0(
    "https://github.com/", parts[[1]], "/", parts[[2]],
    "/blob/", parts[[3]], "/",
    paste(parts[-(1:3)], collapse = "/")
  )
}

#' Probe a yaml URL and return a short status string
#'
#' @param url Local path or HTTP(S) URL.
#' @keywords internal
yaml_url_status <- function(url) {
  yaml_url_probe(url)$status
}

#' Fetch \code{replication.yml} from a study package GitHub repo
#'
#' Lets the app list tables/figures without installing the package.
#'
#' @param meta Parsed registry stub or package metadata.
#' @param ctx Paper context from \code{paper_context()}.
#' @return Parsed yaml list or \code{NULL}.
#' @keywords internal
fetch_package_replication_yaml <- function(meta, ctx) {
  repo <- package_repo_slug(meta, ctx)
  if (length(repo) != 1L || is.na(repo) || !nzchar(repo)) {
    return(NULL)
  }
  if (identical(repo, "replicate-anything/registry")) {
    return(NULL)
  }
  ref <- package_repo_ref(meta)
  for (meta_url in package_replication_yaml_urls(repo, ref)) {
    parsed <- read_yaml_url(meta_url)
    if (!is.null(parsed)) {
      return(parsed)
    }
  }
  NULL
}

#' Report where the replication index was sought (for debugging Shiny)
#'
#' When a package-backed study lists no tables/figures, this shows which
#' \code{replication.yml} URLs were checked. The study index should come from
#' the package repo (e.g.
#' \code{replicate-anything/rep-10.1371-journal.pone.0278337}), not only the
#' registry stub under \code{studies/<folder>.yml}.
#'
#' @param doi Character DOI.
#' @param repo Optional registry repo slug from \code{index.csv}.
#' @param folder Optional registry folder name.
#' @return A list with \code{registry_sources}, \code{package_sources}, etc.
#'
#' @examples
#' \dontrun{
#' replication_index_diagnostics("10.1177/00491241211036161")
#' }
#'
#' @keywords internal
replication_index_diagnostics <- function(doi, repo = NULL, folder = NULL) {
  doi <- normalize_doi(doi)
  ctx <- paper_context(doi, repo = repo, folder = folder)

  source_entry <- function(label, url) {
    list(
      label = label,
      url = url,
      browse_url = if (grepl("^https?://", url)) raw_to_github_browse(url) else url,
      status = yaml_url_status(url)
    )
  }

  registry_sources <- list()
  stub_path <- ctx$registry_stub_path %||% NULL
  if (!is.null(stub_path) && file.exists(stub_path)) {
    registry_sources[[length(registry_sources) + 1L]] <- source_entry(
      "local registry stub",
      stub_path
    )
  }
  registry_raw <- registry_study_yaml_url(ctx$folder)
  registry_sources[[length(registry_sources) + 1L]] <- source_entry(
    "registry stub (GitHub)",
    registry_raw
  )

  stub <- NULL
  for (src in registry_sources) {
    if (grepl("^ok", src$status)) {
      if (grepl("^https?://", src$url)) {
        stub <- read_yaml_url(src$url)
      } else if (file.exists(src$url)) {
        stub <- tryCatch(yaml::read_yaml(src$url), error = function(e) NULL)
      }
      if (!is.null(stub)) {
        break
      }
    }
  }
  if (is.null(stub)) {
    stub <- read_yaml_url(registry_raw)
  }

  package_sources <- list()
  study_sources <- list()
  package_repo <- NULL
  package_ref <- "main"
  study_repo <- NULL
  study_ref <- "main"
  replications_found <- 0L
  is_package_study <- !is.null(stub) && is_package_replication(stub)
  is_folder_study <- !is.null(stub) && is_folder_study_replication(stub, ctx)

  if (is_package_study) {
    package_repo <- package_repo_slug(stub, ctx)
    package_ref <- package_repo_ref(stub)
    for (pkg_url in package_replication_yaml_urls(package_repo, package_ref)) {
      package_sources[[length(package_sources) + 1L]] <- source_entry(
        "study package replication.yml",
        pkg_url
      )
    }
    pkg_meta <- fetch_package_replication_yaml(stub, ctx)
    if (!is.null(pkg_meta)) {
      replications_found <- length(folder_display_replications(pkg_meta))
    }
  } else if (is_folder_study) {
    study_repo <- study_repo_slug(stub, ctx)
    study_ref <- study_repo_ref(stub)
    for (study_url in folder_study_yaml_urls(study_repo, study_ref)) {
      study_sources[[length(study_sources) + 1L]] <- source_entry(
        "study repo replication.yml",
        study_url
      )
    }
    study_meta <- fetch_folder_study_replication_yaml(stub, ctx)
    if (!is.null(study_meta)) {
      replications_found <- length(folder_display_replications(study_meta))
    } else if (!is.null(stub)) {
      replications_found <- length(folder_display_replications(stub))
    }
  } else if (!is.null(stub)) {
    replications_found <- length(folder_display_replications(stub))
  }

  list(
    doi = doi,
    folder = ctx$folder,
    registry_repo = DEFAULT_REGISTRY_REPO,
    package_repo = package_repo,
    package_ref = package_ref,
    study_repo = study_repo,
    study_ref = study_ref,
    is_package_study = is_package_study,
    is_folder_study = is_folder_study,
    replications_found = replications_found,
    registry_sources = registry_sources,
    package_sources = package_sources,
    study_sources = study_sources
  )
}

#' Folder names to check when locating a sibling replication package
#'
#' @param package R package name.
#' @param meta Parsed replication.yml contents.
#' @param ctx Paper context from \code{paper_context()}.
#' @return Character vector of folder names (no duplicates).
#' @keywords internal
package_folder_candidates <- function(package, meta, ctx) {
  explicit <- c(
    meta$paper$package_folder %||% NULL,
    meta$paper$package_path %||% NULL,
    meta$package_folder %||% NULL
  )
  explicit <- vapply(explicit, function(x) {
    if (is.null(x)) return("")
    as.character(x[[1]])
  }, character(1))
  explicit <- explicit[nzchar(explicit)]

  derived <- character(0)
  if (!is.null(ctx$folder) && nzchar(ctx$folder)) {
    derived <- c(
      paste0("rep_", ctx$folder),
      ctx$folder
    )
  }

  unique(c(explicit, derived))
}

#' Resolve a local path to a study replication package
#'
#' Search order:
#' \enumerate{
#'   \item Explicit path in \code{paper.package_path} (if it exists)
#'   \item \code{getOption("replicateEverything.replication_packages")} map
#'   \item Sibling folders under \code{replication_packages_root} or monorepo root
#' }
#'
#' @param package R package name.
#' @param meta Parsed replication.yml contents.
#' @param ctx Paper context from \code{paper_context()}.
#' @return Normalized path, or \code{NULL}.
#' @keywords internal
resolve_replication_package_path <- function(package, meta, ctx) {
  explicit_path <- meta$paper$package_path %||% NULL
  if (!is.null(explicit_path) && nzchar(as.character(explicit_path[[1]]))) {
    path <- as.character(explicit_path[[1]])
    if (dir.exists(path) && package_desc_matches(path, package)) {
      return(normalizePath(path, winslash = "/", mustWork = FALSE))
    }
  }

  pkg_map <- getOption("replicateEverything.replication_packages", NULL)
  if (!is.null(pkg_map) && !is.null(pkg_map[[package]])) {
    path <- pkg_map[[package]]
    if (dir.exists(path) && package_desc_matches(path, package)) {
      return(normalizePath(path, winslash = "/", mustWork = FALSE))
    }
  }

  if (!sibling_packages_enabled()) {
    return(NULL)
  }

  roots <- c(
    getOption("replicateEverything.replication_packages_root", NULL),
    sibling_monorepo_root()
  )
  roots <- unique(roots[!vapply(roots, is.null, logical(1))])
  roots <- roots[dir.exists(roots)]

  folders <- package_folder_candidates(package, meta, ctx)
  for (root in roots) {
    for (folder in folders) {
      candidate <- file.path(root, folder)
      if (package_desc_matches(candidate, package)) {
        return(normalizePath(candidate, winslash = "/", mustWork = FALSE))
      }
    }
  }

  NULL
}

#' @keywords internal
package_desc_matches <- function(path, pkg_name) {
  desc_path <- file.path(path, "DESCRIPTION")
  if (!file.exists(desc_path)) {
    return(FALSE)
  }
  desc <- tryCatch(
    read.dcf(desc_path),
    error = function(e) NULL
  )
  !is.null(desc) &&
    nrow(desc) >= 1 &&
    identical(as.character(desc[1, "Package"]), pkg_name)
}

#' Parent directory of the registry when developing in a monorepo
#'
#' @return Character path or \code{NULL}.
#' @keywords internal
sibling_monorepo_root <- function() {
  registry_root <- getOption("replicateEverything.registry_root", NULL)
  if (!is.null(registry_root) && dir.exists(registry_root)) {
    return(normalizePath(file.path(registry_root, ".."), winslash = "/", mustWork = FALSE))
  }
  auto_detect_monorepo_root()
}

#' SHA recorded for a package installed from GitHub
#'
#' @param package Installed package name.
#' @return Character SHA or \code{NA_character_}.
#' @keywords internal
installed_package_remote_sha <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    return(NA_character_)
  }
  desc <- tryCatch(
    utils::packageDescription(package),
    error = function(e) NULL
  )
  if (is.null(desc)) {
    return(NA_character_)
  }
  sha <- desc$RemoteSha %||% NA_character_
  if (length(sha) != 1L || !nzchar(sha)) {
    return(NA_character_)
  }
  as.character(sha)
}

#' Latest commit SHA for a GitHub repo ref
#'
#' Uses the GitHub REST API (not \code{remotes}) so version checks work on
#' servers where \code{remotes::remote_sha()} fails on temp paths.
#'
#' @param repo GitHub slug \code{org/repo}.
#' @param ref Branch, tag, or commit.
#' @keywords internal
github_remote_sha <- function(repo, ref = "main") {
  if (length(repo) != 1L || is.na(repo) || !nzchar(repo)) {
    return(NA_character_)
  }
  if (length(ref) != 1L || is.na(ref) || !nzchar(ref)) {
    ref <- "main"
  }
  cache_key <- paste(repo, ref, sep = "@")
  if (exists(cache_key, envir = .github_remote_sha_cache, inherits = FALSE)) {
    return(get(cache_key, envir = .github_remote_sha_cache))
  }
  repo <- gsub("^/", "", as.character(repo))
  ref <- as.character(ref)
  url <- sprintf(
    "https://api.github.com/repos/%s/commits/%s",
    repo,
    utils::URLencode(ref, reserved = TRUE)
  )
  resp <- tryCatch(
    httr::GET(
      url,
      httr::user_agent("replicateEverything"),
      httr::timeout(15)
    ),
    error = function(e) NULL
  )
  if (is.null(resp) || httr::status_code(resp) >= 400L) {
    return(NA_character_)
  }
  parsed <- tryCatch(
    httr::content(resp, as = "parsed", type = "application/json"),
    error = function(e) NULL
  )
  if (is.null(parsed) || is.null(parsed$sha) || !nzchar(parsed$sha)) {
    return(NA_character_)
  }
  sha <- as.character(parsed$sha)
  assign(cache_key, sha, envir = .github_remote_sha_cache)
  sha
}

#' @keywords internal
.github_remote_sha_cache <- new.env(parent = emptyenv())

#' Whether an installed package lags the GitHub ref
#'
#' @param package Installed package name.
#' @param repo GitHub slug \code{org/repo}.
#' @param ref Branch, tag, or commit.
#' @keywords internal
github_package_outdated <- function(package, repo, ref = "main") {
  tryCatch({
    if (!requireNamespace(package, quietly = TRUE)) {
      return(TRUE)
    }
    local_sha <- installed_package_remote_sha(package)
    if (is.na(local_sha)) {
      return(TRUE)
    }
    remote_sha <- github_remote_sha(repo, ref)
    if (is.na(remote_sha) || !nzchar(remote_sha)) {
      return(FALSE)
    }
    !identical(local_sha, remote_sha)
  }, error = function(e) {
    warning(
      "Could not compare installed ", package, " with GitHub (", repo, "@", ref, "): ",
      conditionMessage(e),
      call. = FALSE
    )
    FALSE
  })
}

#' Install or upgrade a study package from GitHub
#'
#' @param package R package name.
#' @param repo GitHub slug.
#' @param ref Git ref.
#' @keywords internal
install_replication_package_github <- function(package, repo, ref = "main") {
  if (!requireNamespace("remotes", quietly = TRUE)) {
    stop(
      "Package remotes is required to install ", package,
      " from GitHub (", repo, ").",
      call. = FALSE
    )
  }
  spec <- paste0(repo, "@", ref)
  message("Installing ", package, " from GitHub (", spec, ") ...")
  remotes::install_github(
    spec,
    upgrade = "always",
    quiet = TRUE,
    args = "--no-test-load"
  )
  invisible(TRUE)
}

#' @keywords internal
try_install_replication_package_github <- function(package, repo, ref = "main") {
  tryCatch(
    {
      install_replication_package_github(package, repo, ref)
      requireNamespace(package, quietly = TRUE)
    },
    error = function(e) {
      warning(
        "Could not install ", package, " from GitHub (", repo, "@", ref, "): ",
        conditionMessage(e),
        call. = FALSE
      )
      FALSE
    }
  )
}

#' Load or install a study replication package
#'
#' Tries, in order: local sibling package (when configured), installed package
#' (upgrade from GitHub when outdated), then fresh GitHub install from
#' \code{package_repo_slug()}.
#'
#' @param package R package name.
#' @param meta Parsed replication.yml contents.
#' @param ctx Paper context from \code{paper_context()}.
#' @keywords internal
ensure_replication_package <- function(package, meta = NULL, ctx = NULL) {
  try_load_local <- function() {
    local_path <- resolve_replication_package_path(package, meta, ctx)
    if (is.null(local_path)) {
      return(FALSE)
    }
    tryCatch(
      {
        load_replication_package_path(local_path, package)
        requireNamespace(package, quietly = TRUE)
      },
      error = function(e) {
        warning(
          "Could not load local replication package at ", local_path, ": ",
          conditionMessage(e),
          call. = FALSE
        )
        FALSE
      }
    )
  }

  # Prefer a sibling monorepo package over a (possibly stale) library install.
  if (isTRUE(try_load_local()) && replication_package_usable(package)) {
    return(invisible(TRUE))
  }

  if (requireNamespace(package, quietly = TRUE) && replication_package_usable(package)) {
    if (!is.null(meta) && !is.null(ctx)) {
      repo <- package_repo_slug(meta, ctx)
      ref <- package_repo_ref(meta)
      if (github_package_outdated(package, repo, ref)) {
        ok <- try_install_replication_package_github(package, repo, ref)
        return(invisible(isTRUE(ok) || requireNamespace(package, quietly = TRUE)))
      }
    }
    return(invisible(TRUE))
  }

  unload_replication_package(package)
  if (isTRUE(try_load_local()) && replication_package_usable(package)) {
    return(invisible(TRUE))
  }

  if (!is.null(meta) && !is.null(ctx)) {
    repo <- package_repo_slug(meta, ctx)
    ref <- package_repo_ref(meta)
    needs_update <- github_package_outdated(package, repo, ref)
    if (needs_update) {
      ok <- try_install_replication_package_github(package, repo, ref)
      if (isTRUE(ok)) {
        return(invisible(TRUE))
      }
    }
  }

  if (requireNamespace(package, quietly = TRUE)) {
    return(invisible(TRUE))
  }

  if (is.null(meta) || is.null(ctx)) {
    warning(
      "Replication package ", package,
      " is not installed and no local sibling was found.",
      call. = FALSE
    )
    return(invisible(FALSE))
  }

  repo <- package_repo_slug(meta, ctx)
  ref <- package_repo_ref(meta)
  ok <- try_install_replication_package_github(package, repo, ref)
  if (!isTRUE(ok) && !requireNamespace(package, quietly = TRUE)) {
    warning(
      "Could not install replication package ", package,
      " from ", repo, " (ref: ", ref, ").",
      call. = FALSE
    )
    return(invisible(FALSE))
  }
  invisible(TRUE)
}

#' Load a package from a local source tree
#'
#' @param path Path to package root (contains DESCRIPTION).
#' @param package Expected package name.
#' @keywords internal
load_replication_package_path <- function(path, package) {
  if (length(path) != 1L || is.na(path) || !nzchar(path) || !dir.exists(path)) {
    stop("Invalid replication package path.", call. = FALSE)
  }
  unload_replication_package(package)
  if (requireNamespace("devtools", quietly = TRUE)) {
    devtools::load_all(path, quiet = TRUE)
    return(invisible(TRUE))
  }
  if (requireNamespace("remotes", quietly = TRUE)) {
    remotes::install_local(
      path,
      upgrade = "never",
      quiet = TRUE,
      args = "--no-test-load"
    )
    return(invisible(TRUE))
  }
  stop(
    "Found local replication package at ", path,
    " but need devtools or remotes to load it.",
    call. = FALSE
  )
}

#' Whether a study replication package namespace can be used
#'
#' Modern study packages export \code{make_*} / \code{format_*} only (verbs live
#' in replicateEverything). Legacy packages may still ship
#' \code{list_replications()}. Either shape counts as usable when the package
#' loads and exposes replication metadata or analysis helpers.
#'
#' @param package Installed or dev-loaded package name.
#' @keywords internal
replication_package_usable <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    return(FALSE)
  }
  tryCatch(
    {
      ns <- asNamespace(package)
      if (exists("list_replications", envir = ns, inherits = FALSE, mode = "function")) {
        return(TRUE)
      }
      if (exists("replication_meta", envir = ns, inherits = FALSE, mode = "function")) {
        return(TRUE)
      }
      yml <- system.file("replication.yml", package = package)
      if (nzchar(yml) && file.exists(yml)) {
        return(TRUE)
      }
      exports <- getNamespaceExports(ns)
      any(grepl("^(make_|format_|prep_)", exports))
    },
    error = function(e) FALSE
  )
}

#' Unload a study replication package namespace if loaded
#'
#' @param package Package name.
#' @keywords internal
unload_replication_package <- function(package) {
  if (package %in% loadedNamespaces()) {
    tryCatch(unloadNamespace(package), error = function(e) NULL)
  }
  invisible(TRUE)
}

#' Ensure a package-backed study is loaded and callable
#'
#' @param package R package name.
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @keywords internal
prepare_package_replication <- function(package, meta, ctx) {
  ensure_replication_package(package, meta = meta, ctx = ctx)
  if (!replication_package_usable(package)) {
    stop(study_package_error(package, meta, ctx))
  }
  invisible(TRUE)
}

#' @keywords internal
study_package_sibling_path <- function(package, meta, ctx) {
  path <- resolve_replication_package_path(package, meta, ctx)
  if (!is.null(path)) {
    return(path)
  }
  folder <- meta$paper$package_folder %||% NULL
  root <- getOption("replicateEverything.replication_packages_root", NULL)
  if (is.null(folder) || is.null(root) || !dir.exists(root)) {
    return(NULL)
  }
  candidate <- file.path(root, as.character(folder[[1]]))
  if (package_desc_matches(candidate, package)) {
    return(normalizePath(candidate, winslash = "/", mustWork = FALSE))
  }
  NULL
}

#' Install instructions for a package-backed study
#'
#' @param meta Parsed replication metadata (registry stub or package yaml).
#' @param ctx Paper context from [paper_context()].
#' @return A list with `package`, `repo`, `ref`, `github_url`, `install_github`,
#'   and optional `sibling_path` / `load_local`.
#' @keywords internal
study_package_install_info <- function(meta, ctx) {
  package <- as.character(meta$paper$package[[1]])
  repo <- package_repo_slug(meta, ctx)
  ref <- package_repo_ref(meta)
  sibling <- study_package_sibling_path(package, meta, ctx)
  github_url <- if (nzchar(repo)) {
    paste0("https://github.com/", repo)
  } else {
    NA_character_
  }
  install_github <- if (nzchar(repo)) {
    paste0("remotes::install_github(\"", repo, "@", ref, "\")")
  } else {
    NA_character_
  }
  load_local <- if (!is.null(sibling)) {
    paste0("devtools::load_all(\"", sibling, "\")")
  } else {
    NA_character_
  }
  list(
    package = package,
    repo = repo,
    ref = ref,
    github_url = github_url,
    install_github = install_github,
    sibling_path = sibling,
    load_local = load_local
  )
}

#' User-facing message for installing a study replication package
#'
#' @inheritParams study_package_install_info
#' @return Character string.
#' @keywords internal
study_package_install_message <- function(meta, ctx) {
  info <- study_package_install_info(meta, ctx)
  lines <- c(
    "To replicate this study, install the replication package first.",
    paste0("Package: ", info$package)
  )
  if (!is.na(info$github_url)) {
    lines <- c(
      lines,
      paste0("GitHub: ", info$github_url, " (ref: ", info$ref, ")"),
      paste0("Install: ", info$install_github)
    )
  }
  if (!is.null(info$sibling_path) && nzchar(info$sibling_path)) {
    lines <- c(
      lines,
      paste0("Local package found at: ", info$sibling_path),
      paste0("Or run: ", info$load_local)
    )
  }
  paste(lines, collapse = "\n")
}

#' Error condition when a study replication package is not available
#'
#' @param package R package name.
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @keywords internal
study_package_error <- function(package, meta, ctx) {
  structure(
    list(
      message = study_package_install_message(meta, ctx),
      call = sys.call(-1),
      package = package,
      meta = meta,
      ctx = ctx
    ),
    class = c("study_package_error", "error", "condition")
  )
}

#' Whether an error is a missing study replication package
#'
#' @param x Object to test.
#' @return Logical.
#' @keywords internal
is_study_package_error <- function(x) {
  inherits(x, "study_package_error")
}

#' Load all sibling replication packages under a monorepo root
#'
#' @param root Directory containing \code{rep_*} package folders.
#' @keywords internal
load_sibling_replication_packages <- function(root) {
  if (length(root) != 1L || !dir.exists(root)) {
    return(invisible(FALSE))
  }
  if (!requireNamespace("devtools", quietly = TRUE)) {
    return(invisible(FALSE))
  }
  dirs <- list.dirs(root, full.names = TRUE, recursive = FALSE)
  rep_dirs <- dirs[grepl("^rep_", basename(dirs), ignore.case = TRUE)]
  for (path in rep_dirs) {
    if (!file.exists(file.path(path, "DESCRIPTION"))) {
      next
    }
    desc <- tryCatch(read.dcf(file.path(path, "DESCRIPTION")), error = function(e) NULL)
    if (is.null(desc) || nrow(desc) < 1) {
      next
    }
    pkg <- as.character(desc[1, "Package"])
    tryCatch(
      load_replication_package_path(path, pkg),
      error = function(e) {
        warning("Could not load sibling package at ", path, ": ", conditionMessage(e), call. = FALSE)
      }
    )
  }
  invisible(TRUE)
}

#' Call a function from a study replication package
#'
#' @param package Package name.
#' @param fn Function name as string.
#' @param ... Arguments passed to the function.
#' @keywords internal
call_replication_package <- function(package, fn, ...) {
  if (!replication_package_usable(package)) {
    stop("Replication package ", package, " is not installed.", call. = FALSE)
  }
  fun <- get(fn, envir = asNamespace(package), inherits = FALSE)
  fun(...)
}
