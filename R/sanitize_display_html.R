#' Tags kept when sanitizing Display HTML
#' @keywords internal
display_html_allowed_tags <- function() {
  c(
    "table", "thead", "tbody", "tfoot", "tr", "th", "td", "caption",
    "colgroup", "col", "span", "div", "p", "br", "hr", "strong", "em",
    "b", "i", "u", "sub", "sup", "small", "code", "pre", "a", "ul", "ol",
    "li", "h1", "h2", "h3", "h4", "h5", "h6", "blockquote"
  )
}

#' Tags dropped together with their contents
#' @keywords internal
display_html_drop_tags <- function() {
  c(
    "script", "style", "iframe", "object", "embed", "noscript", "template",
    "svg", "math", "form", "textarea", "select", "option", "button",
    "link", "meta", "base", "frame", "frameset", "applet"
  )
}

#' Attributes kept on allowed Display tags
#' @keywords internal
display_html_allowed_attrs <- function() {
  c(
    "class", "id", "style", "title", "align", "valign", "width", "height",
    "colspan", "rowspan", "span", "scope", "headers", "abbr", "axis",
    "border", "cellpadding", "cellspacing", "summary", "href", "name",
    "role"
  )
}

#' Void elements that do not have a closing tag
#' @keywords internal
display_html_void_tags <- function() {
  # HTML void elements. Tinytable / kableExtra pages emit <meta> and <link>
  # without a slash; treating them as containers swallows the rest of the page.
  c(
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link",
    "meta", "param", "source", "track", "wbr"
  )
}

#' Decode a few entities used in URL smuggling checks
#' @keywords internal
decode_html_url_fragment <- function(x) {
  x <- as.character(x[[1]] %|na|% "")
  x <- gsub("\\s+", "", x, perl = TRUE)
  for (i in seq_len(3)) {
    prev <- x
    x <- gsub("&colon;", ":", x, ignore.case = TRUE)
    x <- gsub("&#0*58;?", ":", x, ignore.case = TRUE)
    x <- gsub("&#x0*3a;?", ":", x, ignore.case = TRUE)
    x <- gsub("&tab;", "", x, ignore.case = TRUE)
    x <- gsub("&newline;", "", x, ignore.case = TRUE)
    x <- gsub("&#0*9;?", "", x)
    x <- gsub("&#0*10;?", "", x)
    x <- gsub("&#0*13;?", "", x)
    if (identical(x, prev)) {
      break
    }
  }
  tolower(x)
}

#' Whether a URL attribute is safe for Display
#' @keywords internal
display_html_url_allowed <- function(url) {
  decoded <- decode_html_url_fragment(url)
  if (!nzchar(decoded)) {
    return(TRUE)
  }
  if (grepl("^(javascript|vbscript|data):", decoded)) {
    return(FALSE)
  }
  TRUE
}

#' Whether a style attribute is free of script URLs
#' @keywords internal
display_html_style_allowed <- function(style) {
  decoded <- decode_html_url_fragment(style)
  !grepl("expression\\(|javascript:|vbscript:|behavior:|-moz-binding", decoded)
}

#' Parse HTML attributes from a raw tag body
#' @keywords internal
parse_html_attrs <- function(attr_text) {
  attr_text <- as.character(attr_text[[1]] %|na|% "")
  if (!nzchar(trimws(attr_text))) {
    return(character(0))
  }
  chars <- strsplit(attr_text, "", fixed = TRUE)[[1]]
  n <- length(chars)
  i <- 1L
  out <- list()
  while (i <= n) {
    while (i <= n && grepl("[[:space:]/]", chars[[i]])) {
      i <- i + 1L
    }
    if (i > n) {
      break
    }
    name_start <- i
    while (i <= n && grepl("[^[:space:]=/]", chars[[i]])) {
      i <- i + 1L
    }
    name <- tolower(paste(chars[name_start:(i - 1L)], collapse = ""))
    while (i <= n && grepl("[[:space:]]", chars[[i]])) {
      i <- i + 1L
    }
    value <- ""
    if (i <= n && identical(chars[[i]], "=")) {
      i <- i + 1L
      while (i <= n && grepl("[[:space:]]", chars[[i]])) {
        i <- i + 1L
      }
      if (i <= n && chars[[i]] %in% c("\"", "'")) {
        quote <- chars[[i]]
        i <- i + 1L
        val_start <- i
        while (i <= n && !identical(chars[[i]], quote)) {
          i <- i + 1L
        }
        value <- paste(chars[val_start:(i - 1L)], collapse = "")
        if (i <= n) {
          i <- i + 1L
        }
      } else {
        val_start <- i
        while (i <= n && !grepl("[[:space:]]", chars[[i]])) {
          i <- i + 1L
        }
        value <- paste(chars[val_start:(i - 1L)], collapse = "")
      }
    }
    if (nzchar(name)) {
      out[[name]] <- value
    }
  }
  unlist(out, use.names = TRUE)
}

