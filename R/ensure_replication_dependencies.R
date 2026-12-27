#' Ensure replication package dependencies are available
#'
#' @param replication_meta A single replication entry from \code{replication.yml}.
#' @param paper_meta Optional paper-level metadata list.
#' @param install_missing Logical. Install missing packages when \code{TRUE}
#'   (maintainer path only). Non-CRAN sources require an explicit
#'   \code{github:}/\code{url:} declaration and interactive confirmation.
#'
#' @importFrom stats na.omit
#'
#' @return Invisibly \code{TRUE}.
#' @keywords internal
ensure_replication_dependencies <- function(
  replication_meta,
  paper_meta = NULL,
  install_missing = FALSE
) {
  specs <- list()
  if (!is.null(paper_meta) && !is.null(paper_meta$dependencies)) {
    specs <- c(specs, parse_r_dependency_specs(paper_meta$dependencies))
  }

  if (!is.null(replication_meta) && !is.null(replication_meta$dependencies)) {
    # Entry-level dependencies are engine-specific (Stata SSC, pip, etc.).
    if (identical(replication_engine(replication_meta, paper_meta), "r")) {
      specs <- c(specs, parse_r_dependency_specs(replication_meta$dependencies))
    }
  }

  if (length(specs) == 0L) {
    prepare_r_replication_search_path(character(0))
    return(invisible(TRUE))
  }

  # Deduplicate by package name (first declaration wins).
  seen <- character(0)
  uniq <- list()
  for (spec in specs) {
    if (spec$name %in% seen) {
      next
    }
    seen <- c(seen, spec$name)
    uniq[[length(uniq) + 1L]] <- spec
  }
  specs <- uniq

  names <- vapply(specs, function(s) s$name, character(1))
  missing_idx <- which(
    !vapply(names, requireNamespace, logical(1), quietly = TRUE)
  )

  if (length(missing_idx) == 0L) {
    prepare_r_replication_search_path(names)
    return(invisible(TRUE))
  }

  missing_names <- names[missing_idx]

  if (!install_missing) {
    stop(
      "Missing required replication dependencies: ",
      paste(missing_names, collapse = ", "),
      ".\n\n",
      maintainer_dependency_hint(),
      call. = FALSE
    )
  }

  install_r_dependency_specs(specs[missing_idx])
  prepare_r_replication_search_path(names)
  invisible(TRUE)
}

#' Keep dplyr verbs visible when a previous study attached plyr
#'
#' Portfolio audits share one R session. A study that attaches \pkg{plyr}
#' masks \code{dplyr::count()}, \code{summarise()}, and related verbs for
#' later studies. Detach \pkg{plyr} unless the current study declares it.
#' When both are declared, reattach \pkg{dplyr} in front of \pkg{plyr}.
#'
#' @param declared Character vector of package names declared by the study.
#' @keywords internal
prepare_r_replication_search_path <- function(declared = character(0)) {
  declared <- unique(as.character(declared))
  declared <- declared[nzchar(declared)]
  plyr_declared <- "plyr" %in% declared
  dplyr_needed <- any(c("dplyr", "tidyverse") %in% declared)

  if (!plyr_declared && "package:plyr" %in% search()) {
    try(detach("package:plyr", unload = FALSE), silent = TRUE)
  }

  if (isTRUE(dplyr_needed)) {
    dplyr_attached <- "package:dplyr" %in% search()
    plyr_attached <- "package:plyr" %in% search()
    plyr_masks_dplyr <- FALSE
    if (dplyr_attached && plyr_attached) {
      plyr_pos <- match("package:plyr", search())
      dplyr_pos <- match("package:dplyr", search())
      plyr_masks_dplyr <- !is.na(plyr_pos) && !is.na(dplyr_pos) && plyr_pos < dplyr_pos
    }
    if (!dplyr_attached || isTRUE(plyr_masks_dplyr)) {
      if (isTRUE(plyr_masks_dplyr)) {
        try(detach("package:dplyr", unload = FALSE), silent = TRUE)
      }
      if (!requireNamespace("dplyr", quietly = TRUE)) {
        stop(
          "Study declares dplyr, but dplyr is not installed. ",
          "Install it on a maintainer machine; Live Run does not install packages.",
          call. = FALSE
        )
      }
      if (!"package:dplyr" %in% search()) {
        suppressPackageStartupMessages(
          attachNamespace("dplyr")
        )
      }
    }
  }

  invisible(TRUE)
}

#' Retry an expression after installing a missing package
#'
#' @param expr Expression to evaluate.
#' @param install_missing Logical. Whether package installation is allowed.
#' @param max_attempts Maximum number of attempts.
#'
#' @keywords internal
retry_with_missing_package <- function(
  expr,
  install_missing = FALSE,
  max_attempts = 2
) {
  attempt <- 1L
  repeat {
    result <- tryCatch(
      eval.parent(substitute(expr)),
      error = function(e) e
    )

    if (!inherits(result, "error")) {
      return(result)
    }

    missing_package <- extract_missing_package(result)
    if (is.null(missing_package) || !install_missing || attempt >= max_attempts) {
      stop(result)
    }

    old_repos <- getOption("repos")
    on.exit(options(repos = old_repos), add = TRUE)
    if (is.null(old_repos) || identical(old_repos[["CRAN"]], "@CRAN@")) {
      options(repos = c(CRAN = "https://cloud.r-project.org"))
    }

    utils::install.packages(missing_package, quiet = TRUE)

    if (!requireNamespace(missing_package, quietly = TRUE)) {
      stop(result)
    }

    attempt <- attempt + 1L
  }
}

#' @keywords internal
extract_missing_package <- function(error) {
  message_text <- conditionMessage(error)
  patterns <- c(
    "there is no package called [\u2018']([^\u2019']+)[\u2019']",
    "package [\u2018']([^\u2019']+)[\u2019'] not found",
    "there is no package called \"([^\"]+)\"",
    "there is no package called '([^']+)'"
  )

  for (pattern in patterns) {
    match <- regexec(pattern, message_text, perl = TRUE)
    parts <- regmatches(message_text, match)[[1]]
    if (length(parts) > 1) {
      return(parts[[2]])
    }
  }

  NULL
}
