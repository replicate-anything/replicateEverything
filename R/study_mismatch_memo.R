#' Study memo for known and unexplained replication deviations
#'
#' A study may keep `notes/mismatches.md` with explained and unexplained
#' deviations, each split into major and minor deviations. Keep those
#' headers even when a section is empty. The memo is the explanation.
#' Truth tables stay numeric. The Shiny study header shows only a Notes
#' link to the memo. The registry audit report links to the same memo.
#'
#' @name study_mismatch_memo
#' @keywords internal
NULL

study_mismatch_memo_relpath <- function() {
  "notes/mismatches.md"
}

#' Path to a study mismatch memo when the file exists
#' @keywords internal
study_mismatch_memo_path <- function(study_root) {
  study_root <- as.character(study_root[[1]] %|na|% "")
  if (!nzchar(study_root) || !dir.exists(study_root)) {
    return("")
  }
  path <- file.path(study_root, study_mismatch_memo_relpath())
  if (file.exists(path)) {
    return(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  ""
}

#' Read a mismatch memo as text
#' @keywords internal
read_mismatch_memo_file <- function(path) {
  path <- as.character(path[[1]] %|na|% "")
  if (!nzchar(path) || !file.exists(path)) {
    return("")
  }
  paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

#' Registry copies of mismatch memos
#' @keywords internal
registry_mismatch_memo_paths <- function(folder, registry_root = NULL) {
  folder <- as.character(folder[[1]] %|na|% "")
  root <- registry_root
  if (is.null(root) || !nzchar(as.character(root[[1]] %|na|% ""))) {
    root <- getOption("replicateEverything.registry_root", "")
  }
  root <- as.character(root[[1]] %|na|% "")
  if (!nzchar(folder) || !nzchar(root)) {
    return(list(md = "", html = "", html_rel = ""))
  }
  list(
    md = file.path(root, "notes", paste0(folder, ".md")),
    html = file.path(root, "docs", "notes", paste0(folder, ".html")),
    html_rel = paste0("notes/", folder, ".html")
  )
}

#' Escape text for memo HTML
#' @keywords internal
mismatch_memo_escape <- function(x) {
  x <- as.character(x[[1]] %|na|% "")
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x
}

#' Convert a mismatch memo to a small HTML fragment
#' @keywords internal
mismatch_memo_to_html <- function(text) {
  text <- as.character(text[[1]] %|na|% "")
  if (!nzchar(trimws(text))) {
    return("")
  }
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  html <- character(0)
  in_list <- FALSE
  close_list <- function() {
    if (in_list) {
      html <<- c(html, "</ul>")
      in_list <<- FALSE
    }
  }
  for (line in lines) {
    raw <- sub("[[:space:]]+$", "", line)
    if (!nzchar(trimws(raw))) {
      close_list()
      next
    }
    if (grepl("^###[[:space:]]+", raw)) {
      close_list()
      html <- c(html, paste0("<h4>", mismatch_memo_escape(sub("^###[[:space:]]+", "", raw)), "</h4>"))
      next
    }
    if (grepl("^##[[:space:]]+", raw)) {
      close_list()
      html <- c(html, paste0("<h4>", mismatch_memo_escape(sub("^##[[:space:]]+", "", raw)), "</h4>"))
      next
    }
    if (grepl("^#[[:space:]]+", raw)) {
      close_list()
      html <- c(html, paste0("<h3>", mismatch_memo_escape(sub("^#[[:space:]]+", "", raw)), "</h3>"))
      next
    }
    if (grepl("^[-*][[:space:]]+", raw)) {
      if (!in_list) {
        html <- c(html, "<ul>")
        in_list <- TRUE
      }
      item <- mismatch_memo_escape(sub("^[-*][[:space:]]+", "", raw))
      html <- c(html, paste0("<li>", item, "</li>"))
      next
    }
    close_list()
    html <- c(html, paste0("<p>", mismatch_memo_escape(raw), "</p>"))
  }
  close_list()
  paste(html, collapse = "\n")
}

#' Write a standalone HTML page for one memo
#' @keywords internal
write_mismatch_memo_html <- function(text, dest, title = "Deviation memo") {
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  body <- mismatch_memo_to_html(text)
  page <- paste0(
    "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"/>",
    "<title>", mismatch_memo_escape(title), "</title></head><body>\n",
    body,
    "\n</body></html>\n"
  )
  writeLines(page, dest, useBytes = TRUE)
  invisible(dest)
}

#' Locate a study mismatch memo from local study, registry copy, or GitHub
#' @keywords internal
resolve_study_mismatch_memo <- function(
  doi = NULL,
  study_root = NULL,
  registry_root = NULL,
  folder = NULL,
  repo = NULL
) {
  doi <- as.character(doi[[1]] %|na|% "")
  folder <- as.character(folder[[1]] %|na|% "")
  repo <- as.character(repo[[1]] %|na|% "")
  if (!nzchar(folder) && nzchar(doi)) {
    folder <- tryCatch(doi_to_registry_folder(doi), error = function(e) "")
  }
  if ((is.null(study_root) || !nzchar(as.character(study_root[[1]] %|na|% ""))) && nzchar(doi)) {
    study_root <- tryCatch(resolve_local_study_folder(doi), error = function(e) NULL)
  }
  text <- ""
  source <- ""
  local_path <- study_mismatch_memo_path(study_root)
  if (nzchar(local_path)) {
    text <- read_mismatch_memo_file(local_path)
    source <- local_path
  }
  paths <- registry_mismatch_memo_paths(folder, registry_root)
  if (!nzchar(text) && nzchar(paths$md) && file.exists(paths$md)) {
    text <- read_mismatch_memo_file(paths$md)
    source <- paths$md
  }
  href <- ""
  if (nzchar(paths$html) && file.exists(paths$html)) {
    href <- paths$html_rel
  } else if (nzchar(repo)) {
    href <- paste0(
      "https://github.com/",
      repo,
      "/blob/main/",
      study_mismatch_memo_relpath()
    )
  }
  list(
    text = text,
    html = mismatch_memo_to_html(text),
    href = href,
    source = source,
    folder = folder,
    present = nzchar(trimws(text))
  )
}

#' Copy local study mismatch memos into the registry
#'
#' Writes `registry/notes/<folder>.md` and `registry/docs/notes/<folder>.html`
#' so the audit report and GitHub Pages can link to the memo.
#' @keywords internal
copy_registry_mismatch_memos <- function(registry_root = NULL, verbose = FALSE) {
  if (is.null(registry_root) || !nzchar(as.character(registry_root[[1]] %|na|% ""))) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    return(invisible(character(0)))
  }
  registry_root <- normalizePath(registry_root, winslash = "/", mustWork = FALSE)
  index_path <- file.path(registry_root, "index.csv")
  if (!file.exists(index_path)) {
    return(invisible(character(0)))
  }
  index <- utils::read.csv(index_path, stringsAsFactors = FALSE, check.names = FALSE)
  if (!nrow(index) || !"doi" %in% names(index)) {
    return(invisible(character(0)))
  }
  copied <- character(0)
  for (i in seq_len(nrow(index))) {
    doi <- as.character(index$doi[[i]] %|na|% "")
    folder <- if ("folder" %in% names(index)) {
      as.character(index$folder[[i]] %|na|% "")
    } else {
      ""
    }
    if (!nzchar(folder) && nzchar(doi)) {
      folder <- tryCatch(doi_to_registry_folder(doi), error = function(e) "")
    }
    if (!nzchar(doi) || !nzchar(folder)) {
      next
    }
    study_root <- tryCatch(resolve_local_study_folder(doi), error = function(e) NULL)
    memo_path <- study_mismatch_memo_path(study_root)
    if (!nzchar(memo_path)) {
      next
    }
    text <- read_mismatch_memo_file(memo_path)
    if (!nzchar(trimws(text))) {
      next
    }
    paths <- registry_mismatch_memo_paths(folder, registry_root)
    dir.create(dirname(paths$md), recursive = TRUE, showWarnings = FALSE)
    writeLines(text, paths$md, useBytes = TRUE)
    title <- if ("title" %in% names(index)) {
      as.character(index$title[[i]] %|na|% folder)
    } else {
      folder
    }
    write_mismatch_memo_html(text, paths$html, title = paste(title, "deviation memo"))
    copied <- c(copied, folder)
  }
  if (isTRUE(verbose) && length(copied)) {
    message("Copied ", length(copied), " study deviation memo(s) into the registry")
  }
  invisible(copied)
}

#' Memos currently copied into a registry
#' @keywords internal
list_registry_mismatch_memos <- function(registry_root = NULL) {
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    return(data.frame(
      folder = character(0),
      title = character(0),
      text = character(0),
      href = character(0),
      stringsAsFactors = FALSE
    ))
  }
  notes_dir <- file.path(registry_root, "notes")
  if (!dir.exists(notes_dir)) {
    return(data.frame(
      folder = character(0),
      title = character(0),
      text = character(0),
      href = character(0),
      stringsAsFactors = FALSE
    ))
  }
  files <- list.files(notes_dir, pattern = "\\.md$", full.names = TRUE)
  if (!length(files)) {
    return(data.frame(
      folder = character(0),
      title = character(0),
      text = character(0),
      href = character(0),
      stringsAsFactors = FALSE
    ))
  }
  titles <- character(0)
  index_path <- file.path(registry_root, "index.csv")
  if (file.exists(index_path)) {
    index <- utils::read.csv(index_path, stringsAsFactors = FALSE, check.names = FALSE)
    if (all(c("folder", "title") %in% names(index))) {
      titles <- stats::setNames(as.character(index$title), as.character(index$folder))
    }
  }
  rows <- lapply(files, function(path) {
    folder <- sub("\\.md$", "", basename(path))
    title <- if (folder %in% names(titles)) unname(titles[[folder]]) else folder
    if (!nzchar(title) || is.na(title)) {
      title <- folder
    }
    data.frame(
      folder = folder,
      title = title,
      text = read_mismatch_memo_file(path),
      href = paste0("notes/", folder, ".html"),
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}
