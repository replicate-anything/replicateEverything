#' Declared remote data entries from study metadata
#'
#' Reads \code{dataverse.files} (and optional top-level \code{data_files:}) from
#' study yaml. Each entry maps a local study-relative \code{path} to a remote
#' location via \code{url}, or Dataverse \code{id} / \code{file_id} (optional
#' \code{original: true} for native uploads behind \code{.tab} listings).
#'
#' This is **location wiring**, not a DAG step: raw inputs land under
#' \code{data/}; transform steps consume them after materialize.
#'
#' @param meta Parsed replication metadata (full study yaml).
#' @return List of named lists with at least \code{path}.
#' @keywords internal
declared_data_entries <- function(meta) {
  entries <- list()
  dv <- meta$dataverse %|na|% list()
  files <- dv$files %|na|% list()
  if (is.data.frame(files)) {
    files <- split(files, seq_len(nrow(files)))
  }
  if (length(files)) {
    entries <- c(entries, files)
  }
  top <- meta$data_files %|na|% list()
  if (is.data.frame(top)) {
    top <- split(top, seq_len(nrow(top)))
  }
  if (length(top)) {
    entries <- c(entries, top)
  }
  out <- list()
  for (entry in entries) {
    if (is.null(entry) || !is.list(entry)) {
      next
    }
    path <- as.character(entry$path %|na|% "")
    if (!nzchar(path)) {
      next
    }
    out[[length(out) + 1L]] <- entry
  }
  out
}

#' Repo-relative paths listed in yaml \code{dataverse.files} / \code{data_files}
#' @keywords internal
declared_data_paths <- function(meta) {
  entries <- declared_data_entries(meta)
  if (!length(entries)) {
    return(character(0))
  }
  paths <- vapply(
    entries,
    function(e) gsub("\\\\", "/", as.character(e$path %|na|% "")),
    character(1)
  )
  unique(paths[nzchar(paths)])
}

#' Declared remote inputs that are absent or empty under \code{study_root}
#'
#' GitHub clones often omit gitignored \code{original/} (and similar) even when
#' a tracked producer sink such as \code{outputs/deposit.csv} is present.
#' @param meta Parsed replication metadata.
#' @param study_root Local study repository root.
#' @return Character vector of missing relative paths (possibly empty).
#' @keywords internal
missing_declared_data_paths <- function(meta, study_root) {
  paths <- declared_data_paths(meta)
  if (!length(paths)) {
    return(character(0))
  }
  if (is.null(study_root) || !nzchar(as.character(study_root[[1]] %|na|% ""))) {
    return(paths)
  }
  study_root <- as.character(study_root[[1]])
  missing <- vapply(paths, function(rel) {
    dest <- file.path(study_root, rel)
    !file.exists(dest) || !isTRUE(file.info(dest)$size > 0)
  }, logical(1))
  paths[missing]
}

#' Whether a step is the producer of declared remote inputs
#'
#' Root pipeline steps (no parents) and steps whose yaml \code{data:}/\code{inputs:}
#' name a declared remote path both count. Coppock-style \code{deposit} steps
#' typically omit \code{data:} and read gitignored \code{original/} from code.
#' @keywords internal
step_produces_declared_remote_inputs <- function(step, meta) {
  declared <- declared_data_paths(meta)
  if (!length(declared) || is.null(step) || !is.list(step)) {
    return(FALSE)
  }
  parents <- tryCatch(step_parent_ids(step), error = function(e) character(0))
  if (length(parents) == 0L) {
    type <- tolower(as.character(step$type %|na|% ""))
    if (!type %in% c("table", "figure", "format")) {
      return(TRUE)
    }
  }
  ins <- tryCatch(step_declared_input_paths(step), error = function(e) character(0))
  ins <- gsub("\\\\", "/", as.character(ins))
  any(ins %in% declared)
}

#' Whether this step should be treated as not ready because declared inputs are missing
#' @keywords internal
step_declared_inputs_missing <- function(step, ctx, meta = NULL) {
  if (is.null(meta) || !is.list(meta)) {
    return(FALSE)
  }
  if (!isTRUE(step_produces_declared_remote_inputs(step, meta))) {
    return(FALSE)
  }
  study_root <- NULL
  if (!is.null(ctx) && !is.null(ctx$local_root) && nzchar(as.character(ctx$local_root[[1]] %|na|% ""))) {
    study_root <- as.character(ctx$local_root[[1]])
  }
  length(missing_declared_data_paths(meta, study_root)) > 0L
}

