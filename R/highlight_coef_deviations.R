#' Highlight audited numbers on baked display HTML
#'
#' Applies to any audited displayed number: coefficients, z/t, SE, p, N, R2,
#' and summary statistics. Unaudited numbers stay black. Audited matches are
#' green; audited failures are red; audited matches to a correction (not the
#' original) are orange. Hover text shows the published number.
#'
#' @name highlight_coef_deviations
#' @keywords internal
NULL

#' Normalize a table header or row label for matching
#' @keywords internal
normalize_html_label <- function(x) {
  x <- as.character(x[[1]] %|na|% "")
  x <- gsub("<[^>]+>", " ", x)
  x <- gsub("&nbsp;", " ", x, fixed = TRUE)
  x <- gsub("\u00a0", " ", x, fixed = TRUE)
  x <- gsub("\u202f", " ", x, fixed = TRUE)
  x <- gsub("\\s+", " ", x)
  tolower(trimws(x))
}

#' Parse a numeric token from display text
#' @keywords internal
parse_display_number <- function(x) {
  x <- as.character(x[[1]] %|na|% "")
  x <- gsub(",", "", x, fixed = TRUE)
  x <- gsub("\u2212", "-", x, fixed = TRUE)
  x <- gsub("&minus;", "-", x, fixed = TRUE)
  m <- regexpr("[-+]?[0-9]{1,3}(?:,[0-9]{3})+(?:\\.[0-9]+)?|[-+]?[0-9]*\\.?[0-9]+", x, perl = TRUE)
  if (is.na(m) || m[[1]] < 1L) {
    return(NA_real_)
  }
  suppressWarnings(as.numeric(regmatches(x, m)))
}

#' Compact a label for loose matching
#' @keywords internal
compact_html_label <- function(x) {
  vapply(as.character(x), function(z) {
    gsub("[^a-z0-9]", "", normalize_html_label(z))
  }, character(1), USE.NAMES = FALSE)
}

#' Extract HTML tables from a display fragment
#' @keywords internal
extract_html_tables <- function(html) {
  html <- as.character(html[[1]] %|na|% "")
  if (!nzchar(html) || !grepl("<table", html, ignore.case = TRUE)) {
    return(character(0))
  }
  hits <- gregexpr("<table[\\s\\S]*?</table>", html, perl = TRUE, ignore.case = TRUE)
  tables <- regmatches(html, hits)[[1]]
  tables[nzchar(tables)]
}

#' Split a kable-style HTML table into labeled cells
#' @keywords internal
parse_html_table_cells <- function(html) {
  html <- as.character(html[[1]] %|na|% "")
  empty <- list(headers = character(0), rows = list())
  if (!nzchar(html) || !grepl("<table", html, ignore.case = TRUE)) {
    return(empty)
  }
  header_block <- regmatches(
    html,
    regexpr("<thead[\\s\\S]*?</thead>", html, perl = TRUE, ignore.case = TRUE)
  )
  headers <- character(0)
  if (length(header_block) && nzchar(header_block[[1]])) {
    header_rows <- gregexpr("<tr[\\s\\S]*?</tr>", header_block[[1]], perl = TRUE, ignore.case = TRUE)
    header_tr <- regmatches(header_block[[1]], header_rows)[[1]]
    header_src <- if (length(header_tr)) header_tr[[length(header_tr)]] else header_block[[1]]
    ths <- gregexpr("<th[^>]*>[\\s\\S]*?</th>", header_src, perl = TRUE, ignore.case = TRUE)
    headers <- regmatches(header_src, ths)[[1]]
    headers <- vapply(headers, normalize_html_label, character(1))
  }
  body <- regmatches(
    html,
    regexpr("<tbody[\\s\\S]*?</tbody>", html, perl = TRUE, ignore.case = TRUE)
  )
  src <- if (length(body) && nzchar(body[[1]])) body[[1]] else html
  trs <- gregexpr("<tr[\\s\\S]*?</tr>", src, perl = TRUE, ignore.case = TRUE)
  row_html <- regmatches(src, trs)[[1]]
  rows <- lapply(row_html, function(tr) {
    tds <- gregexpr("<t[dh][^>]*>[\\s\\S]*?</t[dh]>", tr, perl = TRUE, ignore.case = TRUE)
    cells <- regmatches(tr, tds)[[1]]
    inner <- vapply(cells, function(td) {
      sub("^<t[dh][^>]*>", "", sub("</t[dh]>$", "", td, ignore.case = TRUE), ignore.case = TRUE)
    }, character(1))
    labels <- vapply(inner, normalize_html_label, character(1))
    list(
      label = if (length(labels)) labels[[1]] else "",
      labels = labels,
      cells = inner
    )
  })
  list(headers = headers, rows = rows)
}

