#' Root directory for external study data
#'
#' Uses \code{ctx$study_data_root}, then
#' \code{getOption("replicateEverything.study_data_root")}, then
#' \code{getOption("replicateEverything.study_folders_root")} (monorepo),
#' then \code{getwd()} (Shiny app directory on server).
#'
#' Large files resolve under \code{<root>/data/<study_folder>/}.
#'
#' @param ctx Optional paper context.
#' @return Normalized path.
#' @keywords internal
study_data_root <- function(ctx = NULL) {
  root <- NULL
  if (!is.null(ctx) && is.list(ctx) && !is.null(ctx$study_data_root)) {
    root <- as.character(ctx$study_data_root[[1]] %|na|% ctx$study_data_root)
  }
  if (is.null(root) || !nzchar(root)) {
    root <- getOption("replicateEverything.study_data_root", NULL)
  }
  if (is.null(root) || !nzchar(root)) {
    root <- getOption("replicateEverything.study_folders_root", NULL)
  }
  if (is.null(root) || !nzchar(root)) {
    root <- getwd()
  }
  normalizePath(root, winslash = "/", mustWork = FALSE)
}

#' Study subfolder name under deployed \code{data/}
#'
#' Uses \code{paper.study_folder} from \code{replication.yml} when set,
#' otherwise \code{study_folder_from_doi()} (\code{rep-10.x-y} with hyphens).
#'
#' @param meta Parsed replication metadata.
#' @param ctx Optional paper context.
#' @return Character scalar.
#' @keywords internal
study_data_folder_name <- function(meta, ctx = NULL) {
  study_name <- c(
    meta$paper$study_folder %|na|% NULL,
    meta$study_folder %|na|% NULL
  )
  for (item in study_name) {
    if (!is.null(item) && length(item) > 0L) {
      value <- as.character(item[[1]])
      if (nzchar(value)) {
        return(value)
      }
    }
  }
  doi <- NULL
  if (!is.null(meta$paper$doi) && length(meta$paper$doi) > 0L) {
    doi <- normalize_doi(as.character(meta$paper$doi[[1]]))
  } else if (!is.null(ctx) && is.list(ctx) && !is.null(ctx$doi) && nzchar(ctx$doi)) {
    doi <- normalize_doi(as.character(ctx$doi))
  }
  if (!is.null(doi) && nzchar(doi)) {
    return(study_folder_from_doi(doi))
  }
  "study"
}

#' Whether a yaml data/input path is absolute (or home-relative)
#'
#' @param path Character scalar.
#' @return Logical scalar.
#' @keywords internal
is_absolute_declared_path <- function(path) {
  if (is.null(path) || length(path) < 1L) {
    return(FALSE)
  }
  path <- trimws(gsub("\\", "/", as.character(path)[[1]], fixed = TRUE))
  if (!nzchar(path)) {
    return(FALSE)
  }
  grepl("^~", path) ||
    grepl("^[a-zA-Z]:", path) ||
    grepl("^/", path) ||
    grepl("^//", path)
}