#' Fetch yaml-declared remote roots into the local study tree
#'
#' Writes into \code{study_root} (GitHub archive cache or a configured checkout).
#' Errors are messaged and returned as \code{FALSE} so callers can re-run the
#' producer step or fail clearly.
#' @keywords internal
materialize_study_declared_inputs <- function(meta, ctx = NULL, study_root = NULL) {
  if (is.null(meta) || !is.list(meta)) {
    return(invisible(FALSE))
  }
  if (is.null(study_root) || !nzchar(as.character(study_root[[1]] %|na|% ""))) {
    study_root <- tryCatch(
      ensure_study_folder_local(meta, ctx),
      error = function(e) {
        if (!is.null(ctx)) ctx$local_root else NULL
      }
    )
  }
  if (is.null(study_root) || !dir.exists(study_root)) {
    return(invisible(FALSE))
  }
  meta <- tryCatch(
    complete_folder_study_meta(meta, study_root),
    error = function(e) meta
  )
  ok <- tryCatch(
    {
      materialize_declared_data(meta, study_root = study_root, ctx = ctx)
      TRUE
    },
    error = function(e) {
      message(conditionMessage(e))
      FALSE
    }
  )
  invisible(isTRUE(ok) && length(missing_declared_data_paths(meta, study_root)) == 0L)
}

#' Resolve download URL for a declared data entry
#' @keywords internal
declared_data_entry_url <- function(entry, server = "dataverse.harvard.edu") {
  url <- as.character(entry$url %|na|% "")
  if (nzchar(url)) {
    return(url)
  }
  file_id <- as.character(entry$id %|na|% entry$file_id %|na|% "")
  if (!nzchar(file_id)) {
    return(NA_character_)
  }
  original <- isTRUE(entry$original) ||
    identical(tolower(as.character(entry$original %|na|% "")), "true")
  sprintf(
    "https://%s/api/access/datafile/%s%s",
    server,
    file_id,
    if (isTRUE(original)) "?format=original" else ""
  )
}

#' Download a URL to a local path (skip if present unless force)
#'
#' Thin httr wrapper used by declared-data materialize. Prefer this over
#' study-local download helpers.
#'
#' @param url Remote URL.
#' @param dest Destination path.
#' @param force Re-download even when \code{dest} exists and is non-empty.
#' @param timeout Seconds.
#' @return Invisibly, \code{dest}.
#' @keywords internal
download_url_to_path <- function(url, dest, force = FALSE, timeout = 600, extra_hosts = NULL) {
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  if (!isTRUE(force) && file.exists(dest) && isTRUE(file.info(dest)$size > 0)) {
    return(invisible(dest))
  }
  url <- as.character(url[[1]])
  if (grepl("^file:", url, ignore.case = TRUE)) {
    src <- sub("^file:///", "", url, ignore.case = TRUE)
    src <- sub("^file://", "", src, ignore.case = TRUE)
    src <- utils::URLdecode(src)
    if (!file.exists(src)) {
      stop("Local declared-data file not found: ", src, call. = FALSE)
    }
    if (!isTRUE(file.copy(src, dest, overwrite = TRUE))) {
      stop("Could not copy local declared-data file: ", src, call. = FALSE)
    }
    return(invisible(dest))
  }
  if (!grepl("^https://", url, ignore.case = TRUE) && file.exists(url)) {
    if (!isTRUE(file.copy(url, dest, overwrite = TRUE))) {
      stop("Could not copy local declared-data file: ", url, call. = FALSE)
    }
    return(invisible(dest))
  }
  safe_download_file(url, dest, timeout = timeout, extra_hosts = extra_hosts)
}

