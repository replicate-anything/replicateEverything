#' Parse one replication.yml R dependency entry
#'
#' Strings are CRAN packages. Maps may declare an explicit non-CRAN source:
#' \code{name} plus \code{github:} (\code{owner/repo} or \code{owner/repo@ref})
#' or \code{url:}.
#'
#' @param item Character scalar or named list from yaml.
#' @return A list with \code{name}, \code{source} (\code{"cran"}, \code{"github"},
#'   or \code{"url"}), and optionally \code{github} / \code{url}.
#' @keywords internal
parse_r_dependency_item <- function(item) {
  if (is.null(item) || (length(item) == 1L && is.na(item))) {
    stop("Empty R dependency entry in replication.yml.", call. = FALSE)
  }

  if (is.character(item) && length(item) == 1L) {
    name <- trimws(item)
    if (!nzchar(name)) {
      stop("Empty R dependency name in replication.yml.", call. = FALSE)
    }
    return(list(name = name, source = "cran"))
  }

  if (!is.list(item)) {
    stop(
      "Invalid R dependency entry in replication.yml: expected a package name ",
      "string or a map with name: and optional github:/url:.",
      call. = FALSE
    )
  }

  name <- trimws(as.character(item$name %|na|% item$package %|na|% ""))
  github <- trimws(as.character(item$github %|na|% ""))
  url <- trimws(as.character(item$url %|na|% ""))

  if (!nzchar(name)) {
    stop(
      "R dependency map in replication.yml must include name: ",
      "(or package:).",
      call. = FALSE
    )
  }
  if (nzchar(github) && nzchar(url)) {
    stop(
      "R dependency '",
      name,
      "' declares both github: and url:; use only one.",
      call. = FALSE
    )
  }
  if (nzchar(github)) {
    return(list(name = name, source = "github", github = github))
  }
  if (nzchar(url)) {
    return(list(name = name, source = "url", url = url))
  }
  list(name = name, source = "cran")
}

#' Parse replication.yml R dependency declarations
#'
#' @param raw Raw yaml value (character vector, list of strings/maps, or NULL).
#' @return List of dependency specs from [parse_r_dependency_item()].
#' @keywords internal
parse_r_dependency_specs <- function(raw) {
  if (is.null(raw)) {
    return(list())
  }
  # yaml may yield a character vector when every entry is a bare string
  if (is.character(raw) && !is.list(raw)) {
    raw <- as.list(raw)
  }
  if (!is.list(raw)) {
    stop(
      "paper.dependencies / r_dependencies must be a yaml list.",
      call. = FALSE
    )
  }
  lapply(raw, parse_r_dependency_item)
}

#' Collect structured R dependency specs from study metadata
#'
#' @param meta Parsed replication metadata.
#' @return List of dependency specs (unique by package name; first wins).
#' @keywords internal
study_declared_r_dependency_specs <- function(meta) {
  chunks <- list(
    meta$paper$dependencies %|na|% NULL,
    meta$r_dependencies %|na|% NULL,
    meta$paper$r_dependencies %|na|% NULL
  )
  specs <- list()
  seen <- character(0)
  for (chunk in chunks) {
    for (spec in parse_r_dependency_specs(chunk)) {
      if (spec$name %in% seen) {
        next
      }
      seen <- c(seen, spec$name)
      specs[[length(specs) + 1L]] <- spec
    }
  }
  specs
}

#' Human-readable source label for a non-CRAN R dependency
#' @keywords internal
r_dependency_source_label <- function(spec) {
  if (identical(spec$source, "github")) {
    return(paste0("github: ", spec$github))
  }
  if (identical(spec$source, "url")) {
    return(paste0("url: ", spec$url))
  }
  "CRAN"
}

