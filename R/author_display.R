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

#' Collapse author metadata to one BibTeX string
#' @keywords internal
author_metadata_string <- function(authors) {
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
  if (length(authors) > 1L) {
    parts <- trimws(as.character(authors))
    parts <- parts[nzchar(parts)]
    return(paste(parts, collapse = " and "))
  }
  trimws(as.character(authors[[1]] %|na|% authors %|na|% ""))
}

#' Split a BibTeX author list on ` and `
#'
#' Keeps `Family, Given`, `Given Family`, `{Corporate}`, and `others`.
#' @keywords internal
parse_author_names <- function(authors_str) {
  raw <- author_metadata_string(authors_str)
  if (!nzchar(raw)) {
    return(character(0))
  }
  if (author_name_is_corporate(raw)) {
    return(raw)
  }
  if (grepl("\\sand\\s", raw, ignore.case = TRUE)) {
    parts <- trimws(unlist(strsplit(raw, "(?i)\\s+and\\s+", perl = TRUE)))
    return(parts[nzchar(parts)])
  }
  raw
}

#' Parse one BibTeX author into family, given, and display fields
#' @keywords internal
parse_bibtex_author <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  empty <- list(
    raw = "",
    family = "",
    given = "",
    corporate = FALSE,
    display = "",
    bibtex = ""
  )
  if (!nzchar(name)) {
    return(empty)
  }
  if (author_name_is_corporate(name)) {
    literal <- strip_corporate_author_braces(name)
    return(list(
      raw = name,
      family = literal,
      given = "",
      corporate = TRUE,
      display = literal,
      bibtex = name
    ))
  }
  if (identical(tolower(name), "others")) {
    return(list(
      raw = name,
      family = "others",
      given = "",
      corporate = FALSE,
      display = "others",
      bibtex = "others"
    ))
  }
  if (grepl(",", name, fixed = TRUE)) {
    parts <- trimws(strsplit(name, ",", fixed = TRUE)[[1]])
    parts <- parts[nzchar(parts)]
    if (length(parts) >= 3L) {
      given <- parts[[length(parts)]]
      family <- paste(parts[-length(parts)], collapse = ", ")
    } else {
      family <- parts[[1]]
      given <- if (length(parts) >= 2L) paste(parts[-1], collapse = ", ") else ""
    }
  } else {
    tokens <- strsplit(name, "\\s+")[[1]]
    tokens <- tokens[nzchar(tokens)]
    if (length(tokens) <= 1L) {
      family <- if (length(tokens) == 1L) tokens[[1]] else name
      given <- ""
    } else {
      von_at <- which(grepl("^[[:lower:]]", tokens))
      if (length(von_at) > 0L && von_at[[1]] > 1L) {
        family <- paste(tokens[von_at[[1]]:length(tokens)], collapse = " ")
        given <- paste(tokens[seq_len(von_at[[1]] - 1L)], collapse = " ")
      } else {
        family <- tokens[[length(tokens)]]
        given <- paste(tokens[-length(tokens)], collapse = " ")
      }
    }
  }
  display <- if (nzchar(given)) paste(given, family) else family
  bibtex <- if (nzchar(given)) paste0(family, ", ", given) else family
  list(
    raw = name,
    family = family,
    given = given,
    corporate = FALSE,
    display = display,
    bibtex = bibtex
  )
}

#' Parse a BibTeX author string into name records
#' @keywords internal
parse_bibtex_authors <- function(authors) {
  parts <- parse_author_names(authors)
  lapply(parts, parse_bibtex_author)
}

#' Count commas in one author token
#' @keywords internal
author_comma_count <- function(name) {
  name <- as.character(name %|na|% "")
  if (!nzchar(name)) {
    return(0L)
  }
  lengths(regmatches(name, gregexpr(",", name, fixed = TRUE)))
}

#' Whether one author token is valid BibTeX
#' @keywords internal
bibtex_author_token_ok <- function(name) {
  name <- trimws(as.character(name %|na|% ""))
  if (!nzchar(name)) {
    return(FALSE)
  }
  if (author_name_is_corporate(name) || identical(tolower(name), "others")) {
    return(TRUE)
  }
  author_comma_count(name) <= 2L
}

