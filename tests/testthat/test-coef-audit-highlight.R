test_that("classify_coef_claim uses printed digits or effective tolerance", {
  expect_identical(classify_coef_claim(1.001, 1.000, tolerance = 0.01), "match")
  expect_identical(
    classify_coef_claim(1.20, 1.00, corrected = 1.20, tolerance = 0.01),
    "fail"
  )
  expect_identical(
    classify_coef_claim(1.20, 1.00, known_flag = TRUE, tolerance = 0.01),
    "fail"
  )
  expect_identical(classify_coef_claim(1.20, 1.00, tolerance = 0.01), "fail")
  expect_identical(classify_coef_claim(1.004, 1.000, digits = 2, tolerance = NA), "match")
  expect_identical(classify_coef_claim(1.206, 1.20, digits = 2, tolerance = 0.005), "match")
  expect_identical(classify_coef_claim(1.22, 1.20, digits = 2, tolerance = 0.005), "fail")
})

test_that("display grades separate exact, within tolerance, and past tolerance", {
  claims <- data.frame(
    statistic = c("coef", "nobs", "mean"),
    published = c(1.20, 100, 8.05),
    replicated = c(1.20, 100, 8.06),
    digits = c(2L, 0L, 2L),
    tolerance = c(0.005, 0, 0.005),
    stringsAsFactors = FALSE
  )
  graded <- grade_display_claims(claims)
  expect_identical(graded$display_grade, c("exact", "exact", "within"))
  past <- claims
  past$replicated[[3]] <- 8.20
  expect_identical(grade_display_claims(past)$display_grade[[3]], "minor")
})

test_that("significance changes color a coefficient and its standard error", {
  claims <- data.frame(
    model = "m1",
    term = c("x", "x", "z", "z"),
    statistic = c("coef", "se", "coef", "se"),
    html_row = c("x", "x", "z", "z"),
    html_col = c("I", "I", "I", "I"),
    published = c(0.50, 0.20, 0.50, 0.20),
    replicated = c(0.50, 0.40, -0.50, 0.20),
    digits = c(2L, 2L, 2L, 2L),
    tolerance = c(0.01, 0.01, 0.01, 0.01),
    stringsAsFactors = FALSE
  )
  graded <- grade_display_claims(claims)
  expect_identical(graded$display_grade[[1]], "exact")
  expect_identical(graded$display_grade[[2]], "major")
  expect_identical(graded$display_grade[[3]], "major")
  expect_identical(graded$display_grade[[4]], "exact")
  small_sign <- claims[3:4, ]
  small_sign$published <- c(0.04, 0.20)
  small_sign$replicated <- c(-0.04, 0.20)
  expect_identical(grade_display_claims(small_sign)$display_grade[[1]], "minor")
  expect_identical(exhibit_display_grade(graded), "major")
})

