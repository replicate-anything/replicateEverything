#' Check whether a replication entry defines a separate format step
#'
#' True when the entry has a legacy \code{format:} field, or when
#' \code{meta} lists a \code{type: format} child (e.g. \code{tab_1_format}).
#'
#' @param rep A single replication entry from \code{replication.yml}.
#' @param meta Optional full study metadata (needed to detect format children).
#' @keywords internal
format_specified <- function(rep, meta = NULL) {
  fmt <- rep$format
  if (!is.null(fmt) && length(fmt) > 0 && nzchar(as.character(fmt[[1]]))) {
    return(TRUE)
  }
  if (!is.null(meta) && !is.null(rep$id) && nzchar(as.character(rep$id))) {
    return(!is.null(format_child_step(meta, as.character(rep$id))))
  }
  FALSE
}

#' Default format function name for a replication id
#'
#' @param rep_id Replication identifier.
#' @keywords internal
default_format_name <- function(rep_id) {
  paste0("format_", gsub("[^a-zA-Z0-9_]", "_", rep_id))
}

#' Resolve the format function name for a replication entry
#'
#' @param rep A single replication entry from \code{replication.yml}.
#' @param paper_meta Optional paper-level metadata (used for Stata format names).
#' @param meta Optional full study metadata (for format children).
#' @keywords internal
format_function_name <- function(rep, paper_meta = NULL, meta = NULL) {
  if (!format_specified(rep, meta = meta)) {
    return(NULL)
  }
  fmt <- NULL
  if (!is.null(rep$format) && length(rep$format) > 0) {
    fmt <- as.character(rep$format[[1]])
  } else if (!is.null(meta)) {
    child <- format_child_step(meta, as.character(rep$id))
    if (!is.null(child$code) && length(child$code) > 0) {
      fmt <- as.character(child$code[[1]])
    }
  }
  if (is.null(fmt) || !nzchar(fmt)) {
    return(NULL)
  }
  if (grepl("[/\\\\]", fmt) || grepl("\\.R$", fmt, ignore.case = TRUE)) {
    base <- default_format_name(rep$id)
    if (is_stata_replication(rep, paper_meta)) {
      return(paste0(base, "_stata"))
    }
    return(base)
  }
  fmt
}

#' Candidate format function names for a replication entry
#'
#' @param rep A single replication entry from \code{replication.yml}.
#' @param paper_meta Optional paper-level metadata.
#' @param meta Optional full study metadata (for format children).
#' @keywords internal
format_function_candidates <- function(rep, paper_meta = NULL, meta = NULL) {
  candidates <- character(0)
  primary <- format_function_name(rep, paper_meta, meta = meta)
  if (!is.null(primary) && nzchar(primary)) {
    candidates <- c(candidates, primary)
  }
  base <- default_format_name(rep$id)
  candidates <- c(candidates, paste0(base, "_stata"), base)
  unique(candidates[nzchar(candidates)])
}

#' Escape text for safe inclusion in HTML
#' @keywords internal
html_escape_text <- function(text) {
  if (requireNamespace("htmltools", quietly = TRUE)) {
    return(htmltools::htmlEscape(text))
  }
  text <- gsub("&", "&amp;", text, fixed = TRUE)
  text <- gsub("<", "&lt;", text, fixed = TRUE)
  text <- gsub(">", "&gt;", text, fixed = TRUE)
  text
}