#' Whether an author string is valid BibTeX
#'
#' Accepts `Family, Given`, `Given Family`, `{Corporate}`, and `and others`.
#' Rejects legacy comma lists that omit ` and `.
#' @keywords internal
author_string_is_bibtex <- function(authors_str) {
  raw <- author_metadata_string(authors_str)
  if (!nzchar(raw)) {
    return(FALSE)
  }
  parts <- parse_author_names(raw)
  if (length(parts) == 0L) {
    return(FALSE)
  }
  all(vapply(parts, bibtex_author_token_ok, logical(1L)))
}

#' Format one author as `Given Family`
#' @keywords internal
format_author_name <- function(name) {
  parsed <- parse_bibtex_author(name)
  if (!nzchar(parsed$display)) {
    return("Unknown")
  }
  parsed$display
}

#' Short author label for dropdowns (e.g. Velez et al.)
#' @keywords internal
format_author_label <- function(authors_str) {
  people <- parse_bibtex_authors(authors_str)
  if (length(people) == 0L) {
    return("Unknown")
  }
  if (length(people) == 1L) {
    if (isTRUE(people[[1]]$corporate) || !nzchar(people[[1]]$given)) {
      return(people[[1]]$display)
    }
    return(people[[1]]$family)
  }
  families <- vapply(people, function(person) person$family, character(1L))
  families <- families[nzchar(families)]
  if (length(families) == 0L) {
    return("Unknown")
  }
  if (length(families) == 2L && !identical(families[[2]], "others")) {
    return(paste(families, collapse = " and "))
  }
  paste0(families[[1]], " et al.")
}

#' Full author list for study details and registry display
#' @param authors_str BibTeX author string.
#' @param max_authors Maximum names before `et al.`. Use `Inf` for the full list.
#' @keywords internal
format_authors_summary <- function(authors_str, max_authors = 4L) {
  people <- parse_bibtex_authors(authors_str)
  formatted <- vapply(people, function(person) person$display, character(1L))
  formatted <- formatted[nzchar(formatted)]
  n <- length(formatted)
  if (n == 0L) {
    return("Unknown")
  }
  max_authors <- suppressWarnings(as.numeric(max_authors[[1]] %|na|% 4))
  if (is.finite(max_authors) && n > max_authors) {
    formatted <- formatted[seq_len(as.integer(max_authors))]
    return(paste0(paste(formatted, collapse = ", "), ", et al."))
  }
  if (n == 1L) {
    return(formatted[[1]])
  }
  if (n == 2L) {
    return(paste(formatted, collapse = " and "))
  }
  paste0(paste(head(formatted, n - 1L), collapse = ", "), ", and ", formatted[[n]])
}

#' Normalize paper author metadata to a BibTeX author string
#'
#' Canonical stored field is `paper.author`. Display strings are derived from
#' the BibTeX value; they are not a second stored source of truth.
#' @keywords internal
paper_bibtex_author <- function(paper) {
  paper <- paper %|na|% list()
  authors_to_bibtex(paper[["author"]] %|na|% "")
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
  raw <- author_metadata_string(authors)
  if (!nzchar(raw)) {
    return("")
  }
  if (!author_string_is_bibtex(raw)) {
    return(raw)
  }
  people <- parse_bibtex_authors(raw)
  parts <- vapply(people, function(person) person$bibtex, character(1L))
  parts <- parts[nzchar(parts)]
  paste(parts, collapse = " and ")
}

#' First-author family name from bibliography metadata
#' @keywords internal
first_author_family <- function(authors) {
  people <- parse_bibtex_authors(authors)
  if (length(people) == 0L) {
    return("")
  }
  people[[1]]$family
}

#' Checklist result for `paper.author`
#' @keywords internal
check_paper_author <- function(paper) {
  paper <- paper %|na|% list()
  raw <- author_metadata_string(paper[["author"]] %|na|% "")
  if (!nzchar(raw)) {
    return(check_result(
      "paper_author",
      FALSE,
      "paper.author is required in BibTeX form, e.g. Family, Given and Family, Given"
    ))
  }
  if (!author_string_is_bibtex(raw)) {
    return(check_result(
      "paper_author",
      FALSE,
      "paper.author must be BibTeX, e.g. Family, Given and Family, Given"
    ))
  }
  check_result("paper_author", TRUE, authors_to_bibtex(raw))
}
