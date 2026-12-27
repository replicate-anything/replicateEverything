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
#' Keeps table markup used by esttab / modelsummary. Removes scripts,
#' iframes, event handlers, and javascript: URLs so Display cannot inject
#' active content into the Shiny origin.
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
    one <- gsub("(?is)<script\\b[^>]*>.*?</script>", "", one, perl = TRUE)
    one <- gsub("(?is)<iframe\\b[^>]*>.*?</iframe>", "", one, perl = TRUE)
    one <- gsub("(?is)<object\\b[^>]*>.*?</object>", "", one, perl = TRUE)
    one <- gsub("(?is)<embed\\b[^>]*/?>", "", one, perl = TRUE)
    one <- gsub("(?is)<link\\b[^>]*>", "", one, perl = TRUE)
    one <- gsub("(?is)<meta\\b[^>]*>", "", one, perl = TRUE)
    one <- gsub("(?is)<base\\b[^>]*>", "", one, perl = TRUE)
    one <- gsub("(?is)<form\\b[^>]*>.*?</form>", "", one, perl = TRUE)
    one <- gsub("(?i)\\son[a-z]+\\s*=\\s*(\"[^\"]*\"|'[^']*'|[^\\s>]+)", "", one, perl = TRUE)
    one <- gsub("(?i)javascript:", "", one, perl = TRUE)
    one <- gsub("(?i)vbscript:", "", one, perl = TRUE)
    one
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
