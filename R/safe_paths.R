#' Path and archive safety for hosted / non-local study resolution
#'
#' @name safe_paths
#' @keywords internal
NULL

#' Whether a path is inside a root directory
#' @keywords internal
canon_fs_path <- function(path) {
  path <- as.character(path[[1]] %|na|% "")
  if (!nzchar(path)) {
    return("")
  }
  if (file.exists(path) || dir.exists(path)) {
    return(normalizePath(path, winslash = "/", mustWork = TRUE))
  }
  parent <- dirname(path)
  rest <- basename(path)
  while (!dir.exists(parent) && !identical(parent, dirname(parent))) {
    rest <- file.path(basename(parent), rest)
    parent <- dirname(parent)
  }
  if (dir.exists(parent)) {
    parent_n <- normalizePath(parent, winslash = "/", mustWork = TRUE)
    return(gsub("\\\\", "/", file.path(parent_n, rest), fixed = TRUE))
  }
  normalizePath(path, winslash = "/", mustWork = FALSE)
}

#' Whether a path is inside a root directory
#' @keywords internal
path_is_under_root <- function(path, root) {
  if (is.null(path) || is.null(root) || !nzchar(path) || !nzchar(root)) {
    return(FALSE)
  }
  path_n <- canon_fs_path(path)
  root_n <- canon_fs_path(root)
  if (.Platform$OS.type == "windows") {
    path_n <- tolower(path_n)
    root_n <- tolower(root_n)
  }
  identical(path_n, root_n) || startsWith(path_n, paste0(root_n, "/"))
}

#' Whether study resolution is a local unpublished / checkout folder
#'
#' Hosted cache checkouts and remote materializations are not local.
#' Absolute and \code{~/} yaml inputs stay allowed only for local folders.
#'
#' @param study_root Resolved study root.
#' @param ctx Optional paper context.
#' @return Logical scalar.
#' @keywords internal
study_resolution_is_local <- function(study_root = NULL, ctx = NULL) {
  if (isTRUE(getOption("replicate_shiny.hosted", FALSE))) {
    return(FALSE)
  }
  root <- study_root %|na|% (if (!is.null(ctx)) ctx$local_root else NULL)
  if (is.null(root) || !nzchar(as.character(root[[1]] %|na|% ""))) {
    return(FALSE)
  }
  root <- normalizePath(as.character(root[[1]]), winslash = "/", mustWork = FALSE)
  cache_root <- tryCatch(
    normalizePath(
      getOption("replicateEverything.study_cache_root", default_study_cache_root()),
      winslash = "/",
      mustWork = FALSE
    ),
    error = function(e) ""
  )
  if (nzchar(cache_root) && path_is_under_root(root, cache_root)) {
    return(FALSE)
  }
  TRUE
}

#' Reject yaml paths that escape the study root
#'
#' @param rel Declared relative path.
#' @param study_root Study root.
#' @param allow_absolute Keep absolute / \code{~/} paths for local unpublished folders.
#' @return Normalized path.
#' @keywords internal
assert_study_rel_path <- function(rel, study_root, allow_absolute = FALSE) {
  rel <- trimws(gsub("\\\\", "/", as.character(rel[[1]] %|na|% "")))
  if (!nzchar(rel)) {
    stop("Empty study path.", call. = FALSE)
  }
  if (grepl("(^|/)\\.\\.(/|$)", rel)) {
    stop("Study path must not contain '..': ", rel, call. = FALSE)
  }
  if (is_absolute_declared_path(rel) || grepl("^~", rel)) {
    if (!isTRUE(allow_absolute)) {
      stop(
        "Absolute or home-relative paths are only allowed for local unpublished folders: ",
        rel,
        call. = FALSE
      )
    }
    resolved <- resolve_declared_path(rel, study_root)
    return(resolved)
  }
  resolved <- resolve_declared_path(rel, study_root)
  if (!path_is_under_root(resolved, study_root)) {
    stop("Study path escapes the study root: ", rel, call. = FALSE)
  }
  if (file.exists(resolved) || dir.exists(resolved)) {
    real <- tryCatch(
      normalizePath(resolved, winslash = "/", mustWork = TRUE),
      error = function(e) resolved
    )
    if (!path_is_under_root(real, study_root)) {
      stop("Study path resolves through a symlink outside the study root: ", rel, call. = FALSE)
    }
  }
  resolved
}

#' List zip members and reject unsafe names
#' @keywords internal
assert_safe_zip_archive <- function(zip_path) {
  listing <- tryCatch(
    utils::unzip(zip_path, list = TRUE),
    error = function(e) {
      stop("Could not read zip archive: ", conditionMessage(e), call. = FALSE)
    }
  )
  names <- as.character(listing$Name %|na|% character(0))
  if (!length(names)) {
    stop("Zip archive is empty.", call. = FALSE)
  }
  for (nm in names) {
    n <- gsub("\\\\", "/", nm)
    if (grepl("(^|/)\\.\\.(/|$)", n) || grepl("^/", n) || grepl("^[A-Za-z]:", n)) {
      stop("Zip archive contains an unsafe path: ", nm, call. = FALSE)
    }
  }
  invisible(names)
}

#' Unzip after rejecting `..` and absolute archive entries
#' @keywords internal
safe_unzip <- function(zip_path, exdir) {
  assert_safe_zip_archive(zip_path)
  dir.create(exdir, recursive = TRUE, showWarnings = FALSE)
  utils::unzip(zip_path, exdir = exdir)
  extracted <- list.files(exdir, recursive = TRUE, full.names = TRUE, all.files = TRUE, no.. = TRUE)
  for (f in extracted) {
    if (!path_is_under_root(f, exdir)) {
      unlink(exdir, recursive = TRUE, force = TRUE)
      stop("Unzip wrote a file outside the scratch directory.", call. = FALSE)
    }
    real <- tryCatch(
      normalizePath(f, winslash = "/", mustWork = TRUE),
      error = function(e) f
    )
    if (!path_is_under_root(real, exdir)) {
      unlink(exdir, recursive = TRUE, force = TRUE)
      stop("Unzip extracted a symlink outside the scratch directory.", call. = FALSE)
    }
  }
  invisible(exdir)
}

#' Environment variables that must not reach study engines
#' @keywords internal
study_secret_env_names <- function() {
  c(
    "GITHUB_PAT",
    "GITHUB_TOKEN",
    "GH_TOKEN",
    "GITHUB_PAT_PUBLIC",
    "GITHUB_ENTERPRISE_TOKEN",
    "GH_ENTERPRISE_TOKEN",
    "SSH_AUTH_SOCK",
    "SSH_AGENT_PID",
    "SSH_ASKPASS",
    "REPLICATE_REGISTRY_TOKEN",
    "REGISTRY_TOKEN",
    "REPLICATE_GITHUB_TOKEN"
  )
}

#' Copy the process environment without registry / GitHub / SSH secrets
#' @keywords internal
study_execution_env <- function(extra = NULL) {
  env <- Sys.getenv()
  drop <- intersect(names(env), study_secret_env_names())
  if (length(drop)) {
    env <- env[setdiff(names(env), drop)]
  }
  if (!is.null(extra) && length(extra)) {
    extra <- extra[nzchar(names(extra))]
    env[names(extra)] <- extra
  }
  env
}
