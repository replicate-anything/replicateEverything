#' Detect Stata-style middle initials in author names
#' @keywords internal
is_author_middle_initial <- function(part) {
  grepl("^[A-Za-z]\\.?$", part)
}

#' Whether a name is a BibTeX corporate / institutional author
#' @keywords internal
author_name_is_corporate <- function(name) {
  grepl("^\\{.*\\}$", trimws(as.character(name %|na|% "")))
}

#' Drop BibTeX braces from a corporate author name
#' @keywords internal
strip_corporate_author_braces <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (author_name_is_corporate(name)) {
    return(sub("^\\{(.*)\\}$", "\\1", name))
  }
  name
}

#' Whether a bibliography author string uses BibTeX `and` separators
#' @keywords internal
author_string_is_bibtex <- function(authors_str) {
  authors_str <- trimws(as.character(authors_str %|na|% ""))
  grepl("\\sand\\s", authors_str, ignore.case = TRUE) ||
    author_name_is_corporate(authors_str)
}

#' Split a bibliography author list
#'
#' Prefers BibTeX `Family, Given and Family, Given`. Falls back to the older
#' comma-separated heuristic for legacy free-text strings.
#' @keywords internal
parse_author_names <- function(authors_str) {
  authors_str <- trimws(as.character(authors_str %|na|% ""))
  if (!nzchar(authors_str)) {
    return(character(0))
  }
  if (author_name_is_corporate(authors_str)) {
    return(authors_str)
  }
  if (grepl("\\sand\\s", authors_str, ignore.case = TRUE)) {
    parts <- trimws(unlist(strsplit(authors_str, "(?i)\\s+and\\s+", perl = TRUE)))
    return(parts[nzchar(parts)])
  }
  parts <- trimws(strsplit(authors_str, ",\\s*")[[1]])
  parts <- parts[nzchar(parts)]
  if (length(parts) <= 1L) {
    return(parts)
  }

  authors <- character(0)
  buffer <- parts[[1]]
  for (i in seq(2L, length(parts))) {
    part <- parts[[i]]
    if (!nzchar(buffer) || !grepl("\\s", buffer, perl = TRUE)) {
      buffer <- if (!nzchar(buffer)) part else paste0(buffer, ", ", part)
      if (grepl("\\s", buffer, perl = TRUE)) {
        authors <- c(authors, buffer)
        buffer <- ""
      }
    } else {
      authors <- c(authors, buffer)
      buffer <- part
    }
  }
  if (nzchar(buffer)) {
    authors <- c(authors, buffer)
  }
  authors[nzchar(authors)]
}

#' Whether an author string is already in "Last, First ..." form
#' @keywords internal
author_name_has_comma_form <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (!nzchar(name) || !grepl(",", name, fixed = TRUE)) {
    return(FALSE)
  }
  before <- trimws(sub(",.*$", "", name))
  after <- trimws(sub("^[^,]+,\\s*", "", name))
  nzchar(before) && nzchar(after)
}

#' Format one author as \code{Last, First [Middle ...]}
#' @keywords internal
format_author_name <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (!nzchar(name)) {
    return("Unknown")
  }
  if (author_name_is_corporate(name)) {
    return(strip_corporate_author_braces(name))
  }
  if (author_name_has_comma_form(name)) {
    surname <- trimws(sub(",.*$", "", name))
    given <- trimws(sub("^[^,]+,\\s*", "", name))
    return(paste0(surname, ", ", given))
  }

  parts <- strsplit(name, "\\s+")[[1]]
  parts <- parts[nzchar(parts)]
  if (length(parts) == 0L) {
    return("Unknown")
  }
  if (length(parts) == 1L) {
    return(parts[[1]])
  }

  drop <- rep(FALSE, length(parts))
  if (length(parts) > 2L) {
    drop <- vapply(
      seq_along(parts),
      function(i) {
        i > 1L && i < length(parts) && is_author_middle_initial(parts[[i]])
      },
      logical(1L)
    )
    parts <- parts[!drop]
  }
  if (length(parts) == 1L) {
    return(parts[[1]])
  }
  if (length(parts) == 2L) {
    return(paste0(parts[[2]], ", ", parts[[1]]))
  }
  surname <- if (length(parts) >= 3L) {
    paste(tail(parts, 2L), collapse = " ")
  } else {
    parts[[length(parts)]]
  }
  given <- paste(head(parts, length(parts) - if (length(parts) >= 3L) 2L else 1L), collapse = " ")
  paste0(surname, ", ", given)
}