#' Suggested manual install command for a non-CRAN R dependency
#' @keywords internal
r_dependency_install_command <- function(spec) {
  if (identical(spec$source, "github")) {
    return(paste0('remotes::install_github("', spec$github, '")'))
  }
  if (identical(spec$source, "url")) {
    return(paste0('remotes::install_url("', spec$url, '")'))
  }
  paste0('install.packages("', spec$name, '")')
}

#' Contributor-facing error when a bare name is not on CRAN
#' @keywords internal
undeclared_non_cran_message <- function(packages) {
  packages <- unique(packages[nzchar(packages)])
  paste0(
    "Package(s) not on CRAN and no explicit non-CRAN source in replication.yml: ",
    paste(packages, collapse = ", "),
    ".\n\n",
    "Contributors: declare the install source in paper.dependencies ",
    "(or r_dependencies), for example:\n\n",
    "  dependencies:\n",
    "    - name: ",
    packages[[1]],
    "\n",
    "      github: owner/repo\n",
    "\n",
    "or:\n\n",
    "  dependencies:\n",
    "    - name: ",
    packages[[1]],
    "\n",
    "      url: https://example.com/",
    packages[[1]],
    "_1.0.tar.gz\n",
    "\n",
    "Do not leave a bare package name unless it is on CRAN. ",
    "replicateEverything will not invent a GitHub URL."
  )
}

#' Whether a package name is listed on the configured CRAN mirror
#'
#' Uses [utils::available.packages()] only -- never guesses GitHub from a
#' failed install.
#'
#' @param package Package name.
#' @param available Optional precomputed available-packages matrix.
#' @keywords internal
is_cran_package_name <- function(package, available = NULL) {
  package <- as.character(package[[1]] %|na|% package)
  if (!nzchar(package)) {
    return(FALSE)
  }
  if (is.null(available)) {
    old_repos <- getOption("repos")
    if (is.null(old_repos) || identical(old_repos[["CRAN"]], "@CRAN@")) {
      options(repos = c(CRAN = "https://cloud.r-project.org"))
      on.exit(options(repos = old_repos), add = TRUE)
    }
    available <- tryCatch(
      utils::available.packages(),
      error = function(e) NULL
    )
  }
  if (is.null(available) || !nrow(available)) {
    return(NA)
  }
  package %in% rownames(available)
}

#' Ensure remotes is available for non-CRAN installs
#' @keywords internal
ensure_remotes_for_install <- function() {
  if (requireNamespace("remotes", quietly = TRUE)) {
    return(invisible(TRUE))
  }
  stop(
    "Installing non-CRAN R packages requires the 'remotes' package. ",
    "Install it with install.packages(\"remotes\"), then retry.",
    call. = FALSE
  )
}