#' Materialize remotely declared study data into the study root
#'
#' Fetches files listed under \code{dataverse.files} / \code{data_files:} into
#' their declared local \code{path}s when missing. Not a pipeline step -- call
#' automatically before runs, or explicitly for smoke checks.
#'
#' @param meta Parsed replication metadata, or a study root path / DOI that
#'   [get_replication_meta()] can resolve.
#' @param study_root Local study repository root. When \code{NULL}, uses
#'   \code{ctx$local_root} / [ensure_study_folder_local()].
#' @param ctx Optional paper context.
#' @param force Re-download existing files.
#' @param paths Optional character vector of relative paths to materialize;
#'   when set, only matching declared entries are fetched.
#' @return Invisibly, character vector of absolute paths written or already present.
#' @keywords internal
materialize_declared_data <- function(
  meta,
  study_root = NULL,
  ctx = NULL,
  force = FALSE,
  paths = NULL
) {
  if (is.character(meta) && length(meta) == 1L) {
    meta <- get_replication_meta(meta)
  }
  if (is.null(study_root) || !nzchar(as.character(study_root[[1]] %|na|% ""))) {
    if (is.null(ctx)) {
      doi <- as.character(meta$paper$doi[[1]] %|na|% meta$paper$study_handle[[1]] %|na|% "")
      if (nzchar(doi)) {
        ctx <- tryCatch(paper_context(doi), error = function(e) NULL)
      }
    }
    study_root <- if (!is.null(ctx) && !is.null(ctx$local_root)) {
      ctx$local_root
    } else {
      ensure_study_folder_local(meta, ctx)
    }
  }
  if (is.null(study_root) || !dir.exists(study_root)) {
    stop(
      "materialize_declared_data() needs a local study root.",
      call. = FALSE
    )
  }
  study_root <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  meta <- complete_folder_study_meta(meta, study_root)

  entries <- declared_data_entries(meta)
  if (!length(entries)) {
    return(invisible(character(0)))
  }
  if (!is.null(paths)) {
    want <- unique(gsub("\\\\", "/", as.character(paths)))
    want <- want[nzchar(want)]
    entries <- Filter(
      function(e) gsub("\\\\", "/", as.character(e$path %|na|% "")) %in% want,
      entries
    )
  }
  if (!length(entries)) {
    return(invisible(character(0)))
  }

  dv <- meta$dataverse %|na|% list()
  server <- as.character(dv$server %|na|% "dataverse.harvard.edu")
  assert_declared_download_server(server)
  resolved <- character(0)
  for (entry in entries) {
    rel <- gsub("\\\\", "/", as.character(entry$path %|na|% ""))
    dest <- assert_study_rel_path(
      rel,
      study_root,
      allow_absolute = study_resolution_is_local(study_root)
    )
    url <- declared_data_entry_url(entry, server = server)
    if (!nzchar(url) || is.na(url)) {
      stop(
        "Declared data entry for '", rel, "' needs url: or id:/file_id:.",
        call. = FALSE
      )
    }
    if (!isTRUE(force) && file.exists(dest) && isTRUE(file.info(dest)$size > 0)) {
      resolved <- c(resolved, normalizePath(dest, winslash = "/", mustWork = FALSE))
      next
    }
    message("Fetching declared data: ", rel)
    download_url_to_path(url, dest, force = TRUE)
    resolved <- c(resolved, normalizePath(dest, winslash = "/", mustWork = FALSE))
  }
  invisible(resolved)
}

#' Materialize declared remote sources for missing study data paths
#' @keywords internal
materialize_declared_data_for_paths <- function(
  rel_paths,
  study_root,
  meta,
  ctx = NULL,
  force = FALSE
) {
  if (is.null(rel_paths) || !length(rel_paths)) {
    return(invisible(character(0)))
  }
  rel_paths <- unique(gsub("\\\\", "/", as.character(rel_paths)))
  rel_paths <- rel_paths[nzchar(rel_paths)]
  missing <- rel_paths[!file.exists(file.path(study_root, rel_paths)) |
    vapply(file.path(study_root, rel_paths), function(p) {
      !file.exists(p) || !isTRUE(file.info(p)$size > 0)
    }, logical(1))]
  if (!length(missing)) {
    return(invisible(character(0)))
  }
  declared <- declared_data_entries(meta)
  if (!length(declared)) {
    return(invisible(character(0)))
  }
  declared_paths <- vapply(
    declared,
    function(e) gsub("\\\\", "/", as.character(e$path %|na|% "")),
    character(1)
  )
  to_fetch <- intersect(missing, declared_paths)
  if (!length(to_fetch)) {
    return(invisible(character(0)))
  }
  materialize_declared_data(
    meta,
    study_root = study_root,
    ctx = ctx,
    force = force,
    paths = to_fetch
  )
}