#' Extract the surname from a single author name
#'
#' Handles "Last, First", middle initials (e.g. \dQuote{Robert A. Blair}),
#' and compound surnames (e.g. \dQuote{Andres Vargas Castillo}).
#' @param name Character scalar.
#' @return Character scalar.
#' @keywords internal
first_author_surname <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (!nzchar(name)) {
    return("Unknown")
  }
  if (author_name_is_corporate(name)) {
    return(strip_corporate_author_braces(name))
  }
  if (author_name_has_comma_form(name)) {
    return(trimws(sub(",.*$", "", name)))
  }

  parts <- strsplit(name, "\\s+")[[1]]
  parts <- parts[nzchar(parts)]
  if (length(parts) == 0L) {
    return("Unknown")
  }
  if (length(parts) == 1L) {
    return(parts[[1]])
  }

  if (length(parts) > 2L) {
    drop <- vapply(
      seq_along(parts),
      function(i) {
        i > 1L && i < length(parts) && is_author_middle_initial(parts[[i]])
      },
      logical(1L)
    )
    parts <- parts[!drop]
  }

  if (length(parts) == 1L) {
    return(parts[[1]])
  }
  if (length(parts) == 2L) {
    return(parts[[2]])
  }

  paste(tail(parts, 2L), collapse = " ")
}

#' Short author label for dropdowns (e.g. Velez et al)
#' @keywords internal
format_author_label <- function(authors_str) {
  authors <- parse_author_names(authors_str)
  if (length(authors) == 0L) {
    return("Unknown")
  }
  if (length(authors) == 1L && author_name_is_corporate(authors[[1]])) {
    return(strip_corporate_author_braces(authors[[1]]))
  }
  if (length(authors) == 1L && !grepl(",", authors[[1]], fixed = TRUE)) {
    return(authors[[1]])
  }
  lead <- first_author_surname(authors[[1]])
  if (length(authors) == 1L) {
    return(lead)
  }
  if (length(authors) == 2L) {
    return(paste0(lead, " and ", first_author_surname(authors[[2]])))
  }
  paste0(lead, " et al")
}

#' Full author list for study details panel
#' @keywords internal
format_authors_summary <- function(authors_str) {
  authors <- parse_author_names(authors_str)
  formatted <- vapply(authors, format_author_name, character(1L))
  n <- length(formatted)
  if (n == 0L) {
    return("Unknown")
  }
  if (n > 4L) {
    return(paste0(paste(head(formatted, 4L), collapse = ", "), ", et al."))
  }
  if (n == 1L) {
    return(formatted[[1]])
  }
  if (n == 2L) {
    return(paste(formatted, collapse = " and "))
  }
  paste0(paste(head(formatted, n - 1L), collapse = ", "), ", and ", formatted[[n]])
}

#' Convert one author token to BibTeX `Family, Given`
#' @keywords internal
author_name_to_bibtex <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (!nzchar(name)) {
    return("")
  }
  if (author_name_is_corporate(name)) {
    return(name)
  }
  formatted <- format_author_name(name)
  if (!grepl(",", formatted, fixed = TRUE) && grepl("\\s", formatted)) {
    return(paste0("{", formatted, "}"))
  }
  formatted
}

#' Normalize paper author metadata to a BibTeX author string
#'
#' Canonical stored field is `paper.author`. Legacy `paper.authors` is a
#' fallback only when `author` is missing. Display strings are derived from
#' the BibTeX value; they are not a second stored source of truth.
#' @keywords internal
paper_bibtex_author <- function(paper) {
  paper <- paper %|na|% list()
  raw <- paper$author
  if (is.null(raw) || (length(raw) == 1L && !nzchar(trimws(as.character(raw[[1]] %|na|% ""))))) {
    raw <- paper$authors %|na|% ""
  }
  authors_to_bibtex(raw)
}

