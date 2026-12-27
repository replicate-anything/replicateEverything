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
