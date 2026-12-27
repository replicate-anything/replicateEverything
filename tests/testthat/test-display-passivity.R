write_sentinel_study <- function(study) {
  dir.create(file.path(study, "code"), showWarnings = FALSE)
  dir.create(file.path(study, "outputs"), showWarnings = FALSE)
  sentinel_make <- file.path(study, "make_sentinel.txt")
  sentinel_fmt <- file.path(study, "format_sentinel.txt")
  writeLines(
    c(
      "paper:",
      "  study_handle: display-passivity",
      "  title: Display passivity",
      "  year: '2026'",
      "  authors: Test",
      "  source_repository: unpublished local files",
      "steps:",
      "  - id: tab_1",
      "    type: table",
      "    engine: r",
      "    code: code/tab_1.R",
      "    format: format_tab_1",
      "    outputs:",
      "      - outputs/tab_1.html",
      "  - id: tab_1_format",
      "    type: format",
      "    parent: tab_1",
      "    code: code/tab_1.R"
    ),
    file.path(study, "replication.yml")
  )
  writeLines(
    c(
      sprintf("writeLines('make', '%s')", gsub("\\\\", "/", sentinel_make)),
      "make_tab_1 <- function() data.frame(x = 1)",
      "format_tab_1 <- function(object) {",
      sprintf("  writeLines('format', '%s')", gsub("\\\\", "/", sentinel_fmt)),
      "  '<table><tr><td>1</td></tr></table>'",
      "}"
    ),
    file.path(study, "code", "tab_1.R")
  )
  writeLines(
    "<table><tr><td>artifact</td></tr></table>",
    file.path(study, "outputs", "tab_1.html")
  )
  list(make = sentinel_make, format = sentinel_fmt)
}

test_that("Display, Code, and list do not source study formatters or execute study code", {
  study <- withr::local_tempdir("display-passive-")
  sentinels <- write_sentinel_study(study)
  withr::with_dir(study, {
    reps <- list_replications("local")
    expect_true(length(reps) >= 1L)
    code <- get_code("local", "tab_1")
    expect_true(any(grepl("make_tab_1", code, fixed = TRUE)))
    html <- paste(readLines(file.path(study, "outputs", "tab_1.html"), warn = FALSE), collapse = "\n")
    shown <- replicateEverything:::resolve_replication_display(
      "local",
      "tab_1",
      html,
      source = "artifact"
    )
    expect_true(isTRUE(shown$ok))
    missing <- replicateEverything:::resolve_replication_display(
      "local",
      "tab_1",
      data.frame(x = 1),
      source = "artifact"
    )
    expect_false(isTRUE(missing$ok))
    expect_true(isTRUE(missing$missing) || is.null(missing$value))
  })
  expect_false(file.exists(sentinels$make))
  expect_false(file.exists(sentinels$format))
})

test_that("passive Display fails closed when the artifact is missing", {
  study <- withr::local_tempdir("display-missing-")
  sentinels <- write_sentinel_study(study)
  unlink(file.path(study, "outputs", "tab_1.html"))
  withr::with_dir(study, {
    shown <- replicateEverything:::resolve_display_value(
      "local",
      "tab_1",
      data.frame(x = 1),
      passive = TRUE
    )
    expect_null(shown)
  })
  expect_false(file.exists(sentinels$make))
  expect_false(file.exists(sentinels$format))
})