#' Read one claim field as character
#' @keywords internal
claim_chr_field <- function(claim, name, default = "") {
  if (is.null(claim) || !name %in% names(claim)) {
    return(default)
  }
  val <- claim[[name]][[1]]
  if (is.null(val) || (length(val) == 1L && is.na(val))) {
    return(default)
  }
  as.character(val)
}

#' Whether a parsed row contains every requested key
#' @keywords internal
html_row_has_keys <- function(row, keys) {
  keys <- compact_html_label(keys)
  keys <- keys[nzchar(keys)]
  if (!length(keys)) {
    return(FALSE)
  }
  labels <- compact_html_label(row$labels)
  all(keys %in% labels)
}

#' Find the unique parsed row for a claim
#' @keywords internal
find_parsed_row_index <- function(parsed, claim) {
  if (is.null(parsed) || !length(parsed$rows)) {
    return(NA_integer_)
  }
  stat <- tolower(claim_chr_field(claim, "statistic", claim_chr_field(claim, "html_part", "")))
  html_row <- claim_chr_field(claim, "html_row", "")
  html_outcome <- claim_chr_field(claim, "html_outcome", "")
  html_method <- claim_chr_field(claim, "html_method", "")
  # Multi-key tables (treatment / outcome / method) repeat the same html_row.
  if (any(nzchar(c(html_outcome, html_method)))) {
    row_keys <- c(html_row, html_outcome, html_method)
    row_keys <- row_keys[nzchar(row_keys)]
    if (length(row_keys) >= 2L) {
      hits <- which(vapply(parsed$rows, function(rw) html_row_has_keys(rw, row_keys), logical(1)))
      if (length(hits) == 1L) {
        return(hits)
      }
    }
  }
  if (nzchar(html_row)) {
    row_key <- normalize_html_label(html_row)
    hits <- which(vapply(parsed$rows, function(rw) identical(rw$label, row_key), logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  if (stat %in% c("nobs", "n", "obs", "observations")) {
    hits <- which(vapply(parsed$rows, function(rw) {
      compact_html_label(rw$label) %in% c(
        "observations", "n", "obs", "nobs", "numobs", "nobs."
      ) || rw$label %in% c("observations", "n", "obs", "nobs", "num.obs.", "num.obs")
    }, logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  model <- claim_chr_field(claim, "model", "")
  term <- claim_chr_field(claim, "term", "")
  unit <- claim_chr_field(claim, "unit", "")
  variable <- claim_chr_field(claim, "variable", "")
  sample <- claim_chr_field(claim, "sample", "")
  treat <- claim_chr_field(claim, "treat", "")
  outcome <- claim_chr_field(claim, "outcome", "")
  method <- claim_chr_field(claim, "method", "")
  row_name <- claim_chr_field(claim, "row", "")
  if (nzchar(model) && nzchar(term)) {
    hits <- which(vapply(parsed$rows, function(rw) html_row_has_keys(rw, c(model, term)), logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  if (nzchar(unit) && nzchar(variable)) {
    hits <- which(vapply(parsed$rows, function(rw) html_row_has_keys(rw, c(unit, variable)), logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  if (nzchar(sample) && nzchar(variable)) {
    hits <- which(vapply(parsed$rows, function(rw) html_row_has_keys(rw, c(sample, variable)), logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  row_keys <- if (any(nzchar(c(html_outcome, html_method)))) {
    c(html_row, html_outcome, html_method)
  } else {
    c(html_row, treat, outcome, method)
  }
  row_keys <- row_keys[nzchar(row_keys)]
  if (length(row_keys) >= 2L) {
    hits <- which(vapply(parsed$rows, function(rw) html_row_has_keys(rw, row_keys), logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  keys <- unique(c(html_row, term, variable, row_name, model, unit, sample, treat, html_outcome))
  keys <- keys[nzchar(keys)]
  for (key in keys) {
    compact <- compact_html_label(key)
    hits <- which(vapply(parsed$rows, function(rw) {
      compact %in% compact_html_label(rw$labels) || identical(rw$label, normalize_html_label(key))
    }, logical(1)))
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  NA_integer_
}

#' Header aliases for a truth statistic
#' @keywords internal
statistic_header_aliases <- function(stat) {
  stat <- tolower(as.character(stat[[1]] %|na|% ""))
  switch(
    stat,
    coef = c("coefficient", "coef", "estimate"),
    me = c("coefficient", "coef", "me"),
    t = c("t", "tstat"),
    tstat = c("t", "tstat"),
    z = c("z", "zval"),
    se = c("se", "std.error", "stderr"),
    n = c("n", "observations", "obs"),
    nobs = c("n", "observations", "obs"),
    r2 = c("r2", "r.squared"),
    mean = c("mean"),
    sd = c("sd"),
    min = c("min"),
    max = c("max"),
    mean_cdf = c("mean | cdf"),
    mean_ruf = c("mean | ruf"),
    diff = c("difference", "diff"),
    corr = character(0),
    att = c("att"),
    character(0)
  )
}

#' Find the parsed column index for a claim
#' @keywords internal
find_parsed_col_index <- function(parsed, claim) {
  if (is.null(parsed) || !length(parsed$headers)) {
    return(NA_integer_)
  }
  html_col <- claim_chr_field(claim, "html_col", "")
  if (nzchar(html_col)) {
    idx <- match(normalize_html_label(html_col), parsed$headers)
    if (!is.na(idx)) {
      return(idx)
    }
  }
  col_chr <- claim_chr_field(claim, "column", claim_chr_field(claim, "col", ""))
  col_num <- suppressWarnings(as.integer(col_chr))
  if (is.finite(col_num) && col_num >= 1L) {
    idx <- col_num + 1L
    if (idx <= length(parsed$headers)) {
      return(idx)
    }
  }
  if (nzchar(col_chr)) {
    idx <- match(normalize_html_label(col_chr), parsed$headers)
    if (!is.na(idx)) {
      return(idx)
    }
    compact <- compact_html_label(col_chr)
    hits <- which(compact_html_label(parsed$headers) == compact)
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  aliases <- statistic_header_aliases(claim_chr_field(claim, "statistic", claim_chr_field(claim, "html_part", "")))
  if (length(aliases)) {
    hits <- which(parsed$headers %in% aliases)
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  model <- claim_chr_field(claim, "model", "")
  if (nzchar(model)) {
    idx <- match(normalize_html_label(model), parsed$headers)
    if (!is.na(idx)) {
      return(idx)
    }
    compact <- compact_html_label(model)
    hits <- which(compact_html_label(parsed$headers) == compact)
    if (length(hits) == 1L) {
      return(hits)
    }
  }
  NA_integer_
}

#' Locate one claim in a parsed table
#' @keywords internal
locate_parsed_claim <- function(parsed, claim) {
  row_i <- find_parsed_row_index(parsed, claim)
  col_i <- find_parsed_col_index(parsed, claim)
  if (is.na(row_i) || is.na(col_i)) {
    return(NULL)
  }
  html_part <- claim_chr_field(claim, "html_part", claim_chr_field(claim, "statistic", "coef"))
  if (identical(html_part, "se") && row_i < length(parsed$rows)) {
    cell <- parsed$rows[[row_i]]$cells[[col_i]]
    next_label <- parsed$rows[[row_i + 1L]]$label
    this_label <- parsed$rows[[row_i]]$label
    if (!grepl("[\\(\\[]", cell, perl = TRUE) &&
        (!nzchar(next_label) || identical(next_label, this_label))) {
      row_i <- row_i + 1L
    }
  }
  list(row = row_i, col = col_i)
}

#' Look up a displayed number from a parsed table
#' @keywords internal
lookup_html_cell_number <- function(parsed, html_row, html_col, html_part = "coef") {
  if (is.null(parsed) || !length(parsed$rows) || !nzchar(html_row) || !nzchar(html_col)) {
    return(NA_real_)
  }
  row_key <- normalize_html_label(html_row)
  col_key <- normalize_html_label(html_col)
  hit <- NULL
  for (rw in parsed$rows) {
    if (identical(rw$label, row_key)) {
      hit <- rw
      break
    }
  }
  if (is.null(hit)) {
    return(NA_real_)
  }
  col_idx <- match(col_key, parsed$headers)
  if (is.na(col_idx) || col_idx > length(hit$cells)) {
    return(NA_real_)
  }
  cell <- hit$cells[[col_idx]]
  extract_html_part_number(cell, html_part)
}

#' Read the audited number from one HTML cell
#' @keywords internal
extract_html_part_number <- function(cell, html_part = "coef") {
  part <- tolower(as.character(html_part[[1]] %|na|% "coef"))
  if (html_part_in_parens(part) ||
      (identical(part, "t") && grepl("[\\(\\[][^\\)\\]]+[\\)\\]]", cell, perl = TRUE))) {
    inside <- html_cell_bracket_text(cell)
    if (!is.na(inside) && nzchar(inside)) {
      return(parse_display_number(inside))
    }
    if (html_part_in_parens(part)) {
      return(NA_real_)
    }
  }
  token <- html_cell_error_token(cell)
  if (!is.na(token)) {
    if (identical(toupper(token), "NA")) {
      return(NA_real_)
    }
    if (identical(token, "Inf")) {
      return(Inf)
    }
    if (identical(token, "-Inf")) {
      return(-Inf)
    }
  }
  parse_display_number(cell)
}

#' Text inside the first () or [] group
#' @keywords internal
html_cell_bracket_text <- function(cell) {
  m <- regexpr("\\(([^)]*)\\)|\\[([^]]*)\\]", cell, perl = TRUE)
  if (is.na(m) || m[[1]] < 1L) {
    return(NA_character_)
  }
  gsub("^\\(|\\)$|^\\[|\\]$", "", regmatches(cell, m), perl = TRUE)
}

#' Non-numeric audited tokens such as NA or Inf
#' @keywords internal
html_cell_error_token <- function(cell) {
  txt <- normalize_html_label(cell)
  if (grepl("^(na|inf|-inf|\\.)$", txt)) {
    if (identical(txt, "na")) {
      return("NA")
    }
    if (identical(txt, "inf")) {
      return("Inf")
    }
    if (identical(txt, "-inf")) {
      return("-Inf")
    }
    return(".")
  }
  NA_character_
}

#' HTML parts whose audited number sits in parentheses or brackets
#' @keywords internal
html_part_in_parens <- function(html_part) {
  tolower(as.character(html_part[[1]] %|na|% "coef")) %in% c("z", "se")
}

#' Escape text for an HTML attribute
#' @keywords internal
html_attr_escape <- function(x) {
  x <- as.character(x[[1]] %|na|% "")
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("\"", "&quot;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x
}

#' Wrap the first matching displayed number in a highlight span
#' @keywords internal
highlight_html_cell_number <- function(cell, html_part, color, title) {
  part <- tolower(as.character(html_part[[1]] %|na|% "coef"))
  if (html_part_in_parens(part) || identical(part, "t")) {
    if (grepl("[\\(\\[][^\\)\\]]*re-coef-dev", cell, perl = TRUE)) {
      return(cell)
    }
  } else if (grepl("^\\s*<span class=\"re-coef-dev\"", cell, perl = TRUE)) {
    return(cell)
  }
  span_open <- sprintf(
    "<span class=\"re-coef-dev\" style=\"color:%s\" title=\"%s\">",
    color,
    html_attr_escape(title)
  )
  num <- "[-+]?[0-9]{1,3}(?:,[0-9]{3})+(?:\\.[0-9]+)?|[-+]?[0-9]*\\.?[0-9]+|\\.|NA|-?Inf"
  use_brackets <- html_part_in_parens(part) ||
    (identical(part, "t") && grepl("[\\(\\[]", cell, perl = TRUE))
  if (use_brackets && grepl("\\([^)]*\\)", cell, perl = TRUE)) {
    return(sub(
      paste0("\\((", num, ")\\)"),
      paste0("(", span_open, "\\1</span>)"),
      cell,
      perl = TRUE
    ))
  }
  if (use_brackets && grepl("\\[[^]]*\\]", cell, perl = TRUE)) {
    return(sub(
      paste0("\\[(", num, ")\\]"),
      paste0("[", span_open, "\\1</span>]"),
      cell,
      perl = TRUE
    ))
  }
  sub(
    paste0("(", num, ")"),
    paste0(span_open, "\\1</span>"),
    cell,
    perl = TRUE
  )
}

#' Color for an audit status; unaudited stays black/unmarked
#' @keywords internal
audit_status_color <- function(status) {
  status <- as.character(status[[1]] %|na|% "")
  if (identical(status, "match")) {
    return("#1b7f3a")
  }
  if (identical(status, "known")) {
    return("#e67e22")
  }
  if (identical(status, "fail")) {
    return("red")
  }
  NA_character_
}

#' Hover title for an audited number
#' @keywords internal
audit_status_title <- function(claim) {
  published <- claim$published[[1]]
  title <- paste0("Published: ", format(published, scientific = FALSE, trim = TRUE))
  status <- as.character(claim$status[[1]] %|na|% "")
  note <- as.character(claim$note[[1]] %|na|% "")
  if (identical(status, "known")) {
    corrected <- if ("corrected" %in% names(claim)) claim$corrected[[1]] else NA
    if (is.finite(suppressWarnings(as.numeric(corrected)))) {
      title <- paste0(
        title,
        "; correction: ",
        format(as.numeric(corrected), scientific = FALSE, trim = TRUE)
      )
    }
    title <- paste0(title, if (nzchar(note)) paste0(". Known deviation: ", note) else ". Known deviation")
  }
  title
}

#' Highlight one parsed HTML table
#' @keywords internal
highlight_one_html_table <- function(html, claims) {
  parsed <- parse_html_table_cells(html)
  if (!length(parsed$headers) || !length(parsed$rows)) {
    return(html)
  }
  body_match <- regexpr("<tbody[\\s\\S]*?</tbody>", html, perl = TRUE, ignore.case = TRUE)
  if (is.na(body_match) || body_match[[1]] < 1L) {
    body_match <- regexpr("<table[\\s\\S]*?</table>", html, perl = TRUE, ignore.case = TRUE)
  }
  if (is.na(body_match) || body_match[[1]] < 1L) {
    return(html)
  }
  body <- regmatches(html, body_match)
  trs <- gregexpr("<tr[\\s\\S]*?</tr>", body, perl = TRUE, ignore.case = TRUE)
  row_html <- regmatches(body, trs)[[1]]
  if (!length(row_html)) {
    return(html)
  }
  if (length(row_html) == length(parsed$rows) + 1L) {
    row_html <- row_html[-1L]
  }

  for (i in seq_len(nrow(claims))) {
    status <- as.character(claims$status[[i]] %|na|% "")
    color <- audit_status_color(status)
    if (is.na(color)) {
      next
    }
    loc <- locate_parsed_claim(parsed, claims[i, , drop = FALSE])
    html_part <- as.character(claims$html_part[[i]] %|na|% "coef")
    if (is.null(loc)) {
      next
    }
    row_i <- loc$row
    col_idx <- loc$col
    if (row_i > length(row_html)) {
      next
    }
    title <- audit_status_title(claims[i, , drop = FALSE])
    tr <- row_html[[row_i]]
    tds <- gregexpr("<t[dh][^>]*>[\\s\\S]*?</t[dh]>", tr, perl = TRUE, ignore.case = TRUE)
    cells <- regmatches(tr, tds)[[1]]
    if (col_idx > length(cells)) {
      next
    }
    old <- cells[[col_idx]]
    inner <- sub("^<t[dh][^>]*>", "", sub("</t[dh]>$", "", old, ignore.case = TRUE), ignore.case = TRUE)
    new_inner <- highlight_html_cell_number(inner, html_part, color, title)
    new_cell <- sub(inner, new_inner, old, fixed = TRUE)
    row_html[[row_i]] <- sub(old, new_cell, tr, fixed = TRUE)
    parsed$rows[[row_i]]$cells[[col_idx]] <- new_inner
  }

  new_body <- body
  for (r in seq_along(row_html)) {
    old_tr <- regmatches(body, trs)[[1]][[r]]
    new_body <- sub(old_tr, row_html[[r]], new_body, fixed = TRUE)
  }
  sub(body, new_body, html, fixed = TRUE)
}

#' Apply green/red/orange highlighting to audited numbers in HTML tables
#' @keywords internal
highlight_html_coef_deviations <- function(html, claims) {
  html <- as.character(html[[1]] %|na|% "")
  if (!nzchar(html) || is.null(claims) || !nrow(claims)) {
    return(html)
  }
  blocks <- extract_html_table_contexts(html)
  if (!length(blocks)) {
    return(html)
  }
  for (block in blocks) {
    tab_claims <- claims_for_html_table(claims, block$context)
    html <- sub(block$html, highlight_one_html_table(block$html, tab_claims), html, fixed = TRUE)
  }
  for (i in seq_len(nrow(claims))) {
    located <- FALSE
    for (block in extract_html_table_contexts(html)) {
      tab_claims <- claims_for_html_table(claims[i, , drop = FALSE], block$context)
      if (!nrow(tab_claims)) {
        next
      }
      if (!is.null(locate_parsed_claim(parse_html_table_cells(block$html), tab_claims))) {
        located <- TRUE
        break
      }
    }
    if (!located) {
      html <- highlight_unique_replicated_number(html, claims[i, , drop = FALSE])
    }
  }
  html
}

#' Tables plus nearby heading/caption text
#' @keywords internal
extract_html_table_contexts <- function(html) {
  html <- as.character(html[[1]] %|na|% "")
  tables <- extract_html_tables(html)
  if (!length(tables)) {
    return(list())
  }
  lapply(tables, function(tab) {
    pos <- regexpr(tab, html, fixed = TRUE)[[1]]
    before <- if (!is.na(pos) && pos > 1L) {
      substr(html, max(1L, pos - 800L), pos - 1L)
    } else {
      ""
    }
    heads <- gregexpr("<h[1-6][^>]*>[\\s\\S]*?</h[1-6]>", before, perl = TRUE, ignore.case = TRUE)
    head_txt <- ""
    if (length(heads[[1]]) && heads[[1]][[1]] > 0L) {
      found <- regmatches(before, heads)[[1]]
      if (length(found)) {
        head_txt <- normalize_html_label(found[[length(found)]])
      }
    }
    cap <- regmatches(tab, regexpr("<caption[\\s\\S]*?</caption>", tab, perl = TRUE, ignore.case = TRUE))
    cap_txt <- if (length(cap) && nzchar(cap[[1]])) normalize_html_label(cap[[1]]) else ""
    list(html = tab, context = trimws(paste(head_txt, cap_txt)))
  })
}

#' Keep claims whose sample matches this table's heading, when possible
#' @keywords internal
claims_for_html_table <- function(claims, context) {
  if (is.null(claims) || !nrow(claims)) {
    return(claims)
  }
  if (!"sample" %in% names(claims) || !nzchar(context)) {
    return(claims)
  }
  samples <- vapply(seq_len(nrow(claims)), function(i) {
    claim_chr_field(claims[i, , drop = FALSE], "sample", "")
  }, character(1))
  if (!any(nzchar(samples))) {
    return(claims)
  }
  compact_ctx <- compact_html_label(context)
  keep <- vapply(samples, function(sample) {
    if (!nzchar(sample)) {
      return(TRUE)
    }
    grepl(compact_html_label(sample), compact_ctx, fixed = TRUE)
  }, logical(1))
  claims[keep, , drop = FALSE]
}

#' Conservative fallback: highlight a unique replicated number in the HTML
#' @keywords internal
highlight_unique_replicated_number <- function(html, claim) {
  status <- as.character(claim$status[[1]] %|na|% "")
  color <- audit_status_color(status)
  if (is.na(color) || identical(status, "match")) {
    return(html)
  }
  replicated <- suppressWarnings(as.numeric(claim$replicated[[1]]))
  digits <- suppressWarnings(as.integer(claim$digits[[1]] %|na|% NA))
  if (!is.finite(replicated)) {
    return(html)
  }
  token <- if (is.finite(digits) && digits >= 0L) {
    sprintf(paste0("%.", digits, "f"), replicated)
  } else {
    format(replicated, scientific = FALSE, trim = TRUE)
  }
  hits <- gregexpr(token, html, fixed = TRUE)[[1]]
  if (length(hits) != 1L || hits[[1]] < 1L) {
    return(html)
  }
  title <- audit_status_title(claim)
  repl <- sprintf(
    "<span class=\"re-coef-dev\" style=\"color:%s\" title=\"%s\">%s</span>",
    color,
    html_attr_escape(title),
    token
  )
  sub(token, repl, html, fixed = TRUE)
}

#' Highlight baked/live display HTML for one exhibit
#' @keywords internal
highlight_display_coef_deviations <- function(
  html,
  doi,
  what,
  repo = NULL,
  folder = NULL
) {
  html <- as.character(html[[1]] %|na|% "")
  if (!nzchar(html) || !grepl("<table", html, ignore.case = TRUE)) {
    return(html)
  }
  claims <- tryCatch(
    display_coef_claims(html, doi, what, repo = repo, folder = folder),
    error = function(e) NULL
  )
  if (is.null(claims) || !nrow(claims)) {
    return(html)
  }
  if ("exhibit" %in% names(claims)) {
    sub <- claims[claims$exhibit == what, , drop = FALSE]
    if (nrow(sub)) {
      claims <- sub
    }
  }
  tryCatch(
    highlight_html_coef_deviations(html, claims),
    error = function(e) html
  )
}
