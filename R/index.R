#' Load the replication registry index
#'
#' Returns `index.csv` from the configured registry root or from GitHub.
#' When the index has no `handle` column, one is derived from each row's
#' `folder` field.
#'
#' @return A data frame containing replication metadata (`folder`, `doi`,
#'   `title`, `journal`, `year`, `authors`, `repo`, and `handle` when present).
#'
#' @examples
#' \dontrun{
#' head(load_index()[, c("handle", "doi", "title")])
#' }
#'
#' @export
load_index <- function() {
  local_index <- getOption("replicateEverything.index", NULL)
  if (!is.null(local_index)) {
    return(ensure_index_handles(local_index))
  }

  registry_root <- auto_detect_registry_root()
  if (!is.null(registry_root)) {
    local_csv <- file.path(registry_root, "index.csv")
    if (file.exists(local_csv)) {
      index <- ensure_index_handles(
        utils::read.csv(local_csv, stringsAsFactors = FALSE)
      )
      if (
        index_needs_stub_refresh(index) &&
          !isTRUE(getOption("replicateEverything.stub_refresh_active", FALSE))
      ) {
        options(replicateEverything.stub_refresh_active = TRUE)
        on.exit(options(replicateEverything.stub_refresh_active = FALSE), add = TRUE)
        refreshed <- compile_registry_index_from_stubs(registry_root)
        if (
          !is.null(refreshed) &&
            nrow(refreshed) > 0L &&
            any(nzchar(refreshed$collections))
        ) {
          index <- refreshed
        }
      }
      return(index)
    }
  }

  index_url <- "https://raw.githubusercontent.com/replicate-anything/registry/main/index.csv"
  txt <- safe_download_text(index_url, timeout = 20)
  if (is.null(txt) || !nzchar(txt)) {
    stop("Could not download registry index.csv from ", index_url, call. = FALSE)
  }
  ensure_index_handles(utils::read.csv(text = txt, stringsAsFactors = FALSE))
}

#' Read one field from a single-row registry index slice
#'
#' Safe for one-row \code{data.frame} and \code{tibble} subsets (always uses
#' \code{[[col]][1L]} instead of \code{$col[[1]]}).
#'
#' @param row One-row index data frame.
#' @param col Column name.
#' @param default Value when missing or blank.
#' @return Character scalar.
#' @keywords internal
index_row_field <- function(row, col, default = "") {
  if (!is.data.frame(row) || !col %in% names(row)) {
    return(default)
  }
  val <- row[[col]]
  if (is.null(val) || length(val) == 0L) {
    return(default)
  }
  out <- trimws(as.character(val[1L]))
  if (length(out) != 1L || is.na(out)) {
    return(default)
  }
  out
}

#' Ensure index rows expose a handle column
#' @keywords internal
ensure_index_handles <- function(index) {
  if (!is.data.frame(index) || nrow(index) == 0L) {
    return(index)
  }
  if (!"handle" %in% names(index)) {
    index$handle <- index$folder
  }
  index$handle <- as.character(index$handle)
  index$handle[!nzchar(index$handle)] <- index$folder[!nzchar(index$handle)]
  for (col in c(
    "collections",
    "maintainer_name",
    "maintainer_email",
    "languages",
    "related_upstream",
    "related_downstream"
  )) {
    if (!col %in% names(index)) {
      index[[col]] <- ""
    }
    index[[col]] <- as.character(index[[col]])
    index[[col]][is.na(index[[col]])] <- ""
  }
  index
}

#' Compile index rows from registry study stubs (no write)
#' @keywords internal
compile_registry_index_from_stubs <- function(registry_root) {
  studies_dir <- registry_studies_dir(registry_root)
  if (!dir.exists(studies_dir)) {
    return(NULL)
  }
  yml_files <- list.files(studies_dir, pattern = "\\.yml$", full.names = TRUE)
  if (length(yml_files) == 0L) {
    return(NULL)
  }
  metas <- lapply(yml_files, yaml::read_yaml)
  rows <- lapply(seq_along(yml_files), function(i) {
    stub_folder <- sub("\\.yml$", "", basename(yml_files[[i]]), ignore.case = TRUE)
    registry_index_row_from_meta(metas[[i]], study_root = NULL, folder = stub_folder)
  })
  index <- do.call(rbind, rows)
  index <- ensure_index_handles(index)
  annotate_index_related(index, metas = metas)
}

#' @keywords internal
index_needs_stub_refresh <- function(index) {
  if (!is.data.frame(index) || nrow(index) == 0L) {
    return(FALSE)
  }
  index <- ensure_index_handles(index)
  !any(nzchar(index$collections))
}