#' Rebuild a start tag from allowlisted attributes
#' @keywords internal
format_allowed_html_tag <- function(tag, attrs, closing = FALSE) {
  if (isTRUE(closing)) {
    return(paste0("</", tag, ">"))
  }
  allowed <- display_html_allowed_attrs()
  keep <- intersect(names(attrs), allowed)
  keep <- keep[!grepl("^on", keep)]
  parts <- character(0)
  for (nm in keep) {
    val <- attrs[[nm]]
    if (nm %in% c("href", "src") && !display_html_url_allowed(val)) {
      next
    }
    if (identical(nm, "style") && !display_html_style_allowed(val)) {
      next
    }
    val <- gsub("\"", "&quot;", as.character(val), fixed = TRUE)
    parts <- c(parts, paste0(nm, "=\"", val, "\""))
  }
  if (length(parts)) {
    paste0("<", tag, " ", paste(parts, collapse = " "), ">")
  } else {
    paste0("<", tag, ">")
  }
}

#' Allowlist-sanitize HTML with a tag parser
#'
#' Walks markup rather than stripping a few regexes. Disallowed container
#' tags are removed with their contents. Other unknown tags are dropped
#' while keeping text children.
#'
#' @param html Character HTML.
#' @return Sanitized HTML.
#' @keywords internal
sanitize_html_allowlist <- function(html) {
  html <- as.character(html[[1]] %|na|% "")
  if (!nzchar(html)) {
    return(html)
  }
  html <- gsub("<!--.*?-->", "", html, perl = TRUE)
  allowed <- display_html_allowed_tags()
  drop <- display_html_drop_tags()
  void <- display_html_void_tags()
  chars <- strsplit(html, "", fixed = TRUE)[[1]]
  n <- length(chars)
  i <- 1L
  out <- character(0)
  skip_until <- NULL
  skip_depth <- 0L

  read_tag <- function(start) {
    j <- start + 1L
    closing <- FALSE
    if (j <= n && identical(chars[[j]], "/")) {
      closing <- TRUE
      j <- j + 1L
    }
    name_start <- j
    while (j <= n && grepl("[A-Za-z0-9:-]", chars[[j]])) {
      j <- j + 1L
    }
    tag <- tolower(paste(chars[name_start:(j - 1L)], collapse = ""))
    attr_start <- j
    quote <- NULL
    while (j <= n) {
      ch <- chars[[j]]
      if (!is.null(quote)) {
        if (identical(ch, quote)) {
          quote <- NULL
        }
      } else if (ch %in% c("\"", "'")) {
        quote <- ch
      } else if (identical(ch, ">")) {
        break
      }
      j <- j + 1L
    }
    attr_text <- if (j > attr_start) {
      paste(chars[attr_start:(j - 1L)], collapse = "")
    } else {
      ""
    }
    list(
      tag = tag,
      closing = closing,
      attrs = attr_text,
      end = min(j, n),
      complete = j <= n && identical(chars[[j]], ">")
    )
  }

  while (i <= n) {
    if (!identical(chars[[i]], "<")) {
      if (is.null(skip_until)) {
        text_start <- i
        while (i <= n && !identical(chars[[i]], "<")) {
          i <- i + 1L
        }
        out <- c(out, paste(chars[text_start:(i - 1L)], collapse = ""))
      } else {
        i <- i + 1L
      }
      next
    }
    parsed <- read_tag(i)
    if (!nzchar(parsed$tag) || !isTRUE(parsed$complete)) {
      if (is.null(skip_until)) {
        out <- c(out, "&lt;")
      }
      i <- i + 1L
      next
    }
    tag <- parsed$tag
    if (!is.null(skip_until)) {
      if (identical(tag, skip_until)) {
        if (isTRUE(parsed$closing)) {
          skip_depth <- skip_depth - 1L
          if (skip_depth <= 0L) {
            skip_until <- NULL
            skip_depth <- 0L
          }
        } else if (!grepl("/\\s*$", parsed$attrs) && !(tag %in% void)) {
          skip_depth <- skip_depth + 1L
        }
      }
      i <- parsed$end + 1L
      next
    }
    if (tag %in% drop) {
      self_closing <- isTRUE(parsed$closing) ||
        tag %in% void ||
        grepl("/\\s*$", parsed$attrs)
      if (!self_closing) {
        skip_until <- tag
        skip_depth <- 1L
      }
      i <- parsed$end + 1L
      next
    }
    if (!(tag %in% allowed)) {
      i <- parsed$end + 1L
      next
    }
    if (isTRUE(parsed$closing)) {
      if (!(tag %in% void)) {
        out <- c(out, format_allowed_html_tag(tag, character(0), closing = TRUE))
      }
    } else {
      attrs <- parse_html_attrs(parsed$attrs)
      out <- c(out, format_allowed_html_tag(tag, attrs, closing = FALSE))
    }
    i <- parsed$end + 1L
  }
  paste(out, collapse = "")
}
