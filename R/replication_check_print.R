#' Print a replication checklist result
#'
#' @param x Result from [check_and_bake_study()], [register_study()], or the
#'   internal checklist (`check_replication()`).
#' @param ... Ignored.
#' @keywords internal
#' @exportS3Method print package_replication_check
print.package_replication_check <- function(x, ...) {
  print_replication_check(x, label = "package")
  invisible(x)
}

#' @rdname print.package_replication_check
#' @exportS3Method print folder_replication_check
print.folder_replication_check <- function(x, ...) {
  print_replication_check(x, label = "folder")
  invisible(x)
}

#' @rdname print.package_replication_check
#' @exportS3Method print replication_check
print.replication_check <- function(x, ...) {
  label <- if (inherits(x, "folder_replication_check")) "folder" else "package"
  print_replication_check(x, label = label)
  invisible(x)
}

#' @keywords internal
print_replication_check <- function(x, label = "study") {
  if (!is.data.frame(x$checks)) {
    print(unclass(x))
    return(invisible(x))
  }
  cat(if (isTRUE(x$ok)) "PASS" else "FAIL", " - ", label, " replication checklist\n", sep = "")
  path <- x$study_path %|na|% x$package_path %|na|% NA_character_
  if (!is.null(path) && length(path) == 1L && !is.na(path) && nzchar(path)) {
    cat("Location:", path, "\n")
  }
  for (i in seq_len(nrow(x$checks))) {
    mark <- if (isTRUE(x$checks$passed[i])) "[ok]" else "[x]"
    cat(" ", mark, " ", x$checks$check[i], ": ", x$checks$message[i], "\n", sep = "")
  }
  invisible(x)
}

#' Compact TOC summary from a check_and_bake / checklist result
#'
#' Pure helper over \code{result$checks}: pass/fail counts and failed check
#' names. Suitable for console paste or a small JSON sidecar.
#'
#' @param result Checklist result (\code{replication_check} list with
#'   \code{ok} / \code{checks}).
#' @return List of class \code{check_and_bake_toc}.
#' @keywords internal
check_and_bake_toc <- function(result) {
  checks <- result$checks %|na|% NULL
  if (!is.data.frame(checks) || nrow(checks) < 1L) {
    toc <- list(
      ok = isTRUE(result$ok),
      n_pass = 0L,
      n_fail = 0L,
      n_total = 0L,
      failed = character(0),
      study_path = as.character(
        result$study_path %|na|% result$package_path %|na|% ""
      ),
      folder = as.character(result$folder %|na|% "")
    )
    return(structure(toc, class = c("check_and_bake_toc", "list")))
  }
  passed <- as.logical(checks$passed %|na|% FALSE)
  passed[is.na(passed)] <- FALSE
  failed_names <- as.character(checks$check[!passed] %|na|% character(0))
  toc <- list(
    ok = isTRUE(result$ok) || (length(failed_names) == 0L && all(passed)),
    n_pass = as.integer(sum(passed)),
    n_fail = as.integer(sum(!passed)),
    n_total = as.integer(nrow(checks)),
    failed = failed_names,
    study_path = as.character(
      result$study_path %|na|% result$package_path %|na|% ""
    ),
    folder = as.character(result$folder %|na|% "")
  )
  structure(toc, class = c("check_and_bake_toc", "list"))
}

#' Pasteable one-block text for a [check_and_bake_toc()] summary
#' @keywords internal
format_check_and_bake_toc <- function(toc) {
  if (!is.list(toc)) {
    return("")
  }
  status <- if (isTRUE(toc$ok)) "PASS" else "FAIL"
  lines <- c(
    sprintf(
      "check_and_bake TOC: %s (%s/%s passed)",
      status,
      as.integer(toc$n_pass %|na|% 0L),
      as.integer(toc$n_total %|na|% 0L)
    )
  )
  path <- as.character(toc$study_path %|na|% "")
  if (nzchar(path)) {
    lines <- c(lines, paste0("location: ", path))
  }
  folder <- as.character(toc$folder %|na|% "")
  if (nzchar(folder)) {
    lines <- c(lines, paste0("folder: ", folder))
  }
  failed <- as.character(toc$failed %|na|% character(0))
  if (length(failed)) {
    lines <- c(lines, paste0("failed: ", paste(failed, collapse = ", ")))
  } else {
    lines <- c(lines, "failed: (none)")
  }
  paste(lines, collapse = "\n")
}

#' Write a small TOC JSON next to study outputs (optional sidecar)
#'
#' @param toc Result of [check_and_bake_toc()].
#' @param study_root Study repository root.
#' @return Path written, or \code{NULL} on skip / failure.
#' @keywords internal
write_check_and_bake_toc <- function(toc, study_root) {
  root <- as.character(study_root %|na|% "")
  if (!nzchar(root) || !dir.exists(root)) {
    return(NULL)
  }
  out_dir <- file.path(root, "outputs")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(out_dir, "check_and_bake_toc.json")
  payload <- list(
    ok = isTRUE(toc$ok),
    n_pass = as.integer(toc$n_pass %|na|% 0L),
    n_fail = as.integer(toc$n_fail %|na|% 0L),
    n_total = as.integer(toc$n_total %|na|% 0L),
    failed = as.list(as.character(toc$failed %|na|% character(0))),
    study_path = as.character(toc$study_path %|na|% ""),
    folder = as.character(toc$folder %|na|% ""),
    generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  )
  ok <- tryCatch({
    jsonlite::write_json(payload, path, auto_unbox = TRUE, pretty = TRUE)
    TRUE
  }, error = function(e) FALSE)
  if (isTRUE(ok)) path else NULL
}