#' Run remotes install for a declared non-CRAN R dependency
#' @keywords internal
run_non_cran_r_install <- function(spec) {
  ensure_remotes_for_install()
  if (identical(spec$source, "github")) {
    remotes::install_github(spec$github, upgrade = "never")
  } else if (identical(spec$source, "url")) {
    remotes::install_url(spec$url, upgrade = "never")
  } else {
    stop("Internal error: run_non_cran_r_install on CRAN spec.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Confirm (interactive) then install one declared non-CRAN R dependency
#'
#' Non-interactive sessions never silent-install: they stop with a message
#' naming the package and declared source.
#'
#' @param spec Dependency spec with \code{source} \code{"github"} or \code{"url"}.
#' @param ask Logical. When \code{NULL}, uses [interactive()].
#' @keywords internal
confirm_and_install_non_cran_r <- function(spec, ask = NULL) {
  if (is.null(ask)) {
    ask <- interactive()
  }
  label <- r_dependency_source_label(spec)
  cmd <- r_dependency_install_command(spec)
  prompt <- paste0(
    "Non-CRAN R package '",
    spec$name,
    "' is declared from ",
    label,
    ".\nInstall with ",
    cmd,
    "?"
  )

  if (!isTRUE(ask)) {
    stop(
      "Non-CRAN R package '",
      spec$name,
      "' is declared from ",
      label,
      " but install_dependencies() will not silent-install non-CRAN sources ",
      "in a non-interactive session.\n",
      "Run install_dependencies() interactively to confirm, or install ",
      "manually with:\n  ",
      cmd,
      call. = FALSE
    )
  }

  ans <- utils::askYesNo(prompt, default = FALSE)
  if (!isTRUE(ans)) {
    stop(
      "Declined install of non-CRAN package '",
      spec$name,
      "' (",
      label,
      ").",
      call. = FALSE
    )
  }

  message("Installing ", spec$name, " from ", label, " ...")
  run_non_cran_r_install(spec)

  if (!requireNamespace(spec$name, quietly = TRUE)) {
    stop(
      "Declared non-CRAN install finished but package '",
      spec$name,
      "' is still not loadable (",
      label,
      ").",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

#' Install missing packages from structured R dependency specs
#'
#' CRAN strings install via [utils::install.packages()]. Declared
#' \code{github:}/\code{url:} sources ask for confirmation when interactive.
#' Bare names that are not on CRAN stop with a contributor-facing message.
#'
#' @param specs List of specs from [parse_r_dependency_specs()].
#' @param ask Passed to [confirm_and_install_non_cran_r()]; \code{NULL} means
#'   [interactive()].
#' @return Invisibly \code{TRUE}.
#' @keywords internal
install_r_dependency_specs <- function(specs, ask = NULL) {
  if (length(specs) == 0L) {
    return(invisible(TRUE))
  }

  names <- vapply(specs, function(s) s$name, character(1))
  missing_idx <- which(
    !vapply(names, requireNamespace, logical(1), quietly = TRUE)
  )
  if (length(missing_idx) == 0L) {
    message("R packages already satisfied: ", paste(unique(names), collapse = ", "))
    return(invisible(TRUE))
  }

  missing_specs <- specs[missing_idx]
  cran_specs <- list()
  remote_specs <- list()
  bare_unknown <- character(0)

  old_repos <- getOption("repos")
  on.exit(options(repos = old_repos), add = TRUE)
  if (is.null(old_repos) || identical(old_repos[["CRAN"]], "@CRAN@")) {
    options(repos = c(CRAN = "https://cloud.r-project.org"))
  }
  available <- tryCatch(
    utils::available.packages(),
    error = function(e) NULL
  )

  for (spec in missing_specs) {
    if (identical(spec$source, "github") || identical(spec$source, "url")) {
      remote_specs[[length(remote_specs) + 1L]] <- spec
      next
    }
    on_cran <- is_cran_package_name(spec$name, available = available)
    if (isTRUE(on_cran)) {
      cran_specs[[length(cran_specs) + 1L]] <- spec
    } else if (isFALSE(on_cran)) {
      bare_unknown <- c(bare_unknown, spec$name)
    } else {
      stop(
        "Could not query CRAN to verify whether '",
        spec$name,
        "' is a CRAN package. ",
        "If it is non-CRAN, declare github: or url: in replication.yml; ",
        "replicateEverything will not invent a source.",
        call. = FALSE
      )
    }
  }

  if (length(bare_unknown) > 0L) {
    stop(undeclared_non_cran_message(bare_unknown), call. = FALSE)
  }

  if (length(cran_specs) > 0L) {
    cran_names <- vapply(cran_specs, function(s) s$name, character(1))
    message("Installing R packages (CRAN): ", paste(cran_names, collapse = ", "))
    utils::install.packages(cran_names, quiet = TRUE)
    still <- cran_names[
      !vapply(cran_names, requireNamespace, logical(1), quietly = TRUE)
    ]
    if (length(still) > 0L) {
      stop(
        "Unable to install R packages from CRAN: ",
        paste(still, collapse = ", "),
        call. = FALSE
      )
    }
  }

  for (spec in remote_specs) {
    confirm_and_install_non_cran_r(spec, ask = ask)
  }

  invisible(TRUE)
}
