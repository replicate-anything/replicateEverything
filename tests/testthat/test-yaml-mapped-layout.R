test_that("detect_study_kind prefers root replication.yml over DESCRIPTION", {
  tmp <- withr::local_tempdir()
  writeLines("Package: demoStudy", file.path(tmp, "DESCRIPTION"))
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/yaml-map",
      "steps:",
      "  - id: tab_1",
      "    type: table",
      "    code: R/tab_1.R"
    ),
    file.path(tmp, "replication.yml")
  )
  expect_equal(replicateEverything:::detect_study_kind_from_root(tmp), "folder")
})

test_that("is_package_replication is false when yaml code values are file paths", {
  meta <- list(
    paper = list(package = "demoStudy"),
    steps = list(list(id = "tab_1", code = "R/tab_1.R"))
  )
  expect_false(replicateEverything:::is_package_replication(meta))
})

test_that("is_package_replication stays true for legacy function-name package yaml", {
  meta <- list(
    paper = list(package = "demoStudy"),
    steps = list(list(id = "tab_1", code = "make_table_1"))
  )
  expect_true(replicateEverything:::is_package_replication(meta))
})

test_that("source_replication_functions evaluates make_* aliases", {
  tmp <- withr::local_tempdir()
  script <- file.path(tmp, "fig_1.R")
  writeLines(
    c(
      "make_figure_1 <- function(data) data",
      "make_fig_1 <- make_figure_1"
    ),
    script
  )
  env <- new.env(parent = globalenv())
  replicateEverything:::source_replication_functions(script, env)
  expect_true(exists("make_fig_1", envir = env, inherits = FALSE))
})

test_that("read_data_path loads a yaml-named rda file", {
  tmp <- withr::local_tempdir()
  path <- file.path(tmp, "tiny.rda")
  tiny_tbl <- data.frame(x = 1:3)
  save(tiny_tbl, file = path)
  got <- replicateEverything:::read_data_path(path, "rda")
  expect_equal(got$x, 1:3)
})

test_that("call_analysis_function passes named formals from yaml-loaded objects", {
  fn <- function(survey, labels) paste(nrow(survey), nrow(labels))
  data <- list(
    survey = data.frame(a = 1:2),
    labels = data.frame(b = 1:4)
  )
  expect_equal(
    replicateEverything:::call_analysis_function(fn, data),
    "2 4"
  )
})
