#' Build registry index row for a folder-backed study
#' @keywords internal
folder_registry_index_row <- function(meta, study_root) {
  registry_index_row_from_meta(meta, study_root = study_root)
}

#' Canonical lookup key (DOI or study handle) from paper metadata
#'
#' Used when a study has no DOI (reanalysis / extension repos) or when validating
#' registry stubs that only declare \code{study_handle}.
#'
#' @param paper \code{paper} list from replication metadata.
#' @param folder Optional registry folder name fallback.
#' @return Character lookup key.
#' @keywords internal
study_lookup_from_paper <- function(paper, folder = NULL) {
  paper <- paper %|na|% list()
  doi_val <- paper$doi %|na|% NULL
  if (!is.null(doi_val) && nzchar(trimws(as.character(doi_val[[1]] %|na|% doi_val)))) {
    return(normalize_doi(doi_val))
  }
  handle <- paper$study_handle %|na|% paper$handle %|na|% NULL
  if (!is.null(handle) && nzchar(trimws(as.character(handle[[1]] %|na|% handle)))) {
    return(as.character(handle[[1]] %|na|% handle))
  }
  folder_chr <- as.character(folder[[1]] %|na|% folder %|na|% "")
  folder_chr <- trimws(folder_chr)
  if (nzchar(folder_chr)) {
    return(folder_chr)
  }
  stop("paper needs doi or study_handle for lookup", call. = FALSE)
}

#' Registry folder / handle from paper metadata
#' @keywords internal
registry_folder_from_paper <- function(paper) {
  doi_val <- paper$doi %|na|% NULL
  if (!is.null(doi_val)) {
    doi_chr <- trimws(as.character(doi_val[[1]] %|na|% doi_val))
    if (nzchar(doi_chr)) {
      return(doi_to_registry_folder(doi_val))
    }
  }
  handle <- as.character(
    paper$study_handle %|na|% paper$study_folder %|na|% paper$handle %|na|% ""
  )
  handle <- trimws(handle[[1]] %|na|% handle)
  if (nzchar(handle)) {
    return(handle)
  }
  stop("paper needs doi or study_handle for registry index", call. = FALSE)
}

#' Normalize paper year for registry index (keeps bibliography suffixes like 2026a)
#' @keywords internal
normalize_registry_year <- function(year) {
  if (is.null(year) || length(year) < 1L) {
    return(NA_character_)
  }
  y <- year[[1]]
  if (is.null(y) || (length(y) == 1L && is.na(y))) {
    return(NA_character_)
  }
  out <- trimws(as.character(y))
  if (!nzchar(out) || identical(out, "NA")) {
    return(NA_character_)
  }
  out
}

#' Build a registry index row from study or registry stub metadata
#' @keywords internal
registry_index_row_from_meta <- function(meta, study_root = NULL, folder = NULL) {
  paper <- meta$paper
  authors <- paper_bibtex_author(paper)
  if (is.null(folder) || !nzchar(as.character(folder[[1]] %|na|% folder))) {
    folder <- registry_folder_from_paper(paper)
  } else {
    folder <- as.character(folder[[1]] %|na|% folder)
  }
  handle <- as.character(paper$handle %|na|% paper$study_handle %|na|% folder)
  handle <- trimws(handle[[1]] %|na|% handle)
  if (!nzchar(handle)) {
    handle <- folder
  }
  doi_val <- paper$doi %|na|% NULL
  doi_out <- if (!is.null(doi_val) && nzchar(trimws(as.character(doi_val[[1]] %|na|% doi_val)))) {
    normalize_doi(doi_val)
  } else {
    ""
  }
  collections <- meta$collections %|na|% paper$collections %|na|% character(0)
  collections <- unique(na.omit(as.character(unlist(collections, use.names = FALSE))))
  collections <- paste(collections[nzchar(collections)], collapse = "|")
  maintainer <- meta$maintainer %|na|% list()
  maintainer_name <- as.character(maintainer$name %|na|% maintainer$Name %|na|% "")
  maintainer_email <- as.character(maintainer$email %|na|% maintainer$Email %|na|% "")
  languages <- study_declared_languages(meta)
  languages <- paste(languages[nzchar(languages)], collapse = ";")
  # Publisher landing only -- do not fold paper.study_url (GitHub) into this
  # column; Shiny uses it for DOI/journal links and would send users to the
  # repo instead of the article.
  article_url <- as.character(
    paper$article_url %|na|% paper$landing_url %|na|% paper$publisher_url %|na|% ""
  )
  repo <- if (!is.null(study_root)) {
    infer_study_repo_slug(study_root, meta)
  } else {
    NULL
  }
  if (is.null(repo) || !nzchar(repo)) {
    repo <- as.character((
      meta$repo %|na|%
        paper$study_repo %|na|%
        paper$package_repo %|na|%
        ""
    )[[1]])
  }
  data.frame(
    folder = folder,
    handle = handle,
    doi = doi_out,
    title = as.character(paper$title[[1]]),
    journal = as.character(paper$journal %|na|% ""),
    year = normalize_registry_year(paper$year),
    authors = authors,
    repo = repo,
    collections = collections,
    maintainer_name = maintainer_name,
    maintainer_email = maintainer_email,
    languages = languages,
    article_url = article_url,
    related_upstream = "",
    related_downstream = "",
    stringsAsFactors = FALSE
  )
}

#' Package name from a local package source tree
#' @keywords internal
package_name_from_root <- function(pkg_root) {
  desc_path <- file.path(pkg_root, "DESCRIPTION")
  if (!file.exists(desc_path)) {
    stop("Missing DESCRIPTION in ", pkg_root, call. = FALSE)
  }
  desc <- read.dcf(desc_path)
  as.character(desc[1, "Package"])
}