#' Default display formatting when no \code{format_*} function is defined
#'
#' @param object Analysis or Stata output object.
#' @param rep Replication entry.
#' @param paper_meta Optional paper-level metadata.
#' @keywords internal
default_format_object <- function(object, rep, paper_meta = NULL) {
  if (inherits(object, "ggplot")) {
    return(object)
  }
  if (is.null(object)) {
    return(NULL)
  }
  if (is.character(object) && length(object) == 1L &&
      grepl("<table|<html|<!DOCTYPE|<pre", object, ignore.case = TRUE)) {
    return(object)
  }
  if (inherits(object, "prep_output_preview")) {
    if (inherits(object, "dataverse_deposit_summary")) {
      return(object)
    }
    resolved <- resolve_prep_display_object(object)
    if (is.data.frame(resolved)) {
      return(resolved)
    }
    path <- object$path %|na|% NULL
    if (!is.null(path) && nzchar(path) && file.exists(path)) {
      if (grepl("\\.(png|jpg|jpeg|gif|svg|pdf)$", path, ignore.case = TRUE)) {
        return(path)
      }
      if (identical(tolower(tools::file_ext(path)), "html")) {
        return(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
      }
    }
    return(object)
  }
  if (is_stata_replication(rep, paper_meta)) {
    path <- stata_result_path(object)
    if (!is.null(path) && nzchar(path) && file.exists(path)) {
      object <- normalize_stata_result_object(object)
      ext <- stata_output_extension(path)
      if (identical(ext, "smcl")) {
        return(smcl_to_html(path))
      }
      lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
      text <- html_escape_text(paste(lines, collapse = "\n"))
      return(paste0('<pre class="stata-output replication-table">', text, "</pre>"))
    }
  }
  object
}

#' Resolve a format function, falling back to a no-op default
#'
#' @param env Environment sourced from replication scripts.
#' @param rep Replication entry.
#' @param paper_meta Optional paper-level metadata.
#' @keywords internal
resolve_format_function <- function(env, rep, paper_meta = NULL, meta = NULL) {
  for (fn_name in format_function_candidates(rep, paper_meta, meta = meta)) {
    if (exists(fn_name, envir = env, inherits = FALSE)) {
      return(get(fn_name, envir = env, inherits = FALSE))
    }
  }
  function(object) {
    default_format_object(object, rep, paper_meta)
  }
}

#' Resolve optional path to a format script
#'
#' @param rep A single replication entry from \code{replication.yml}.
#' @param meta Optional full study metadata (for format children).
#' @keywords internal
format_script_path <- function(rep, meta = NULL) {
  if (!is.null(rep$format) && length(rep$format) > 0) {
    fmt <- as.character(rep$format[[1]])
    if (nzchar(fmt) && (grepl("[/\\\\]", fmt) || grepl("\\.R$", fmt, ignore.case = TRUE))) {
      return(fmt)
    }
  }
  if (!is.null(meta) && !is.null(rep$id)) {
    child <- format_child_step(meta, as.character(rep$id))
    if (!is.null(child$code) && length(child$code) > 0) {
      code <- as.character(child$code[[1]])
      if (nzchar(code)) {
        return(code)
      }
    }
  }
  NULL
}

#' Source study helper scripts named by the default path or yaml
#'
#' Default: `code/helpers.R` when that file exists. If helpers live elsewhere,
#' `replication.yml` must list them under `helpers:`. Missing yaml paths error;
#' the runner does not search the tree.
#' @keywords internal
source_study_helpers <- function(meta, ctx, env, install_deps = FALSE) {
  root <- ctx$local_root %|na|% NULL
  if (is.null(root) || !nzchar(as.character(root[[1]]))) {
    return(invisible(env))
  }
  root <- as.character(root[[1]])
  declared <- meta$helpers %|na|% meta$paper$helpers %|na|% NULL
  paths <- character(0)
  if (!is.null(declared)) {
    paths <- as.character(unlist(declared, use.names = FALSE))
    paths <- paths[nzchar(paths)]
  } else {
    default_helper <- file.path("code", "helpers.R")
    if (file.exists(file.path(root, default_helper))) {
      paths <- default_helper
    }
  }
  for (rel in paths) {
    full <- file.path(root, rel)
    if (!file.exists(full)) {
      stop(
        "Yaml helpers path not found: ", rel,
        ". Put helpers at code/helpers.R or set helpers: in replication.yml.",
        call. = FALSE
      )
    }
    source_replication_functions(full, env, install_deps = install_deps)
  }
  invisible(env)
}

#' Source replication and optional format scripts into an environment
#'
#' @keywords internal
source_replication_scripts <- function(rep, ctx, env, install_deps = FALSE, include_format = TRUE, meta = NULL) {
  code_path <- rep$code
  if (is.null(code_path) || !nzchar(code_path)) {
    stop("Replication ", rep$id, " is missing a code path.")
  }

  source_study_helpers(meta, ctx, env, install_deps = install_deps)

  tmp_code <- resolve_registry_file(code_path, ctx, meta = meta)
  if (!grepl("\\.do$", code_path, ignore.case = TRUE)) {
    source_replication_functions(tmp_code, env, install_deps = install_deps)
  }

  if (!include_format || !format_specified(rep, meta = meta)) {
    return(invisible(env))
  }

  fmt_path <- format_script_path(rep, meta = meta)
  if (!is.null(fmt_path) && normalizePath(fmt_path, winslash = "/", mustWork = FALSE) !=
      normalizePath(tmp_code, winslash = "/", mustWork = FALSE)) {
    tmp_format <- resolve_registry_file(fmt_path, ctx, meta = meta)
    source_replication_functions(tmp_format, env, install_deps = install_deps)
  }

  invisible(env)
}

#' Apply an optional format function to an analysis object
#'
#' When \code{replication.yml} defines \code{format}, the analysis object
#' (typically from \code{make_*}) is passed to \code{format_*} for display.
#' Otherwise the object is returned unchanged.
#'
#' @param object Analysis output to format.
#' @param doi Character. DOI of the paper.
#' @param what Replication identifier (logical id).
#' @param language Optional \code{"R"} or \code{"stata"}.
#' @param install_deps Logical. Install missing dependencies when \code{TRUE}.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name from \code{index.csv}.
#' @return Object suitable for display (often an HTML string or ggplot).
#'
#' @examples
#' \dontrun{
#' result <- render_replication("10.1177/00491241211036161", "fig_1")
#' format_for_display(replication_object(result), "10.1177/00491241211036161", "fig_1")
#' }
#'
#' @keywords internal
format_for_display <- function(
  object,
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  doi <- normalize_doi(doi)
  meta <- get_replication_meta(doi, repo = repo, folder = folder)

  # Package make_*/format_* already applied in run_package_replication();
  # registry stub yaml may not list individual replications.
  if (is_package_replication(meta)) {
    return(object)
  }

  rep <- find_replication_entry(meta, what, language = language)

  if (!format_specified(rep, meta = meta)) {
    return(object)
  }

  if (inherits(object, "ggplot")) {
    return(object)
  }

  if (is.null(object)) {
    return(NULL)
  }

  if (is.character(object) && length(object) == 1L &&
      grepl("<table|<html|<!DOCTYPE|<pre", object, ignore.case = TRUE)) {
    return(object)
  }

  if (is_stata_replication(rep, meta$paper)) {
    object <- normalize_stata_result_object(object)
  }

  ensure_replication_dependencies(
    rep,
    paper_meta = meta$paper,
    install_missing = allow_dependency_install(install_deps)
  )

  ctx <- paper_context(doi, repo = repo, folder = folder)
  if (is.null(ctx$local_root) && !is.null(meta)) {
    ctx$local_root <- ensure_study_folder_local(meta, ctx)
  }
  env <- new.env(parent = globalenv())
  source_replication_scripts(rep, ctx, env, install_deps = install_deps, include_format = TRUE, meta = meta)

  fmt_fn <- resolve_format_function(env, rep, paper_meta = meta$paper, meta = meta)
  fmt_object <- if (is_stata_replication(rep, meta$paper)) {
    normalize_stata_result_object(object)
  } else {
    object
  }
  # Keep REPLICATE_STUDY_ROOT set during format_* (render_replication clears it
  # when the analysis step returns). Study helpers that resolve outputs/staging
  # paths via that env var otherwise fall through to default_format_object and
  # show raw .tex / logs on live Run.
  tryCatch(
    with_replicate_study_root(ctx$local_root, {
      retry_with_missing_package(
        fmt_fn(fmt_object),
        install_missing = allow_dependency_install(install_deps)
      )
    }),
    error = function(e) {
      if (!is_stata_replication(rep, meta$paper)) {
        stop(e)
      }
      default_format_object(fmt_object, rep, paper_meta = meta$paper)
    }
  )
}

#' Render a replication and apply formatting for display
#'
#' @inheritParams render_replication
#'
#' @examples
#' \dontrun{
#' render_for_display("10.1177/00491241211036161", "fig_1")
#' }
#'
#' @keywords internal
render_for_display <- function(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL,
  force = FALSE
) {
  result <- render_replication(
    doi,
    what,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder,
    force = force
  )
  display <- format_for_display(
    replication_object(result),
    doi,
    what,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder
  )
  result$display <- display
  result$display_format <- infer_result_format(display, result$type)
  result
}

#' @keywords internal
resolve_registry_file <- function(path, ctx, meta = NULL, local_only = FALSE) {
  if (is.null(ctx$local_root) && !is.null(meta)) {
    ctx$local_root <- ensure_study_folder_local(meta, ctx)
  }
  if (!is.null(ctx$local_root)) {
    allow_abs <- study_resolution_is_local(ctx$local_root, ctx)
    local_path <- tryCatch(
      assert_study_rel_path(path, ctx$local_root, allow_absolute = allow_abs),
      error = function(e) {
        if (isTRUE(local_only) || !study_resolution_is_local(ctx$local_root, ctx)) {
          stop(e)
        }
        file.path(ctx$local_root, path)
      }
    )
    if (file.exists(local_path) || isTRUE(local_only)) {
      return(local_path)
    }
  }
  if (isTRUE(local_only)) {
    return(NULL)
  }
  download_registry_file(registry_url(ctx$base_url, path))
}