#' Overlay registry-stub author names onto study metadata
#'
#' After a study is onboarded, author names come from the registry stub.
#' Local / unregistered studies keep author names from the study repo.
#' @keywords internal
overlay_registry_study_author <- function(meta, ctx = NULL) {
  if (is.null(meta)) {
    return(meta)
  }
  folder <- as.character((ctx$folder %|na|% "")[[1]] %|na|% "")
  if (!nzchar(folder) && !is.null(meta$paper)) {
    folder <- tryCatch(
      registry_folder_from_paper(meta$paper),
      error = function(e) ""
    )
  }
  if (!nzchar(folder)) {
    return(meta)
  }
  registry_root <- tryCatch(auto_detect_registry_root(), error = function(e) NULL)
  stub <- tryCatch(
    read_registry_stub_yaml(folder, registry_root = registry_root, remote = FALSE),
    error = function(e) NULL
  )
  if (is.null(stub) || is.null(stub$paper)) {
    return(meta)
  }
  bib <- paper_bibtex_author(stub$paper)
  if (!nzchar(bib)) {
    return(meta)
  }
  if (is.null(meta$paper)) {
    meta$paper <- list()
  }
  meta$paper$author <- bib
  meta$paper$authors <- NULL
  meta
}

#' Coerce author metadata to BibTeX `Family, Given and Family, Given`
#' @keywords internal
authors_to_bibtex <- function(authors) {
  if (is.null(authors) || length(authors) == 0L) {
    return("")
  }
  if (is.list(authors) && !is.null(names(authors)) &&
        all(c("family", "given") %in% names(authors))) {
    family <- trimws(as.character(authors$family[[1]] %|na|% ""))
    given <- trimws(as.character(authors$given[[1]] %|na|% ""))
    if (!nzchar(family)) {
      return("")
    }
    if (!nzchar(given)) {
      return(family)
    }
    return(paste0(family, ", ", given))
  }
  if (length(authors) > 1L && !author_string_is_bibtex(paste(authors, collapse = " "))) {
    parts <- vapply(as.character(authors), author_name_to_bibtex, character(1L))
    parts <- parts[nzchar(parts)]
    return(paste(parts, collapse = " and "))
  }
  raw <- trimws(paste(as.character(authors), collapse = " "))
  if (!nzchar(raw)) {
    return("")
  }
  if (author_name_is_corporate(raw)) {
    return(raw)
  }
  if (author_string_is_bibtex(raw)) {
    parsed <- parse_author_names(raw)
    parts <- vapply(parsed, author_name_to_bibtex, character(1L))
    if (length(parts) == 1L && !grepl(",", parts[[1]], fixed = TRUE)) {
      return(paste0("{", sub("^\\{(.*)\\}$", "\\1", parts[[1]]), "}"))
    }
    return(paste(parts[nzchar(parts)], collapse = " and "))
  }
  parsed <- parse_author_names(raw)
  if (length(parsed) == 0L) {
    return("")
  }
  parts <- vapply(parsed, author_name_to_bibtex, character(1L))
  parts <- parts[nzchar(parts)]
  if (length(parts) == 1L && !grepl(",", parts[[1]], fixed = TRUE)) {
    return(paste0("{", sub("^\\{(.*)\\}$", "\\1", parts[[1]]), "}"))
  }
  paste(parts, collapse = " and ")
}

#' First-author family name from bibliography metadata
#' @keywords internal
first_author_family <- function(authors) {
  bib <- authors_to_bibtex(authors)
  parsed <- parse_author_names(bib)
  if (length(parsed) == 0L) {
    return("")
  }
  lead <- parsed[[1]]
  if (author_name_is_corporate(lead) || !grepl(",", lead, fixed = TRUE)) {
    return(strip_corporate_author_braces(lead))
  }
  first_author_surname(lead)
}
