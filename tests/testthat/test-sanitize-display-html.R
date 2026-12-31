test_that("sanitize_display_html strips scripts and event handlers", {
  raw <- paste0(
    "<table><tr><td onclick=\"alert(1)\">1</td></tr></table>",
    "<script>alert('xss')</script>",
    "<iframe src=\"https://evil.example\"></iframe>"
  )
  out <- sanitize_display_html(raw)
  expect_match(out, "<table>")
  expect_false(grepl("<script", out, ignore.case = TRUE))
  expect_false(grepl("<iframe", out, ignore.case = TRUE))
  expect_false(grepl("onclick", out, ignore.case = TRUE))
  expect_false(grepl("alert", out, ignore.case = TRUE))
})

test_that("full HTML documents keep the table after sanitize", {
  raw <- paste0(
    "<!DOCTYPE html><html><head>",
    "<meta charset=\"UTF-8\">",
    "<link rel=\"stylesheet\" href=\"tinytable.css\">",
    "<style>td{color:black}</style>",
    "<script>void 0</script></head><body>",
    "<table><tr><td>1.23</td></tr></table>",
    "</body></html>"
  )
  out <- sanitize_display_html(raw)
  expect_match(out, "<table>")
  expect_match(out, "1.23")
  expect_false(grepl("<script", out, ignore.case = TRUE))
  expect_false(grepl("<style", out, ignore.case = TRUE))
  expect_false(grepl("<meta", out, ignore.case = TRUE))
  expect_false(grepl("<link", out, ignore.case = TRUE))
})

test_that("sanitize_display_html keeps esttab table normalization", {
  raw <- "<table><tr><td>$\\checkmark$</td></tr></table>"
  out <- sanitize_display_html(raw)
  expect_match(out, "\u2713")
  expect_match(out, "<table>")
})

test_that("sanitize_display_html strips javascript URLs", {
  raw <- "<a href=\"javascript:alert(1)\">x</a>"
  out <- sanitize_display_html(raw)
  expect_false(grepl("javascript:", out, ignore.case = TRUE))
  expect_match(out, ">x</a>")
})

test_that("sanitize_display_html keeps legitimate table HTML", {
  raw <- paste0(
    "<table class=\"table\" style=\"width:100%\">",
    "<thead><tr><th colspan=\"2\">Estimate</th></tr></thead>",
    "<tbody><tr><td align=\"right\">1.23</td><td>0.04</td></tr></tbody>",
    "</table>"
  )
  out <- sanitize_display_html(raw)
  expect_match(out, "<table")
  expect_match(out, "colspan=\"2\"")
  expect_match(out, "1.23")
  expect_match(out, "Estimate")
  expect_match(out, "class=\"table\"")
})

test_that("sanitize_display_html drops nested and encoded script payloads", {
  raw <- paste0(
    "<table><tr><td>ok</td></tr></table>",
    "<scr<script>ipt>alert(1)</script>",
    "<img src=x onerror=\"alert(1)\">",
    "<a href=\"jav&#x09;ascript:alert(1)\">y</a>"
  )
  out <- sanitize_display_html(raw)
  expect_match(out, "ok")
  expect_false(grepl("<script", out, ignore.case = TRUE))
  expect_false(grepl("onerror", out, ignore.case = TRUE))
  expect_false(grepl("<img", out, ignore.case = TRUE))
  expect_false(grepl("javascript:", out, ignore.case = TRUE))
})

test_that("resolve_display_value sanitizes artifact HTML strings", {
  raw <- "<table><tr><td onclick=\"alert(1)\">1</td></tr></table><script>x</script>"
  out <- resolve_display_value(
    doi = "local",
    what = "tab_1",
    result = raw
  )
  expect_match(out, "<table>")
  expect_false(grepl("<script", out, ignore.case = TRUE))
  expect_false(grepl("onclick", out, ignore.case = TRUE))
})

test_that("both Shiny apps sanitize artifact HTML", {
  pkg_app <- file.path(testthat::test_path(".."), "..", "inst", "shiny", "app.R")
  root_app <- file.path(testthat::test_path(".."), "..", "..", "app.R")
  skip_if_not(file.exists(pkg_app) && file.exists(root_app), "Shiny app sources missing")
  pkg_txt <- paste(readLines(pkg_app, warn = FALSE), collapse = "\n")
  root_txt <- paste(readLines(root_app, warn = FALSE), collapse = "\n")
  expect_true(grepl("sanitize_display_html", pkg_txt, fixed = TRUE))
  expect_true(grepl("sanitize_display_html", root_txt, fixed = TRUE))
})

test_that("both Shiny apps pad Display table cells", {
  pkg_app <- file.path(testthat::test_path(".."), "..", "inst", "shiny", "app.R")
  root_app <- file.path(testthat::test_path(".."), "..", "..", "app.R")
  skip_if_not(file.exists(pkg_app) && file.exists(root_app), "Shiny app sources missing")
  pkg_txt <- paste(readLines(pkg_app, warn = FALSE), collapse = "\n")
  root_txt <- paste(readLines(root_app, warn = FALSE), collapse = "\n")
  pad_rule <- ".replication-table th, .replication-table td { display: table-cell; vertical-align: top; padding: 0.3rem 0.65rem; }"
  expect_true(grepl(pad_rule, pkg_txt, fixed = TRUE))
  expect_true(grepl(pad_rule, root_txt, fixed = TRUE))
})
