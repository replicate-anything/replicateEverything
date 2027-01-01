#' Highlight audited numbers on baked display HTML
#'
#' Applies to any audited displayed number: coefficients, z/t, SE, p, N, R2,
#' and summary statistics. Unaudited numbers stay black. Printed matches are
#' green. A printed difference within tolerance is yellow-green. A larger
#' difference is orange, unless it changes significance, in which case it is
#' red. The exhibit in the Shiny list takes the most severe color among
#' its audited numbers.
#' Hover text shows the published number. The color rules are listed by
#' [display_color_legend_html()].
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
  header_rows <- list()
  if (length(header_block) && nzchar(header_block[[1]])) {
    header_tr_pos <- gregexpr("<tr[\\s\\S]*?</tr>", header_block[[1]], perl = TRUE, ignore.case = TRUE)
    header_tr <- regmatches(header_block[[1]], header_tr_pos)[[1]]
    if (!length(header_tr)) {
      header_tr <- header_block[[1]]
    }
    header_rows <- lapply(header_tr, function(header_src) {
      ths <- gregexpr("<th[^>]*>[\\s\\S]*?</th>", header_src, perl = TRUE, ignore.case = TRUE)
      labs <- regmatches(header_src, ths)[[1]]
      unname(vapply(labs, normalize_html_label, character(1)))
    })
    headers <- header_rows[[length(header_rows)]]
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
  body_width <- if (length(rows) && length(rows[[1]]$cells)) {
    length(rows[[1]]$cells)
  } else {
    0L
  }
  if (body_width > 0L && length(header_rows)) {
    matching <- Filter(function(labs) length(labs) == body_width, header_rows)
    if (length(matching)) {
      headers <- matching[[1]]
    }
  }
  list(headers = headers, header_rows = header_rows, rows = rows)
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

#' Header rows that can identify a table column
#' @keywords internal
parsed_header_candidates <- function(parsed) {
  if (is.null(parsed)) {
    return(list())
  }
  rows <- parsed$header_rows
  if (is.null(rows)) {
    rows <- list()
  }
  c(list(parsed$headers), rows)
}

#' Find the parsed column index for a claim
#' @keywords internal
find_parsed_col_index <- function(parsed, claim) {
  if (is.null(parsed) || !length(parsed$headers)) {
    return(NA_integer_)
  }
  html_col <- claim_chr_field(claim, "html_col", "")
  if (nzchar(html_col)) {
    col_key <- normalize_html_label(html_col)
    for (headers in parsed_header_candidates(parsed)) {
      if (!length(headers)) {
        next
      }
      idx <- match(col_key, headers)
      if (!is.na(idx)) {
        return(idx)
      }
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

#' Display grade rank; higher is more severe
#' @keywords internal
display_grade_rank <- function(grade) {
  grade <- as.character(grade[[1]] %|na|% "")
  switch(
    grade,
    exact = 1L,
    within = 2L,
    minor = 3L,
    major = 4L,
    0L
  )
}

#' Most severe display grade in a set
#' @keywords internal
worst_display_grade <- function(grades) {
  grades <- as.character(grades %|na|% "")
  grades <- grades[nzchar(grades)]
  if (!length(grades)) {
    return("")
  }
  ranks <- vapply(grades, display_grade_rank, integer(1))
  grades[[which.max(ranks)]]
}

#' Color for a display grade or legacy audit status
#' @keywords internal
audit_status_color <- function(status) {
  status <- as.character(status[[1]] %|na|% "")
  if (status %in% c("exact", "match")) {
    return("#1b7f3a")
  }
  if (identical(status, "within")) {
    return("#7cb342")
  }
  if (status %in% c("minor", "known")) {
    return("#e67e22")
  }
  if (status %in% c("major", "fail")) {
    return("#c0392b")
  }
  NA_character_
}

#' Hover title for an audited number
#' @keywords internal
audit_status_title <- function(claim) {
  published <- claim$published[[1]]
  paste0("Published: ", format(published, scientific = FALSE, trim = TRUE))
}

#' Star level from a coefficient and standard error
#' @keywords internal
claim_star_level <- function(coef, se) {
  coef <- suppressWarnings(as.numeric(coef[[1]] %|na|% NA))
  se <- suppressWarnings(as.numeric(se[[1]] %|na|% NA))
  if (!is.finite(coef) || !is.finite(se) || se <= 0) {
    return(NA_integer_)
  }
  z <- abs(coef / se)
  if (z >= stats::qnorm(0.995)) {
    return(3L)
  }
  if (z >= stats::qnorm(0.975)) {
    return(2L)
  }
  if (z >= stats::qnorm(0.95)) {
    return(1L)
  }
  0L
}

#' Star level from a z or t statistic
#' @keywords internal
claim_star_level_from_z <- function(z) {
  z <- suppressWarnings(as.numeric(z[[1]] %|na|% NA))
  if (!is.finite(z)) {
    return(NA_integer_)
  }
  claim_star_level(z, 1)
}

#' Star level from a p-value
#' @keywords internal
claim_star_level_from_p <- function(p) {
  p <- suppressWarnings(as.numeric(p[[1]] %|na|% NA))
  if (!is.finite(p) || p < 0) {
    return(NA_integer_)
  }
  if (p <= 0.01) {
    return(3L)
  }
  if (p <= 0.05) {
    return(2L)
  }
  if (p <= 0.10) {
    return(1L)
  }
  0L
}

#' Significance change between two estimates
#'
#' Returns `major` for a same-sign star change, or for a move from
#' significantly positive to significantly negative (or the reverse).
#' A sign change while either side is insignificant is `minor`.
#' Otherwise `""`.
#'
#' @keywords internal
claim_significance_grade <- function(
  published_value,
  replicated_value,
  published_stars,
  replicated_stars
) {
  published_value <- suppressWarnings(as.numeric(published_value[[1]] %|na|% NA))
  replicated_value <- suppressWarnings(as.numeric(replicated_value[[1]] %|na|% NA))
  published_stars <- suppressWarnings(as.integer(published_stars[[1]] %|na|% NA))
  replicated_stars <- suppressWarnings(as.integer(replicated_stars[[1]] %|na|% NA))
  if (!is.finite(published_value) || !is.finite(replicated_value) ||
      !is.finite(published_stars) || !is.finite(replicated_stars)) {
    return("")
  }
  pub_sig <- published_stars >= 1L
  rep_sig <- replicated_stars >= 1L
  sign_changed <- sign(published_value) != sign(replicated_value) &&
    published_value != 0 && replicated_value != 0
  if (isTRUE(sign_changed) && isTRUE(pub_sig) && isTRUE(rep_sig)) {
    return("major")
  }
  if (isTRUE(sign_changed) && (!isTRUE(pub_sig) || !isTRUE(rep_sig))) {
    return("minor")
  }
  if (published_stars != replicated_stars) {
    return("major")
  }
  ""
}

#' Magnitude grade for one audited number
#' @keywords internal
claim_magnitude_grade <- function(replicated, published, digits = NA, tolerance = NA) {
  replicated <- suppressWarnings(as.numeric(replicated[[1]] %|na|% NA))
  published <- suppressWarnings(as.numeric(published[[1]] %|na|% NA))
  if (!is.finite(published)) {
    return("")
  }
  if (!is.finite(replicated)) {
    return("major")
  }
  if (isTRUE(claim_printed_match(replicated, published, digits = digits))) {
    return("exact")
  }
  within <- claim_within_tolerance(
    replicated,
    published,
    tolerance = claim_effective_tolerance(digits, tolerance)
  )
  if (isTRUE(within)) {
    return("within")
  }
  "minor"
}

#' Pairing key for a coefficient and its standard error
#' @keywords internal
display_claim_pair_key <- function(claim) {
  paste(
    claim_chr_field(claim, "exhibit", ""),
    claim_chr_field(claim, "model", ""),
    claim_chr_field(claim, "term", claim_chr_field(claim, "variable", "")),
    claim_chr_field(claim, "html_row", ""),
    claim_chr_field(claim, "html_col", ""),
    claim_chr_field(claim, "sample", ""),
    claim_chr_field(claim, "column", ""),
    claim_chr_field(claim, "treat", ""),
    claim_chr_field(claim, "outcome", ""),
    claim_chr_field(claim, "method", ""),
    sep = "\n"
  )
}

#' Statistic name used for display grading
#' @keywords internal
display_claim_statistic <- function(claim) {
  stat <- tolower(claim_chr_field(claim, "statistic", ""))
  if (!nzchar(stat)) {
    stat <- tolower(claim_chr_field(claim, "html_part", ""))
  }
  stat
}

#' Assign a display grade to each claim
#'
#' Grades use printed digits, the effective tolerance, and, for
#' coefficients paired with standard errors, significance at .10, .05,
#' and .01. An exact printed match stays green.
#'
#' @keywords internal
grade_display_claims <- function(claims) {
  if (is.null(claims) || !is.data.frame(claims) || !nrow(claims)) {
    return(claims)
  }
  n <- nrow(claims)
  grades <- vapply(seq_len(n), function(i) {
    claim <- claims[i, , drop = FALSE]
    replicated <- if ("replicated" %in% names(claim)) claim$replicated[[1]] else NA
    published <- if ("published" %in% names(claim)) claim$published[[1]] else NA
    digits <- if ("digits" %in% names(claim)) claim$digits[[1]] else NA
    tolerance <- if ("tolerance" %in% names(claim)) claim$tolerance[[1]] else NA
    if (!is.finite(suppressWarnings(as.numeric(published)))) {
      return("")
    }
    if (!("replicated" %in% names(claim)) ||
        (!is.finite(suppressWarnings(as.numeric(replicated))) &&
           !identical(as.character(replicated), "NA") &&
           !is.na(replicated))) {
      status <- claim_chr_field(claim, "status", "")
      return(switch(status, match = "exact", known = "minor", fail = "major", ""))
    }
    claim_magnitude_grade(replicated, published, digits = digits, tolerance = tolerance)
  }, character(1))

  stats <- vapply(seq_len(n), function(i) display_claim_statistic(claims[i, , drop = FALSE]), character(1))
  keys <- vapply(seq_len(n), function(i) display_claim_pair_key(claims[i, , drop = FALSE]), character(1))

  upgrade <- function(i, sig_grade) {
    if (!nzchar(sig_grade) || !nzchar(grades[[i]]) || identical(grades[[i]], "exact")) {
      return(invisible(NULL))
    }
    if (display_grade_rank(sig_grade) > display_grade_rank(grades[[i]])) {
      grades[[i]] <<- sig_grade
    }
    invisible(NULL)
  }

  for (i in seq_len(n)) {
    if (!stats[[i]] %in% c("z", "t", "stat")) {
      next
    }
    sig <- claim_significance_grade(
      claims$published[[i]],
      claims$replicated[[i]],
      claim_star_level_from_z(claims$published[[i]]),
      claim_star_level_from_z(claims$replicated[[i]])
    )
    upgrade(i, sig)
  }
  if ("published" %in% names(claims) && "replicated" %in% names(claims)) {
    for (i in seq_len(n)) {
      if (!stats[[i]] %in% c("p", "pval", "pvalue", "p.value")) {
        next
      }
      sig <- claim_significance_grade(
        1,
        1,
        claim_star_level_from_p(claims$published[[i]]),
        claim_star_level_from_p(claims$replicated[[i]])
      )
      upgrade(i, sig)
    }
  }

  coef_idx <- which(stats == "coef")
  se_idx <- which(stats == "se")
  if (length(coef_idx) && length(se_idx) &&
      "published" %in% names(claims) && "replicated" %in% names(claims)) {
    for (i in coef_idx) {
      mates <- se_idx[keys[se_idx] == keys[[i]]]
      if (!length(mates)) {
        next
      }
      j <- mates[[1]]
      sig <- claim_significance_grade(
        claims$published[[i]],
        claims$replicated[[i]],
        claim_star_level(claims$published[[i]], claims$published[[j]]),
        claim_star_level(claims$replicated[[i]], claims$replicated[[j]])
      )
      upgrade(i, sig)
      upgrade(j, sig)
    }
  }

  claims$display_grade <- grades
  claims
}

#' Worst display grade for one exhibit's claims
#' @keywords internal
exhibit_display_grade <- function(claims) {
  if (is.null(claims) || !nrow(claims)) {
    return("")
  }
  if (!"display_grade" %in% names(claims)) {
    claims <- grade_display_claims(claims)
  }
  worst_display_grade(claims$display_grade)
}

#' Exhibit grades from a saved coefficient audit
#' @keywords internal
study_exhibit_display_grades <- function(folder, registry_root = NULL) {
  folder <- as.character(folder %|na|% "")
  if (!nzchar(folder)) {
    return(stats::setNames(character(0), character(0)))
  }
  report <- read_study_coef_audit(folder, registry_root = registry_root)
  if (is.null(report) || !nrow(report) || !"exhibit" %in% names(report)) {
    return(stats::setNames(character(0), character(0)))
  }
  graded <- grade_display_claims(report)
  exhibits <- unique(as.character(graded$exhibit))
  grades <- vapply(exhibits, function(ex) {
    exhibit_display_grade(graded[as.character(graded$exhibit) == ex, , drop = FALSE])
  }, character(1))
  stats::setNames(grades, exhibits)
}

#' HTML for the display color legend
#' @keywords internal
display_color_legend_html <- function() {
  item <- function(color, text) {
    sprintf(
      "<li><span style=\"color:%s;font-weight:600\">&#9632;</span> %s</li>",
      color,
      text
    )
  }
  paste0(
    "<div class=\"display-color-legend\">",
    "<p>Audited numbers use these colors. The exhibit in the list takes the most severe color among the audited numbers in that table.</p>",
    "<ul>",
    item("#212529", "Black: not audited."),
    item("#1b7f3a", "Green: the printed digits match the paper."),
    item("#7cb342", "Yellow-green: the printed digits differ, and the gap is within tolerance."),
    item("#e67e22", "Orange: the gap is past tolerance, and the change is not a red significance change."),
    item("#c0392b", "Red: significance changes. Stars change at .10, .05, or .01 and the sign stays the same, or a significantly positive estimate becomes significantly negative, or the reverse."),
    item("#6c757d", "Grey: an added analysis that is not in the published table."),
    "</ul>",
    "<p>Tolerance is one unit in the last printed place: 0.001 for three digits, 0.01 for two digits, 0.1 for one digit. Counts are exact. A larger recorded tolerance is kept. Universal zero tolerance requires printed-digit agreement.</p>",
    "<p>Significance is judged from the coefficient and standard error together. A sign change is orange when either side is insignificant. If the coefficient and the standard error both differ and the stars change, both take the same color. An exact printed match stays green. A standard error with no paired coefficient, and other statistics that are not significance tests, use the magnitude colors only.</p>",
    "<p>Known deviations use these same colors. The deviation memo is the explanation.</p>",
    "</div>"
  )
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
    status <- if ("display_grade" %in% names(claims)) {
      as.character(claims$display_grade[[i]] %|na|% "")
    } else {
      as.character(claims$status[[i]] %|na|% "")
    }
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

#' Apply display-grade highlighting to audited numbers in HTML tables
#' @keywords internal
highlight_html_coef_deviations <- function(html, claims) {
  html <- as.character(html[[1]] %|na|% "")
  if (!nzchar(html) || is.null(claims) || !nrow(claims)) {
    return(html)
  }
  claims <- grade_display_claims(claims)
  blocks <- extract_html_table_contexts(html)
  if (!length(blocks)) {
    return(html)
  }
  assigned <- vector("list", length(blocks))
  unresolved <- list()
  for (i in seq_len(nrow(claims))) {
    hit <- locate_claim_block(blocks, claims[i, , drop = FALSE])
    if (is.null(hit)) {
      unresolved[[length(unresolved) + 1L]] <- claims[i, , drop = FALSE]
      next
    }
    assigned[[hit$index]] <- rbind(assigned[[hit$index]], claims[i, , drop = FALSE])
  }
  for (i in seq_along(blocks)) {
    tab_claims <- assigned[[i]]
    if (is.null(tab_claims) || !nrow(tab_claims)) {
      next
    }
    painted <- highlight_one_html_table(blocks[[i]]$html, tab_claims)
    html <- sub(
      blocks[[i]]$html,
      painted,
      html,
      fixed = TRUE
    )
  }
  for (claim in unresolved) {
    html <- highlight_unique_replicated_number(html, claim)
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

#' Phrases that can tie a claim to one panel heading
#' @keywords internal
claim_table_context_phrases <- function(claim) {
  phrases <- character(0)
  sample <- claim_chr_field(claim, "sample", "")
  if (nzchar(sample)) {
    phrases <- c(phrases, normalize_html_label(sample))
  }
  model <- claim_chr_field(claim, "model", "")
  if (nzchar(model)) {
    phrases <- c(phrases, normalize_html_label(model))
    if (grepl("^p[0-9]+$", model, ignore.case = TRUE)) {
      n <- suppressWarnings(as.integer(sub("^[pP]", "", model)))
      if (is.finite(n) && n >= 1L && n <= 30L) {
        roman <- tolower(as.character(utils::as.roman(n)))
        phrases <- c(
          phrases,
          paste("panel", n),
          paste("panel", roman),
          paste("column", n),
          paste("col", n)
        )
      }
    }
  }
  unique(phrases[nzchar(phrases)])
}

#' Whether a claim's panel label appears in this table heading
#' @keywords internal
claim_matches_table_context <- function(claim, context) {
  ctx <- paste0(" ", normalize_html_label(context), " ")
  if (!nzchar(trimws(ctx))) {
    return(FALSE)
  }
  phrases <- claim_table_context_phrases(claim)
  if (!length(phrases)) {
    return(FALSE)
  }
  any(vapply(phrases, function(phrase) {
    grepl(paste0(" ", phrase, " "), ctx, fixed = TRUE)
  }, logical(1)))
}

#' Printed display token for a claim's replicated value
#' @keywords internal
claim_replicated_printed <- function(claim) {
  replicated <- suppressWarnings(as.numeric(claim$replicated[[1]] %|na|% NA))
  digits <- suppressWarnings(as.integer(claim$digits[[1]] %|na|% NA))
  if (!is.finite(replicated)) {
    return("")
  }
  if (is.finite(digits) && digits >= 0L) {
    return(sprintf(paste0("%.", digits, "f"), replicated))
  }
  format(replicated, scientific = FALSE, trim = TRUE)
}

#' Choose the one table that belongs to a claim
#'
#' Repeated row and column labels can locate the same claim in several
#' panels. Prefer a unique panel heading, then a unique printed value.
#' Leave the claim unpainted when the table is still ambiguous.
#' @keywords internal
locate_claim_block <- function(blocks, claim) {
  if (!length(blocks)) {
    return(NULL)
  }
  hits <- list()
  for (i in seq_along(blocks)) {
    tab_claims <- claims_for_html_table(claim, blocks[[i]]$context)
    if (!nrow(tab_claims)) {
      next
    }
    parsed <- parse_html_table_cells(blocks[[i]]$html)
    loc <- locate_parsed_claim(parsed, claim)
    if (is.null(loc)) {
      next
    }
    hits[[length(hits) + 1L]] <- list(index = i, parsed = parsed, loc = loc)
  }
  if (!length(hits)) {
    return(NULL)
  }
  if (length(hits) == 1L) {
    return(hits[[1]])
  }
  ctx_hits <- Filter(function(hit) {
    claim_matches_table_context(claim, blocks[[hit$index]]$context)
  }, hits)
  if (length(ctx_hits) == 1L) {
    return(ctx_hits[[1]])
  }
  pool <- if (length(ctx_hits)) ctx_hits else hits
  printed <- claim_replicated_printed(claim)
  html_part <- claim_chr_field(claim, "html_part", claim_chr_field(claim, "statistic", "coef"))
  digits <- suppressWarnings(as.integer(claim$digits[[1]] %|na|% NA))
  if (nzchar(printed)) {
    num_hits <- Filter(function(hit) {
      row_cells <- hit$parsed$rows[[hit$loc$row]]$cells
      if (hit$loc$col > length(row_cells)) {
        return(FALSE)
      }
      displayed <- extract_html_part_number(row_cells[[hit$loc$col]], html_part)
      if (!is.finite(displayed)) {
        return(FALSE)
      }
      shown <- if (is.finite(digits) && digits >= 0L) {
        sprintf(paste0("%.", digits, "f"), displayed)
      } else {
        format(displayed, scientific = FALSE, trim = TRUE)
      }
      identical(shown, printed)
    }, pool)
    if (length(num_hits) == 1L) {
      return(num_hits[[1]])
    }
  }
  NULL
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
  status <- if ("display_grade" %in% names(claim)) {
    as.character(claim$display_grade[[1]] %|na|% "")
  } else {
    as.character(claim$status[[1]] %|na|% "")
  }
  color <- audit_status_color(status)
  if (is.na(color) || status %in% c("exact", "match")) {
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
