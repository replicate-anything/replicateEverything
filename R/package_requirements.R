#' Display replication types validated for artifacts
#' @keywords internal
DISPLAY_REPLICATION_TYPES <- c("figure", "table")

#' Record a single checklist result
#' @keywords internal
check_result <- function(name, passed, message = "") {
  data.frame(
    check = name,
    passed = isTRUE(passed),
    message = as.character(message),
    stringsAsFactors = FALSE
  )
}

#' Combine checklist results
#' @keywords internal
bind_check_results <- function(...) {
  do.call(rbind, c(list(...), make.row.names = NULL))
}

#' Parse a GitHub repo slug from a URL or slug string
#'
#' @param location Character. Local path, HTTPS URL, git URL, or `org/repo`.
#' @return Character `org/repo` or `NULL`.
#' @keywords internal
parse_github_slug <- function(location) {
  if (length(location) != 1L || is.na(location) || !nzchar(trimws(location))) {
    return(NULL)
  }
  x <- trimws(location)
  m <- regexpr("^https?://github\\.com/([^/#?]+/[^/#?]+)", x, perl = TRUE)
  if (m > 0) {
    return(substr(x, attr(m, "capture.start"), attr(m, "capture.start") + attr(m, "capture.length") - 1))
  }
  m <- regexpr("^git@github\\.com:([^/]+/[^.]+)(?:\\.git)?$", x, perl = TRUE)
  if (m > 0) {
    return(substr(x, attr(m, "capture.start"), attr(m, "capture.start") + attr(m, "capture.length") - 1))
  }
  if (looks_like_doi_location(x)) {
    return(NULL)
  }
  if (grepl("^[^/\\s]+/[^/\\s]+$", x)) {
    return(x)
  }
  NULL
}

#' Registry folder name from a DOI
#' @keywords internal
doi_to_registry_folder <- function(doi) {
  gsub("/", "_", normalize_doi(doi))
}