#' Resolve a study repository root (folder-backed or package-backed)
#' @keywords internal
resolve_study_root <- function(location) {
  if (is.null(location) || length(location) != 1L || is.na(location)) {
    stop("location must be a non-empty path or GitHub address.", call. = FALSE)
  }
  loc <- resolve_local_or_here(location)
  if (!nzchar(trimws(loc))) {
    stop("location must be a non-empty path or GitHub address.", call. = FALSE)
  }
  loc <- trimws(loc)
  if (dir.exists(loc)) {
    if (
      file.exists(file.path(loc, "replication.yml")) ||
        file.exists(file.path(loc, "DESCRIPTION"))
    ) {
      return(normalizePath(loc, winslash = "/", mustWork = FALSE))
    }
  }
  alias_root <- try_resolve_study_by_common_alias(loc)
  if (!is.null(alias_root)) {
    return(alias_root)
  }
  folder_err <- NULL
  pkg_err <- NULL
  root <- tryCatch(
    resolve_study_location(loc),
    error = function(e) {
      folder_err <<- conditionMessage(e)
      NULL
    }
  )
  if (!is.null(root)) {
    return(root)
  }
  root <- tryCatch(
    resolve_package_location(loc),
    error = function(e) {
      pkg_err <<- conditionMessage(e)
      NULL
    }
  )
  if (!is.null(root)) {
    return(root)
  }
  stop(
    "Could not resolve study location: ", loc,
    ". Provide a folder with replication.yml, an R package with DESCRIPTION, ",
    "or a GitHub URL/slug (org/repo).",
    study_location_input_hints(loc),
    call. = FALSE
  )
}

#' Detect study layout from a local repository root
#' @keywords internal
detect_study_kind_from_root <- function(study_root) {
  yml <- file.path(study_root, "replication.yml")
  if (file.exists(yml)) {
    meta <- tryCatch(yaml::read_yaml(yml), error = function(e) NULL)
    if (!is.null(meta) && isTRUE(is_package_replication(meta))) {
      return("package")
    }
    return("folder")
  }
  if (file.exists(file.path(study_root, "DESCRIPTION"))) {
    return("package")
  }
  stop(
    "Not a recognized study repository: ", study_root,
    " (expected replication.yml).",
    call. = FALSE
  )
}

#' Read full replication metadata from a study repository root
#' @keywords internal
read_study_meta_from_root <- function(study_root, kind = NULL) {
  kind <- kind %|na|% detect_study_kind_from_root(study_root)
  meta <- if (identical(kind, "package")) {
    read_package_replication_yaml(study_root)
  } else {
    read_study_replication_yaml(study_root)
  }
  if (is.null(meta)) {
    stop("Missing replication.yml in ", study_root, call. = FALSE)
  }
  meta
}

#' Build registry stub list from full study metadata
#' @keywords internal
build_registry_stub_from_meta <- function(meta, study_root, kind = NULL) {
  kind <- kind %|na|% detect_study_kind_from_root(study_root)
  if (identical(kind, "package")) {
    registry_stub_from_package_meta(meta, package_folder = basename(study_root))
  } else {
    registry_stub_from_folder_meta(
      meta,
      study_folder = basename(study_root),
      study_root = study_root
    )
  }
}

#' Compare registry stub fields against full study metadata
#' @keywords internal
validate_registry_stub_consistency <- function(meta, stub, study_root, kind = NULL) {
  kind <- kind %|na|% detect_study_kind_from_root(study_root)
  expected <- build_registry_stub_from_meta(meta, study_root, kind = kind)
  issues <- character()

  norm_chr <- function(x) {
    trimws(as.character(x[[1]] %|na|% x %|na|% ""))
  }

  if (norm_chr(stub$repo) != norm_chr(expected$repo)) {
    issues <- c(
      issues,
      paste0(
        "repo mismatch: stub has '", norm_chr(stub$repo),
        "', expected '", norm_chr(expected$repo), "'"
      )
    )
  }

  stub_paper <- stub$paper %|na|% list()
  exp_paper <- expected$paper %|na|% list()
  for (field in c("doi", "title", "journal", "year")) {
    s <- norm_chr(stub_paper[[field]])
    e <- norm_chr(exp_paper[[field]])
    if (nzchar(e) && nzchar(s) && !identical(s, e)) {
      issues <- c(
        issues,
        paste0("paper.", field, " mismatch between stub and replication.yml")
      )
    }
  }

  stub_m <- stub$maintainer %|na|% list()
  exp_m <- expected$maintainer %|na|% list()
  if (norm_chr(stub_m$name) != norm_chr(exp_m$name)) {
    issues <- c(issues, "maintainer.name mismatch between stub and replication.yml")
  }
  if (norm_chr(stub_m$email) != norm_chr(exp_m$email)) {
    issues <- c(issues, "maintainer.email mismatch between stub and replication.yml")
  }

  stub_langs <- sort(unique(na.omit(as.character(unlist(stub$languages %|na|% list())))))
  exp_langs <- sort(unique(na.omit(as.character(unlist(expected$languages %|na|% list())))))
  if (length(exp_langs) > 0L && !identical(stub_langs, exp_langs)) {
    issues <- c(issues, "languages mismatch between stub and replication.yml")
  }

  index_row <- registry_index_row_from_meta(meta, study_root = study_root)
  folder <- registry_folder_from_paper(meta$paper)
  if (!identical(as.character(index_row$folder[[1]]), as.character(folder))) {
    issues <- c(
      issues,
      paste0("registry folder '", folder, "' does not match index row folder")
    )
  }

  list(ok = length(issues) == 0L, issues = issues)
}