test_that("highlight marks exact green, within yellow-green, past tolerance orange, and unaudited black", {
  html <- paste0(
    "<table><thead><tr><th>Independent Variable</th><th>I</th><th>II</th></tr></thead>",
    "<tbody>",
    "<tr><td>Oil</td><td>1.234<br/>(2.00)</td><td>9.999<br/>(1.10)</td></tr>",
    "<tr><td>Known</td><td>0.500<br/>(1.00)</td><td></td></tr>",
    "<tr><td>Unaudited</td><td>3.210<br/>(0.40)</td><td></td></tr>",
    "<tr><td>Observations</td><td>1,482</td><td>900</td></tr>",
    "<tr><td>R2</td><td>0.42</td><td></td></tr>",
    "</tbody></table>"
  )
  claims <- data.frame(
    html_row = c("Oil", "Oil", "Oil", "Known", "Observations", "R2"),
    html_col = c("I", "I", "II", "I", "I", "I"),
    html_part = c("coef", "z", "coef", "coef", "nobs", "r2"),
    published = c(1.234, 2.00, 1.100, 0.400, 1482, 0.40),
    replicated = c(1.234, 2.00, 9.999, 0.500, 1482, 0.42),
    status = c("match", "match", "fail", "fail", "match", "fail"),
    pass = c(TRUE, TRUE, FALSE, FALSE, TRUE, FALSE),
    known = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
    note = c("", "", "", "erratum", "", ""),
    digits = c(3, 2, 3, 3, 0, 2),
    tolerance = c(0.001, 0.01, 0.001, 0.001, 0, 0.01),
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>1.234")
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>2.00")
  expect_match(out, "style=\"color:#e67e22\"[^>]*>9.999")
  expect_match(out, "title=\"Published: 1.1")
  expect_match(out, "style=\"color:#e67e22\"[^>]*>0.500")
  expect_false(grepl("Known deviation", out, fixed = TRUE))
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>1,482")
  expect_match(out, "style=\"color:#e67e22\"[^>]*>0.42")
  expect_false(grepl("outline:2px", out, fixed = TRUE))
  expect_false(grepl("re-coef-dev[^>]*>3.210", out))
  expect_false(grepl("re-coef-dev[^>]*>900", out))
  expect_match(sanitize_display_html(out), "re-coef-dev")
  expect_match(sanitize_display_html(out), "title=")
})

test_that("audited errors color in red, including NA and bracketed z", {
  html <- paste0(
    "<table><thead><tr><th></th><th>Delinked?</th></tr></thead>",
    "<tbody>",
    "<tr><td>GO_DDR</td><td>0.111<br/>[2.00]</td></tr>",
    "<tr><td>Anocracy</td><td>NA</td></tr>",
    "</tbody></table>"
  )
  claims <- data.frame(
    html_row = c("", "Anocracy"),
    html_col = c("", "Delinked?"),
    html_part = c("coef", "mean"),
    statistic = c("me", "mean"),
    term = c("GO_DDR", "Anocracy"),
    column = c("1", ""),
    published = c(-0.038, 0.20),
    replicated = c(0.111, NA),
    status = c("fail", "fail"),
    note = c("", ""),
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  expect_match(out, "style=\"color:#e67e22\"[^>]*>0.111")
  expect_match(out, "style=\"color:#c0392b\"[^>]*>NA")
  expect_match(out, "title=\"Published: -0.038")
})

test_that("repeated panel labels keep each published hover on its own table", {
  html <- paste0(
    "<h4>Panel I</h4>",
    "<table><thead><tr><th></th><th>RUF Abductees</th></tr></thead>",
    "<tbody><tr><td>Interaction</td><td>-1.40<br/>[0.82]</td></tr></tbody></table>",
    "<h4>Panel IV</h4>",
    "<table><thead><tr><th></th><th>RUF Abductees</th></tr></thead>",
    "<tbody><tr><td>Interaction</td><td>-0.68<br/>[0.21]</td></tr></tbody></table>"
  )
  claims <- data.frame(
    model = c("p1", "p4"),
    html_row = c("Interaction", "Interaction"),
    html_col = c("RUF Abductees", "RUF Abductees"),
    html_part = c("se", "se"),
    statistic = c("se", "se"),
    published = c(0.83, 0.21),
    digits = c(2L, 2L),
    status = c("fail", "match"),
    note = c("", ""),
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  panel_iv <- sub(".*<h4>Panel IV</h4>", "", out)
  expect_match(panel_iv, "title=\"Published: 0.21\"")
  expect_false(grepl("Published: 0.83", panel_iv, fixed = TRUE))
  expect_match(panel_iv, "style=\"color:#1b7f3a\"[^>]*>0.21")
  expect_match(out, "title=\"Published: 0.83\"")
})

test_that("sample headings keep panel tables from sharing one claim", {
  html <- paste0(
    "<h4>Column 1 (whole world)</h4>",
    "<table><thead><tr><th>variable</th><th>mean</th></tr></thead>",
    "<tbody><tr><td>logpgp95</td><td>8.3</td></tr></tbody></table>",
    "<h4>Column 2 (base sample)</h4>",
    "<table><thead><tr><th>variable</th><th>mean</th></tr></thead>",
    "<tbody><tr><td>logpgp95</td><td>8.1</td></tr></tbody></table>"
  )
  claims <- data.frame(
    sample = "base_sample",
    variable = "logpgp95",
    statistic = "mean",
    html_part = "mean",
    published = 8.05,
    replicated = 8.1,
    digits = 2L,
    status = "fail",
    note = "",
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  expect_false(grepl("re-coef-dev[^>]*>8.3", out))
  expect_match(out, "style=\"color:#e67e22\"[^>]*>8.1")
})

test_that("modelsummary standard errors color the following blank row", {
  html <- paste0(
    "<table><thead><tr><th></th><th>(1)</th></tr></thead><tbody>",
    "<tr><td>avexpr</td><td>0.52</td></tr>",
    "<tr><td></td><td>(0.06)</td></tr>",
    "<tr><td>num.obs.</td><td>64</td></tr>",
    "</tbody></table>"
  )
  claims <- data.frame(
    column = c("(1)", "(1)", "(1)"),
    term = c("avexpr", "avexpr", "avexpr"),
    statistic = c("coef", "se", "nobs"),
    html_part = c("coef", "se", "nobs"),
    published = c(0.52, 0.20, 64),
    replicated = c(0.52, 0.06, 64),
    digits = c(2L, 2L, 0L),
    status = c("match", "fail", "match"),
    note = c("", "", ""),
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>0.52")
  expect_match(out, "style=\"color:#e67e22\"[^>]*>0.06")
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>64")
})

test_that("model and term locate an audited coefficient without html_row", {
  html <- paste0(
    "<table><thead><tr><th>Model</th><th>Term</th><th>Coefficient</th><th>t</th></tr></thead>",
    "<tbody>",
    "<tr><td>tab1_m1</td><td>POVERTY</td><td>0.204</td><td>1.20</td></tr>",
    "<tr><td>tab1_m2</td><td>POVERTY</td><td>0.999</td><td>1.11</td></tr>",
    "</tbody></table>"
  )
  claims <- data.frame(
    model = c("tab1_m1", "tab1_m2"),
    term = c("POVERTY", "POVERTY"),
    statistic = c("coef", "coef"),
    html_part = c("coef", "coef"),
    published = c(0.204, 0.159),
    status = c("match", "fail"),
    note = c("", ""),
    stringsAsFactors = FALSE
  )
  out <- highlight_html_coef_deviations(html, claims)
  expect_match(out, "style=\"color:#1b7f3a\"[^>]*>0.204")
  expect_match(out, "style=\"color:#c0392b\"[^>]*>0.999")
})

test_that("cap_coef_audit_report keeps failures first and respects the row cap", {
  df <- data.frame(
    exhibit = "tab_1",
    claim_id = paste0("c", 1:6),
    status = c("match", "fail", "known", "match", "fail", "match"),
    pass = c(TRUE, FALSE, FALSE, TRUE, FALSE, TRUE),
    stringsAsFactors = FALSE
  )
  capped <- cap_coef_audit_report(df, max_rows = 3L, max_bytes = 65536L)
  expect_true(capped$truncated)
  expect_equal(nrow(capped$report), 3L)
  expect_equal(capped$report$status[[1]], "fail")
  expect_true(all(capped$report$status[1:2] %in% c("fail", "known")))
})

test_that("multi-row headers still locate roman-numeral columns", {
  html <- paste0(
    "<table><thead>",
    "<tr><th></th><th>I</th><th>II</th></tr>",
    "<tr><th>Measure of Strength/Weakness</th><th>Instability</th><th>Strong</th></tr>",
    "</thead><tbody>",
    "<tr><td>Natural resources</td><td>2.415<br/>(3.93)</td><td>8.537<br/>(3.36)</td></tr>",
    "</tbody></table>"
  )
  parsed <- parse_html_table_cells(html)
  expect_equal(unname(parsed$headers), c("", "i", "ii"))
  claim <- data.frame(
    html_row = "Natural resources",
    html_col = "II",
    html_part = "coef",
    statistic = "coef",
    stringsAsFactors = FALSE
  )
  loc <- locate_parsed_claim(parsed, claim)
  expect_equal(loc$col, 3L)
  expect_equal(extract_html_part_number(parsed$rows[[loc$row]]$cells[[loc$col]], "coef"), 8.537)
})

test_that("multi-key locators distinguish repeated html_row labels", {
  html <- paste0(
    "<table><thead><tr><th>Treatment</th><th>Outcome</th><th>Method</th><th>ATT</th></tr></thead>",
    "<tbody>",
    "<tr><td>Entered DDR</td><td>Delinked?</td><td>A: propensity</td><td>-0.09</td></tr>",
    "<tr><td>Entered DDR</td><td>Delinked?</td><td>B: Mahalanobis</td><td>-0.04</td></tr>",
    "</tbody></table>"
  )
  parsed <- parse_html_table_cells(html)
  claim_a <- data.frame(
    html_row = "Entered DDR",
    html_outcome = "Delinked?",
    html_method = "A: propensity",
    html_col = "ATT",
    html_part = "att",
    statistic = "att",
    stringsAsFactors = FALSE
  )
  claim_b <- claim_a
  claim_b$html_method <- "B: Mahalanobis"
  loc_a <- locate_parsed_claim(parsed, claim_a)
  loc_b <- locate_parsed_claim(parsed, claim_b)
  expect_equal(loc_a$row, 1L)
  expect_equal(loc_b$row, 2L)
  expect_equal(extract_html_part_number(parsed$rows[[loc_a$row]]$cells[[loc_a$col]], "att"), -0.09)
  expect_equal(extract_html_part_number(parsed$rows[[loc_b$row]]$cells[[loc_b$col]], "att"), -0.04)
})

test_that("standard-error claims move to the blank next row", {
  html <- paste0(
    "<table><thead><tr><th></th><th>(1)</th></tr></thead>",
    "<tbody>",
    "<tr><td>Prior war a</td><td>-0.954</td></tr>",
    "<tr><td></td><td>(0.314)</td></tr>",
    "</tbody></table>"
  )
  parsed <- parse_html_table_cells(html)
  se_claim <- data.frame(
    html_row = "Prior war a",
    html_col = "(1)",
    html_part = "se",
    statistic = "se",
    stringsAsFactors = FALSE
  )
  loc <- locate_parsed_claim(parsed, se_claim)
  expect_equal(loc$row, 2L)
  expect_equal(extract_html_part_number(parsed$rows[[loc$row]]$cells[[loc$col]], "se"), 0.314)
})

test_that("write_study_coef_audit writes a capped CSV and JSON sidecar", {
  tmp <- withr::local_tempdir()
  df <- empty_coef_audit_df()
  df[1, ] <- NA
  df$doi[[1]] <- "10.9999/demo"
  df$folder[[1]] <- "demo"
  df$exhibit[[1]] <- "tab_1"
  df$claim_id[[1]] <- "c1"
  df$term[[1]] <- "x"
  df$statistic[[1]] <- "coef"
  df$published[[1]] <- 1
  df$corrected[[1]] <- 1
  df$replicated[[1]] <- 1
  df$abs_diff[[1]] <- 0
  df$pass[[1]] <- TRUE
  df$known[[1]] <- FALSE
  df$status[[1]] <- "match"
  df$note[[1]] <- ""
  df$html_row[[1]] <- "X"
  df$html_col[[1]] <- "I"
  df$html_part[[1]] <- "coef"
  df$digits[[1]] <- 3L
  df$tolerance[[1]] <- 0.001
  df$printed_match[[1]] <- TRUE
  df$within_tolerance[[1]] <- TRUE
  wrote <- write_study_coef_audit(df, folder = "demo", doi = "10.9999/demo", registry_root = tmp)
  expect_true(file.exists(wrote$paths$csv))
  expect_true(file.exists(wrote$paths$json))
  meta <- jsonlite::fromJSON(wrote$paths$json)
  expect_equal(meta$max_rows, AUDIT_COEF_MAX_ROWS)
  expect_equal(meta$max_bytes, AUDIT_COEF_MAX_BYTES)
  expect_false(isTRUE(meta$truncated))
})

test_that("color legend includes grey for added analyses", {
  html <- display_color_legend_html()
  expect_match(html, "#6c757d")
  expect_match(html, "Grey: an added analysis that is not in the published table.")
})
