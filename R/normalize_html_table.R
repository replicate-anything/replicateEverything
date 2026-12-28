#' Decode HTML entities in kableExtra / modelsummary table output
#'
#' @param html Character HTML string.
#' @return Character HTML with common entities decoded for browser display.
#'
#' @examples
#' \dontrun{
#' normalize_html_table("&lt;table&gt;&amp;nbsp;data&lt;/table&gt;")
#' }
#'
#' @keywords internal
normalize_html_table <- function(html) {
  html <- as.character(html)
  if (!length(html) || !nzchar(html)) {
    return(html)
  }

  for (i in seq_len(3)) {
    prev <- html
    html <- gsub("&amp;nbsp;", " ", html, fixed = TRUE)
    html <- gsub("&nbsp;", " ", html, fixed = TRUE)
    html <- gsub("&amp;lt;", "<", html, fixed = TRUE)
    html <- gsub("&lt;", "<", html, fixed = TRUE)
    html <- gsub("&amp;gt;", ">", html, fixed = TRUE)
    html <- gsub("&gt;", ">", html, fixed = TRUE)
    html <- gsub("&amp;quot;", "\"", html, fixed = TRUE)
    html <- gsub("&quot;", "\"", html, fixed = TRUE)
    html <- gsub("&amp;", "&", html, fixed = TRUE)
    if (identical(html, prev)) {
      break
    }
  }

  if (grepl("\\\\multicolumn|\\\\cmidrule", html)) {
    html <- sanitize_esttab_html(html)
  }

  html <- gsub("\\$\\\\checkmark\\$", "\u2713", html, perl = TRUE)
  html <- gsub("\\\\checkmark", "\u2713", html, perl = TRUE)

  html
}

#' Strip active content from artifact HTML before Shiny Display
#'
#' Normalizes esttab / modelsummary tables, then walks the markup with an
#' allowlist parser. Scripts, event handlers, and javascript: URLs are
#' dropped so Display cannot inject active content into the Shiny origin.
#'
#' @param html Character HTML string.
#' @return Sanitized HTML.
#' @keywords internal
sanitize_display_html <- function(html) {
  html <- as.character(html)
  if (!length(html) || !nzchar(html[[1]])) {
    return(html)
  }
  html <- vapply(html, function(one) {
    one <- normalize_html_table(one)
    sanitize_html_allowlist(one)
  }, character(1), USE.NAMES = FALSE)
  html
}

#' @keywords internal
maybe_sanitize_esttab_html <- function(html) {
  if (grepl("\\\\multicolumn|\\\\cmidrule", html)) {
    return(sanitize_esttab_html(html))
  }
  html
}