#' Subset registry index rows by collection tag(s)
#'
#' Registry \code{collections} are pipe-separated in \code{index.csv}
#' (e.g. \code{"World Bank|PED"}). A row is kept when any requested tag
#' appears in that row's tags.
#'
#' @param index Registry index data frame from [load_index()].
#' @param collections Character vector of collection tags (e.g. \code{"APSR"}).
#' @return Filtered index data frame.
#' @keywords internal
filter_index_by_collections <- function(index, collections) {
  if (is.null(collections) || length(collections) == 0L) {
    return(index)
  }
  want <- unique(na.omit(trimws(as.character(collections))))
  want <- want[nzchar(want)]
  if (length(want) == 0L) {
    return(index)
  }
  if (!is.data.frame(index) || nrow(index) == 0L) {
    return(index)
  }
  index <- ensure_index_handles(index)
  if (!"collections" %in% names(index)) {
    stop("Registry index has no collections column.", call. = FALSE)
  }
  row_tags <- strsplit(as.character(index$collections), "|", fixed = TRUE)
  row_tags <- lapply(row_tags, function(tags) {
    tags <- trimws(tags)
    tags[nzchar(tags)]
  })
  keep <- vapply(row_tags, function(tags) any(want %in% tags), logical(1))
  index[keep, , drop = FALSE]
}

#' Resolve a registry handle to a DOI
#' @keywords internal
resolve_registry_handle <- function(x) {
  raw <- trimws(as.character(x))
  if (!nzchar(raw) || grepl("/", raw, fixed = TRUE)) {
    return(NULL)
  }
  if (grepl("^10\\.", raw)) {
    return(NULL)
  }
  idx <- load_index()
  if (!"handle" %in% names(idx)) {
    return(NULL)
  }
  hit <- idx[tolower(idx$handle) == tolower(raw), , drop = FALSE]
  if (nrow(hit) == 0L) {
    return(NULL)
  }
  doi_val <- hit$doi[[1]]
  if (is.null(doi_val) || !nzchar(trimws(as.character(doi_val)))) {
    return(as.character(hit$handle[[1]]))
  }
  normalize_doi(doi_val)
}

#' Compile registry index.csv from study stub yaml files
#'
#' Reads every `studies/*.yml` under a registry checkout and writes
#' `index.csv` with `collections`, `maintainer_*`, `languages`, and related
#' study columns. Upstream links come from stub
#' \code{paper.related} / \code{paper.extends}; \code{related_downstream} is
#' inferred by reversing those pointers across the registry. Also writes
#' [build_shiny_studies_cache()] -> \code{shiny_studies.json} for the Shiny
#' Studies tab (no live yaml at list time).
#'
#' @param registry_root Path to the registry repository. Defaults to
#'   `getOption("replicateEverything.registry_root")` or [auto_detect_registry_root()].
#' @return Invisibly, a list with `index_path`, `index`, `n`, and
#'   `shiny_studies_path`.
#'
#' @keywords internal
build_registry_index <- function(registry_root = NULL) {
  if (is.null(registry_root) || !nzchar(registry_root)) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    registry_root <- auto_detect_registry_root()
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    stop(
      "registry_root not found. Pass the path to the registry repository or set ",
      "options(replicateEverything.registry_root = ...).",
      call. = FALSE
    )
  }

  studies_dir <- registry_studies_dir(registry_root)
  yml_files <- list.files(studies_dir, pattern = "\\.yml$", full.names = TRUE)
  if (length(yml_files) == 0L) {
    stop("No study stubs found in ", studies_dir, call. = FALSE)
  }

  metas <- lapply(yml_files, function(path) {
    tryCatch(yaml::read_yaml(path), error = function(e) NULL)
  })
  rows <- lapply(seq_along(yml_files), function(i) {
    stub_folder <- sub("\\.yml$", "", basename(yml_files[[i]]), ignore.case = TRUE)
    registry_index_row_from_meta(metas[[i]], study_root = NULL, folder = stub_folder)
  })
  index <- do.call(rbind, rows)
  index <- ensure_index_handles(index)
  index <- annotate_index_related(index, metas = metas)
  ord <- order(index$title, index$year, index$folder)
  index <- index[ord, , drop = FALSE]
  metas <- metas[ord]

  index_path <- file.path(registry_root, "index.csv")
  utils::write.csv(index, index_path, row.names = FALSE)

  shiny_out <- build_shiny_studies_cache(
    registry_root,
    index = index,
    metas = metas
  )

  invisible(list(
    index_path = index_path,
    index = index,
    n = nrow(index),
    shiny_studies_path = shiny_out$path
  ))
}
