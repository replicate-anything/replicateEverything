#' Study YAML location and file-path code: contract
#'
#' Root \code{replication.yml} is preferred. Package-shaped repos may keep
#' the same file at \code{inst/replication.yml}. Either location is the
#' YAML contract; neither selects a separate execution engine.
#'
#' @name study_yaml
#' @keywords internal
NULL

#' Relative YAML paths tried under a study root
#' @keywords internal
study_yaml_rel_paths <- function() {
  c("replication.yml", file.path("inst", "replication.yml"))
}

#' Absolute path to the study YAML, if present
#'
#' @param study_root Study repository root.
#' @return Normalized YAML path, or \code{NULL}.
#' @keywords internal
study_replication_yaml_path <- function(study_root) {
  if (is.null(study_root) || length(study_root) != 1L || is.na(study_root) ||
      !nzchar(study_root) || !dir.exists(study_root)) {
    return(NULL)
  }
  for (rel in study_yaml_rel_paths()) {
    path <- file.path(study_root, rel)
    if (file.exists(path)) {
      return(normalizePath(path, winslash = "/", mustWork = FALSE))
    }
  }
  NULL
}

#' Whether a directory is a study root with explicit YAML
#' @keywords internal
study_has_replication_yaml <- function(study_root) {
  !is.null(study_replication_yaml_path(study_root))
}

#' Whether a yaml \code{code:} value is a file path
#'
#' File paths contain \code{/} or a script extension (\code{.R}, \code{.do},
#' \code{.py}, \code{.ipynb}). Bare function names return \code{FALSE}.
#' @keywords internal
yaml_code_is_file_path <- function(code) {
  code <- as.character(code[[1]] %|na|% "")
  if (!nzchar(code)) {
    return(FALSE)
  }
  grepl("[/\\\\]", code) || grepl("\\.(R|r|do|py|ipynb)$", code)
}

#' Whether every yaml step \code{code:} value is a file path
#' @keywords internal
yaml_meta_uses_file_code_paths <- function(meta) {
  steps <- meta$steps %|na|% list()
  if (!length(steps)) {
    return(FALSE)
  }
  all(vapply(steps, function(step) {
    code <- as.character(step$code[[1]] %|na|% step$code %|na|% "")
    yaml_code_is_file_path(code)
  }, logical(1)))
}

#' Require a file path in step \code{code:}
#'
#' Bare function names are rejected. There is no silent rewrite onto the
#' YAML runner.
#'
#' @param step Normalized or raw step entry.
#' @keywords internal
assert_step_code_is_file <- function(step) {
  id <- as.character(step$id %|na|% "?")
  code <- as.character(step$code[[1]] %|na|% step$code %|na|% "")
  if (!nzchar(code)) {
    return(invisible(NULL))
  }
  if (!yaml_code_is_file_path(code)) {
    stop(
      "Step '", id, "' uses a bare function name in code: '", code, "'. ",
      "Every step must declare a file path such as code/tab_1.R or R/tab_1.R. ",
      "Bare make_* names are no longer executed; update replication.yml.",
      call. = FALSE
    )
  }
  invisible(NULL)
}

#' Confine a declared study-relative path under a study root
#'
#' @param rel Declared relative path.
#' @param study_root Study root.
#' @param ctx Optional paper context.
#' @return Normalized path under \code{study_root}.
#' @keywords internal
confine_study_rel_path <- function(rel, study_root, ctx = NULL) {
  allow_abs <- study_resolution_is_local(study_root, ctx)
  assert_study_rel_path(rel, study_root, allow_absolute = allow_abs)
}

#' Reject remote/relative YAML paths that escape with \code{..}
#' @keywords internal
assert_remote_rel_path <- function(rel) {
  rel <- trimws(gsub("\\\\", "/", as.character(rel[[1]] %|na|% "")))
  if (!nzchar(rel)) {
    stop("Empty study path.", call. = FALSE)
  }
  if (grepl("(^|/)\\.\\.(/|$)", rel)) {
    stop("Study path must not contain '..': ", rel, call. = FALSE)
  }
  if (grepl("^https?://", rel, ignore.case = TRUE)) {
    stop("Study path must be relative, not a URL: ", rel, call. = FALSE)
  }
  rel
}
