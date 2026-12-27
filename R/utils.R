#' @importFrom utils read.csv write.csv download.file head tail modifyList URLdecode
#' @importFrom stats na.omit setNames coef vcov
#' @importFrom grDevices dev.off png
NULL

#' NA-aware null-coalescing infix
#'
#' Returns \code{b} when \code{a} is \code{NULL} or a scalar \code{NA},
#' and otherwise returns \code{a}. Distinct from base R \code{\%||\%},
#' which only treats \code{NULL} as missing.
#'
#' @name grapes-or-na-or-grapes
#' @keywords internal
#' @param a Left-hand value.
#' @param b Fallback used when \code{a} is missing.
`%|na|%` <- function(a, b) {
  if (is.null(a) || (length(a) == 1L && is.na(a))) b else a
}

#' Report progress to UIs (Shiny) and the R console
#'
#' Invokes \code{getOption("replicateEverything.progress")} when set, and also
#' emits a \code{message()} so console users see the same text.
#'
#' @param msg Character status line.
#' @keywords internal
replicate_progress <- function(msg) {
  if (is.null(msg) || !nzchar(as.character(msg))) {
    return(invisible(NULL))
  }
  msg <- as.character(msg)
  cb <- getOption("replicateEverything.progress", NULL)
  if (is.function(cb)) {
    tryCatch(cb(msg), error = function(e) NULL)
  }
  message(msg)
  invisible(NULL)
}

#' Whether replication runs may install missing dependencies
#'
#' Live Run and Shiny verify only. Maintainer builds set
#' \code{options(replicateEverything.install_dependencies = TRUE)} (as
#' \code{build_study_outputs(install_deps = TRUE)} does).
#'
#' @param want Caller requested \code{install_deps = TRUE}.
#' @return Logical scalar.
#' @keywords internal
allow_dependency_install <- function(want = FALSE) {
  isTRUE(want) &&
    isTRUE(getOption("replicateEverything.install_dependencies", FALSE))
}

#' Whether study-package GitHub installs are allowed
#'
#' Display, [get_code()], [list_replications()], and Live Run must not
#' install or upgrade study packages from GitHub. Maintainers opt in via
#' [install_dependencies()] or \code{build_study_outputs(install_deps = TRUE)},
#' which set \code{options(replicateEverything.install_dependencies = TRUE)}.
#'
#' @return Logical scalar.
#' @keywords internal
allow_study_package_github_install <- function() {
  isTRUE(getOption("replicateEverything.install_dependencies", FALSE))
}
