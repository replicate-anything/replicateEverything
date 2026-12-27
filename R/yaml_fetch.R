#' Shared YAML fetch, download, diagnostics, and package SHA helpers
#'
#' Used by folder-backed studies and by replicateEverything Shiny auto-update.
#' This file does not load, install, or call a study as an executable package.
#'
#' @name yaml_fetch
#' @keywords internal
NULL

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
#' Counts figure and table entries in the unified \code{steps:} block.
#'
#' @param parsed Parsed yaml list.
#' @return Integer count.
#' @keywords internal
yaml_display_entry_count <- function(parsed) {
  if (is.null(parsed) || !is.list(parsed)) {
    return(0L)
  }
  steps <- parsed$steps %|na|% list()
  if (length(steps) == 0L) {
    return(0L)
  }
  sum(vapply(steps, function(x) {
    type <- tolower(as.character(x$type %|na|% ""))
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
    safe_http_get(url, timeout = 20),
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
  txt <- tryCatch(
    safe_download_text(url, timeout = 20),
    error = function(e) NULL
  )
  if (is.null(txt)) {
    return(character(0))
  }
  if (length(txt) != 1L || !nzchar(txt)) {
    return(character(0))
  }
  strsplit(txt, "\n", fixed = TRUE)[[1]]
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
  if (grepl("^https://", url, ignore.case = TRUE)) {
    safe_download_file(url, tmp, timeout = 20)
    return(tmp)
  }
  if (grepl("^http://", url, ignore.case = TRUE)) {
    stop("Only HTTPS downloads are allowed: ", url, call. = FALSE)
  }
  if (!file.exists(url)) {
    stop("Download path not found: ", url, call. = FALSE)
  }
  file.copy(url, tmp, overwrite = TRUE)
  tmp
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
  sha <- desc$RemoteSha %|na|% NA_character_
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
    safe_http_get(url, timeout = 15),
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

#' Install or upgrade a GitHub package (replicateEverything Shiny auto-update)
#'
#' Used for the replicateEverything package itself. Study execution does not
#' install or load a study as an R package.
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
    upgrade = "never",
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

#' Report where the replication index was sought (for debugging Shiny)
#'
#' When a study lists no tables/figures, this shows which
#' \code{replication.yml} URLs were checked.
#'
#' @param doi Character DOI.
#' @param repo Optional registry repo slug from \code{index.csv}.
#' @param folder Optional registry folder name.
#' @return A list with \code{registry_sources}, \code{study_sources}, etc.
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
  stub_path <- ctx$registry_stub_path %|na|% NULL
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

  study_sources <- list()
  study_repo <- NULL
  study_ref <- "main"
  replications_found <- 0L
  is_folder_study <- !is.null(stub) && is_folder_study_replication(stub, ctx)

  if (is_folder_study) {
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
    package_repo = NULL,
    package_ref = "main",
    study_repo = study_repo,
    study_ref = study_ref,
    is_package_study = FALSE,
    is_folder_study = is_folder_study,
    replications_found = replications_found,
    registry_sources = registry_sources,
    package_sources = list(),
    study_sources = study_sources
  )
}