#' Resolve a yaml-declared data/code path against a study root
#'
#' Absolute paths and \code{~/...} stay outside the study tree. Relative paths
#' join \code{study_root}.
#'
#' @param path Declared path from yaml \code{inputs:} / \code{data:}.
#' @param study_root Study repository root.
#' @return Normalized path.
#' @keywords internal
resolve_declared_path <- function(path, study_root) {
  path <- trimws(gsub("\\", "/", as.character(path)[[1]], fixed = TRUE))
  if (grepl("^~", path)) {
    path <- path.expand(path)
  }
  if (is_absolute_declared_path(path)) {
    if (!study_resolution_is_local(study_root)) {
      stop(
        "Absolute or home-relative paths are only allowed for local unpublished folders: ",
        path,
        call. = FALSE
      )
    }
    return(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  if (grepl("(^|/)\\.\\.(/|$)", path)) {
    stop("Study path must not contain '..': ", path, call. = FALSE)
  }
  if (is.null(study_root) || !nzchar(as.character(study_root)[[1]])) {
    return(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  resolved <- normalizePath(file.path(study_root, path), winslash = "/", mustWork = FALSE)
  if (!study_resolution_is_local(study_root) && !path_is_under_root(resolved, study_root)) {
    stop("Study path escapes the study root: ", path, call. = FALSE)
  }
  resolved
}

#' Candidate paths for a replication data file
#'
#' Checks (1) an absolute / \code{~/...} yaml path as written, (2) the study
#' checkout at \code{study_root/<rel_path>}, (3) a sibling monorepo study repo
#' when configured, then (4) deployed Shiny data at
#' \code{<study_data_root>/data/<study_folder>/<basename>}.
#'
#' @param rel_path Path relative to study root (e.g. \code{data/file.dta}), or
#'   an absolute / home-relative path.
#' @param study_root Normalized study repository root.
#' @param meta Parsed replication metadata.
#' @param ctx Optional paper context.
#' @return Character vector of paths checked.
#' @keywords internal
study_data_file_candidates <- function(rel_path, study_root, meta, ctx = NULL) {
  rel_path <- gsub("\\", "/", as.character(rel_path), fixed = TRUE)
  if (is_absolute_declared_path(rel_path)) {
    return(unique(resolve_declared_path(rel_path, study_root)))
  }
  file_name <- basename(rel_path)
  study_name <- study_data_folder_name(meta, ctx)
  root <- study_data_root(ctx)
  candidates <- c(file.path(study_root, rel_path))

  doi <- NULL
  if (!is.null(meta$paper$doi) && length(meta$paper$doi) > 0L) {
    doi <- normalize_doi(as.character(meta$paper$doi[[1]]))
  } else if (!is.null(ctx) && is.list(ctx) && !is.null(ctx$doi) && nzchar(ctx$doi)) {
    doi <- normalize_doi(as.character(ctx$doi))
  }
  if (!is.null(doi) && nzchar(doi)) {
    local_study <- resolve_local_study_folder(doi)
    if (!is.null(local_study)) {
      local_data <- file.path(local_study, rel_path)
      study_norm <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
      local_norm <- normalizePath(local_study, winslash = "/", mustWork = FALSE)
      if (!identical(study_norm, local_norm)) {
        candidates <- c(candidates, local_data)
      }
    }
  }

  candidates <- c(
    candidates,
    file.path(root, "data", study_name, file_name)
  )
  unique(candidates)
}

#' Summarize a directory for error messages
#'
#' @param path Directory path.
#' @return Character scalar.
#' @keywords internal
describe_working_directory <- function(path = getwd()) {
  if (is.null(path) || !nzchar(path) || !dir.exists(path)) {
    return(paste0("Working directory missing: ", path))
  }
  path <- normalizePath(path, winslash = "/", mustWork = FALSE)
  entries <- tryCatch(
    list.files(path, all.files = FALSE),
    error = function(e) character(0)
  )
  data_dir <- file.path(path, "data")
  data_entries <- if (dir.exists(data_dir)) {
    list.files(data_dir, all.files = FALSE)
  } else {
    "(no data/ folder)"
  }
  paste0(
    "Working directory: ", path, "\n",
    "Contents:\n  ", paste(if (length(entries)) entries else "(empty)", collapse = "\n  "),
    "\n",
    "data/:\n  ", paste(if (length(data_entries)) data_entries else "(empty)", collapse = "\n  ")
  )
}

#' @keywords internal
describe_expected_data_folder <- function(root, study_name, rel_path) {
  file_name <- basename(gsub("\\", "/", rel_path, fixed = TRUE))
  expected_dir <- file.path(root, "data", study_name)
  if (!dir.exists(expected_dir)) {
    return(paste0("Expected folder missing: ", expected_dir))
  }
  entries <- tryCatch(
    list.files(expected_dir, all.files = FALSE),
    error = function(e) character(0)
  )
  if (file_name %in% entries) {
    return(paste0("Expected folder exists and contains ", file_name, ": ", expected_dir))
  }
  preview <- if (length(entries)) {
    paste(c(head(entries, 8L), if (length(entries) > 8L) "..." else NULL), collapse = ", ")
  } else {
    "(empty)"
  }
  paste0(
    "Expected folder exists but ", file_name, " not found: ", expected_dir, "\n",
    "  Contents: ", preview
  )
}

#' Resolve a study data file on disk
#'
#' @inheritParams study_data_file_candidates
#' @return List with \code{found}, \code{path}, and \code{checked}.
#' @keywords internal
resolve_study_data_file <- function(rel_path, study_root, meta, ctx = NULL) {
  checked <- study_data_file_candidates(rel_path, study_root, meta, ctx)
  for (candidate in checked) {
    if (file.exists(candidate)) {
      return(list(
        found = TRUE,
        path = normalizePath(candidate, winslash = "/", mustWork = FALSE),
        checked = checked
      ))
    }
  }
  list(found = FALSE, path = NULL, checked = checked)
}

#' Link or copy a data file into the study tree for Stata
#'
#' @param from Source file path.
#' @param to Target path under \code{study_root}.
#' @keywords internal
link_or_copy_study_data_file <- function(from, to) {
  dir.create(dirname(to), recursive = TRUE, showWarnings = FALSE)
  from <- normalizePath(from, winslash = "/", mustWork = FALSE)
  to <- normalizePath(to, winslash = "/", mustWork = FALSE)
  if (file.exists(to)) {
    if (identical(from, to)) {
      return(invisible(to))
    }
    unlink(to)
  }
  if (.Platform$OS.type == "windows") {
    if (isTRUE(tryCatch(file.link(from, to), error = function(e) FALSE))) {
      return(invisible(to))
    }
  } else if (isTRUE(tryCatch(file.symlink(from, to), error = function(e) FALSE))) {
    return(invisible(to))
  }
  if (!isTRUE(file.copy(from, to, overwrite = TRUE))) {
    stop("Failed to copy data file to ", to, call. = FALSE)
  }
  invisible(to)
}

#' Format an error when a study data file cannot be located
#'
#' @inheritParams resolve_study_data_file
#' @keywords internal
study_data_not_found_message <- function(rel_path, study_root, checked, meta, ctx = NULL) {
  root <- study_data_root(ctx)
  study_name <- study_data_folder_name(meta, ctx)
  file_name <- basename(gsub("\\", "/", rel_path, fixed = TRUE))
  deployed <- file.path(root, "data", study_name, file_name)

  doi <- NULL
  if (!is.null(meta$paper$doi) && length(meta$paper$doi) > 0L) {
    doi <- normalize_doi(as.character(meta$paper$doi[[1]]))
  } else if (!is.null(ctx) && is.list(ctx) && !is.null(ctx$doi) && nzchar(ctx$doi)) {
    doi <- normalize_doi(as.character(ctx$doi))
  }
  local_study <- if (!is.null(doi) && nzchar(doi)) {
    resolve_local_study_folder(doi)
  } else {
    NULL
  }
  local_line <- if (!is.null(local_study)) {
    paste0(
      "Expected sibling study repo: ",
      file.path(local_study, rel_path),
      "\n"
    )
  } else {
    paste0(
      "Sibling study repo not found (set REPLICATE_MONOREPO_ROOT or run ",
      "run_shiny_app() from the monorepo).\n"
    )
  }

  paste0(
    "Data file not found: ", rel_path, "\n",
    "Study folder (code): ", study_root, "\n",
    local_line,
    "Expected Shiny deploy path: ", deployed, "\n",
    "Also checked:\n",
    paste0("  - ", checked, collapse = "\n"),
    "\n\n",
    describe_expected_data_folder(root, study_name, rel_path),
    "\n\n",
    describe_working_directory(root),
    "\n",
    "Large files live either in the sibling study repo (data/ in the repo) ",
    "or at data/<study_folder>/ next to the Shiny app."
  )
}

#' Ensure replication data files exist under a study root
#'
#' Looks in the study checkout, then \code{data/<study_folder>/<file>} under
#' \code{study_data_root}. When found externally, links or copies into
#' \code{study_root} so Stata paths keep working.
#'
#' @param data_files Character vector of paths relative to study root.
#' @param study_root Normalized study repository root.
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @return Invisibly, character vector of resolved paths under \code{study_root}.
#' @keywords internal
ensure_study_data_files <- function(data_files, study_root, meta, ctx = NULL) {
  if (is.null(data_files)) {
    return(invisible(character(0)))
  }
  if (is.list(data_files)) {
    data_files <- unlist(data_files, use.names = FALSE)
  }
  data_files <- as.character(data_files)
  data_files <- data_files[nzchar(data_files)]
  if (length(data_files) == 0L) {
    return(invisible(character(0)))
  }

  # Yaml location wiring (dataverse.files / data_files:) -- fetch before fail
  materialize_declared_data_for_paths(data_files, study_root, meta, ctx = ctx)

  resolved_paths <- vapply(data_files, function(rel_path) {
    if (is_absolute_declared_path(rel_path)) {
      abs_path <- resolve_declared_path(rel_path, study_root)
      if (!file.exists(abs_path)) {
        stop(
          study_data_not_found_message(
            rel_path, study_root, abs_path, meta, ctx
          ),
          call. = FALSE
        )
      }
      return(normalizePath(abs_path, winslash = "/", mustWork = FALSE))
    }
    target <- file.path(study_root, rel_path)
    hit <- resolve_study_data_file(rel_path, study_root, meta, ctx)
    if (!isTRUE(hit$found)) {
      stop(
        study_data_not_found_message(rel_path, study_root, hit$checked, meta, ctx),
        call. = FALSE
      )
    }
    if (!identical(
      normalizePath(hit$path, winslash = "/", mustWork = FALSE),
      normalizePath(target, winslash = "/", mustWork = FALSE)
    )) {
      link_or_copy_study_data_file(hit$path, target)
    }
    normalizePath(target, winslash = "/", mustWork = FALSE)
  }, character(1))

  invisible(resolved_paths)
}
