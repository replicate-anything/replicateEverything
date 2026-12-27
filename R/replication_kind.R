#' Classify a registry study by materials layout
#'
#' Layout never selects a separate execution engine. Studies with a study
#' repository slug are \code{"folder"}; otherwise \code{"registry"}.
#'
#' @param meta Parsed replication metadata (registry stub or full yaml).
#' @param ctx Optional paper context from [paper_context()].
#' @return \code{"folder"} or \code{"registry"}.
#' @keywords internal
replication_kind <- function(meta, ctx = NULL) {
  if (is.null(meta)) {
    return("registry")
  }
  if (is_folder_study_replication(meta, ctx)) {
    return("folder")
  }
  "registry"
}

#' Materialize study materials for maintainer probes and installs
#'
#' Folder studies are cloned/cached locally. There is no study-as-package
#' materialization path.
#'
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @return List with \code{kind}, \code{root}, \code{meta}, and optional
#'   \code{package}.
#' @keywords internal
materialize_study <- function(meta, ctx) {
  kind <- replication_kind(meta, ctx)
  if (identical(kind, "folder")) {
    root <- ensure_study_folder_local(meta, ctx)
    full_meta <- complete_folder_study_meta(meta, root)
    return(list(
      kind = kind,
      root = root,
      meta = full_meta,
      package = NULL
    ))
  }
  list(kind = kind, root = NULL, meta = meta, package = NULL)
}

#' Display output directory for a study
#'
#' Canonical directory is \code{outputs/} under the study root. YAML may
#' remap individual step outputs; this helper reports the study-level default.
#'
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @param installed Ignored; retained for call-site compatibility.
#' @param package Ignored; retained for call-site compatibility.
#' @return Normalized directory path or \code{NULL}.
#' @keywords internal
study_output_dir <- function(
  meta,
  ctx = NULL,
  installed = TRUE,
  package = NULL
) {
  kind <- replication_kind(meta, ctx)
  if (!identical(kind, "folder") && !identical(kind, "registry")) {
    return(NULL)
  }
  root <- resolve_study_folder_path(meta, ctx)
  if (
    (is.null(root) || !nzchar(root) || !dir.exists(root)) &&
    !is.null(ctx) &&
    !is.null(ctx$local_root) &&
    dir.exists(ctx$local_root) &&
    study_has_replication_yaml(ctx$local_root)
  ) {
    root <- ctx$local_root
  }
  if (is.null(root) || !dir.exists(root)) {
    return(NULL)
  }
  normalizePath(
    file.path(root, "outputs"),
    winslash = "/",
    mustWork = FALSE
  )
}

#' @rdname study_output_dir
#' @keywords internal
study_artifact_dir <- function(
  meta,
  ctx = NULL,
  installed = TRUE,
  package = NULL
) {
  study_output_dir(meta, ctx = ctx, installed = installed, package = package)
}

#' Manifest path for a study's precomputed display outputs
#'
#' @inheritParams study_artifact_dir
#' @return Character path or \code{NULL}.
#' @keywords internal
study_manifest_path <- function(meta, ctx = NULL, installed = TRUE, package = NULL) {
  art_dir <- study_artifact_dir(meta, ctx, installed = installed, package = package)
  if (is.null(art_dir) || !nzchar(art_dir)) {
    return(NULL)
  }
  file.path(art_dir, "manifest.json")
}

#' Maintainer build function name for a study kind
#'
#' @param kind Output of [replication_kind()].
#' @return \code{"build_study_outputs"}.
#' @keywords internal
study_build_function <- function(kind) {
  "build_study_outputs"
}
