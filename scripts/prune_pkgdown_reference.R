# Drop unpublished internal / deleted-function pages from docs/reference/.
# pkgdown documents every man/*.Rd topic; the public site should match
# NAMESPACE exports (plus the package topic and summary.replicate_study).

rd_tag_values <- function(rd, tag) {
  tags <- vapply(rd, function(x) {
    rd_tag <- attr(x, "Rd_tag")
    if (is.null(rd_tag)) "" else rd_tag
  }, character(1))
  unlist(lapply(which(tags == tag), function(i) {
    paste(unlist(rd[[i]]), collapse = "")
  }), use.names = FALSE)
}

rd_is_internal <- function(path) {
  "internal" %in% rd_tag_values(tools::parse_Rd(path), "\\keyword")
}

rd_public_stems <- function(path) {
  rd <- tools::parse_Rd(path)
  unique(c(
    rd_tag_values(rd, "\\name"),
    rd_tag_values(rd, "\\alias"),
    sub("\\.Rd$", "", basename(path))
  ))
}

public_reference_stems <- function(pkg = ".") {
  rd_files <- list.files(file.path(pkg, "man"), pattern = "\\.Rd$", full.names = TRUE)
  stems <- unlist(lapply(rd_files, function(f) {
    if (isTRUE(rd_is_internal(f))) character() else rd_public_stems(f)
  }), use.names = FALSE)
  unique(c("index", stems))
}

redirect_target_stem <- function(path) {
  lines <- readLines(path, warn = FALSE, n = 12L, encoding = "UTF-8")
  hit <- grep("http-equiv=\"refresh\"", lines, value = TRUE, ignore.case = TRUE)
  if (!length(hit)) {
    return(NA_character_)
  }
  url <- sub(".*URL=([^\"'>]+).*", "\\1", hit[[1]], ignore.case = TRUE)
  sub("\\.html$", "", basename(url))
}

reference_target_missing <- function(from_file, href, ref_dir) {
  href <- sub("#.*$", "", href)
  href <- sub("\\?.*$", "", href)
  if (!nzchar(href) || grepl("^(https?:|mailto:|javascript:)", href, ignore.case = TRUE)) {
    if (!grepl("/reference/", href, fixed = TRUE)) {
      return(FALSE)
    }
    docs_root <- dirname(ref_dir)
    rel <- sub("^.*?/reference/", "reference/", href)
    rel <- sub("[?#].*$", "", rel)
    target <- file.path(docs_root, rel)
  } else if (grepl("^/", href)) {
    return(FALSE)
  } else {
    target <- file.path(dirname(from_file), href)
  }

  target <- normalizePath(target, winslash = "/", mustWork = FALSE)
  ref_dir <- normalizePath(ref_dir, winslash = "/", mustWork = FALSE)
  if (!startsWith(tolower(target), tolower(paste0(ref_dir, "/")))) {
    html_target <- sub("\\.md$", ".html", target)
    if (!startsWith(tolower(html_target), tolower(paste0(ref_dir, "/")))) {
      return(FALSE)
    }
    target <- html_target
  }

  html_target <- sub("\\.md$", ".html", target)
  md_target <- sub("\\.html$", ".md", target)
  !file.exists(html_target) && !file.exists(md_target) && !file.exists(target)
}

replace_matches <- function(txt, pattern, replacer) {
  m <- gregexpr(pattern, txt, perl = TRUE)
  if (m[[1]][[1]] < 0) {
    return(txt)
  }
  starts <- as.integer(m[[1]])
  lens <- as.integer(attr(m[[1]], "match.length"))
  out <- txt
  for (i in rev(seq_along(starts))) {
    start <- starts[[i]]
    len <- lens[[i]]
    match <- substr(out, start, start + len - 1L)
    replacement <- replacer(match)
    out <- paste0(
      substr(out, 1L, start - 1L),
      replacement,
      substr(out, start + len, nchar(out))
    )
  }
  out
}

unlink_missing_html_anchors <- function(txt, from_file, ref_dir) {
  pattern <- "<a\\s[^>]*href=\"([^\"]+)\"[^>]*>(.*?)</a>"
  replace_matches(txt, pattern, function(match) {
    href <- sub(pattern, "\\1", match, perl = TRUE)
    inner <- sub(pattern, "\\2", match, perl = TRUE)
    if (isTRUE(reference_target_missing(from_file, href, ref_dir))) inner else match
  })
}

unlink_missing_md_links <- function(txt, from_file, ref_dir) {
  pattern <- "\\[([^\\]]+)\\]\\(([^)]+)\\)"
  replace_matches(txt, pattern, function(match) {
    label <- sub(pattern, "\\1", match, perl = TRUE)
    href <- sub(pattern, "\\2", match, perl = TRUE)
    if (isTRUE(reference_target_missing(from_file, href, ref_dir))) label else match
  })
}

unlink_missing_reference_links <- function(docs_dir) {
  docs_dir <- normalizePath(docs_dir, winslash = "/", mustWork = TRUE)
  ref_dir <- file.path(docs_dir, "reference")
  files <- list.files(
    docs_dir,
    pattern = "\\.(html|md)$",
    recursive = TRUE,
    full.names = TRUE
  )
  files <- files[!grepl("/deps/", gsub("\\\\", "/", files), fixed = TRUE)]

  for (f in files) {
    txt <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    orig <- txt
    if (grepl("\\.html$", f, ignore.case = TRUE)) {
      txt <- unlink_missing_html_anchors(txt, f, ref_dir)
    } else {
      txt <- unlink_missing_md_links(txt, f, ref_dir)
    }
    if (!identical(txt, orig)) {
      writeLines(enc2utf8(txt), f, useBytes = TRUE)
    }
  }
  invisible(NULL)
}

prune_pkgdown_reference <- function(pkg = ".") {
  ref_dir <- file.path(pkg, "docs", "reference")
  if (!dir.exists(ref_dir)) {
    stop("Missing ", ref_dir, call. = FALSE)
  }

  keep <- public_reference_stems(pkg)
  html <- list.files(ref_dir, pattern = "\\.html$", full.names = TRUE)
  md <- list.files(ref_dir, pattern = "\\.md$", full.names = TRUE)

  keep_html <- vapply(html, function(f) {
    stem <- sub("\\.html$", "", basename(f))
    if (stem %in% keep) {
      return(TRUE)
    }
    target <- redirect_target_stem(f)
    isTRUE(!is.na(target) && target %in% keep)
  }, logical(1))

  drop_html <- html[!keep_html]
  keep_stems <- unique(c(
    keep,
    sub("\\.html$", "", basename(html[keep_html]))
  ))
  drop_md <- md[!sub("\\.md$", "", basename(md)) %in% keep_stems]

  if (length(drop_html)) {
    unlink(drop_html, force = TRUE)
  }
  if (length(drop_md)) {
    unlink(drop_md, force = TRUE)
  }

  unlink_missing_reference_links(file.path(pkg, "docs"))

  if (requireNamespace("pkgdown", quietly = TRUE)) {
    ns <- asNamespace("pkgdown")
    ns$build_sitemap(pkg)
    ns$build_search(pkg)
    ns$build_llm_docs(pkg)
  }

  unlink_missing_reference_links(file.path(pkg, "docs"))

  message(
    "Pruned pkgdown reference: kept ",
    length(list.files(ref_dir, pattern = "\\.html$")),
    " HTML page(s); removed ",
    length(drop_html),
    " unpublished page(s)."
  )
  invisible(list(removed_html = drop_html, removed_md = drop_md))
}
