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

test_that("DESCRIPTION-only trees are not a study execution mode", {
  tmp <- withr::local_tempdir()
  writeLines("Package: demoStudy", file.path(tmp, "DESCRIPTION"))
  dir.create(file.path(tmp, "R"))
  expect_error(
    replicateEverything:::detect_study_kind_from_root(tmp),
    "DESCRIPTION"
  )
})

test_that("yaml-mapped file code paths stay on the YAML runner", {
  meta <- list(
    paper = list(package = "demoStudy"),
    steps = list(list(id = "tab_1", type = "table", code = "R/tab_1.R"))
  )
  expect_true(replicateEverything:::yaml_meta_uses_file_code_paths(meta))
  expect_equal(replicateEverything:::replication_kind(meta), "registry")
  steps <- replicateEverything:::normalize_study_steps(meta)
  expect_equal(steps[[1]]$code, "R/tab_1.R")
})

test_that("bare function-name code: is rejected", {
  meta <- list(
    paper = list(package = "demoStudy"),
    steps = list(list(id = "tab_1", type = "table", code = "make_table_1"))
  )
  expect_false(replicateEverything:::yaml_meta_uses_file_code_paths(meta))
  expect_error(
    replicateEverything:::normalize_study_steps(meta),
    "bare function name"
  )
})

test_that("missing code: is not rewritten to a bare function name", {
  meta <- list(
    steps = list(list(id = "tab_1_format", type = "format", parent = "tab_1"))
  )
  steps <- replicateEverything:::normalize_study_steps(meta)
  expect_equal(steps[[1]]$id, "tab_1_format")
  expect_true(is.null(steps[[1]]$code) || !nzchar(as.character(steps[[1]]$code[[1]] %|na|% "")))
})

test_that("PLOS ONE yaml-mapped study uses file code paths", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-10.1371-journal.pone.0278337"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "PLOS ONE study repo missing")
  meta <- yaml::read_yaml(file.path(study_root, "replication.yml"))
  expect_equal(replicateEverything:::detect_study_kind_from_root(study_root), "folder")
  expect_true(replicateEverything:::yaml_meta_uses_file_code_paths(meta))
  expect_silent(replicateEverything:::normalize_study_steps(meta))
})

test_that("package-shaped fixture runs from YAML files without installing the study", {
  study <- withr::local_tempdir("pkg-shaped-")
  dir.create(file.path(study, "R"))
  dir.create(file.path(study, "inst"))
  writeLines(
    c(
      "Package: demoPkgShaped",
      "Title: Demo",
      "Version: 0.0.1",
      "Description: Fixture",
      "License: MIT"
    ),
    file.path(study, "DESCRIPTION")
  )
  writeLines(
    c(
      "make_tab_1 <- function() {",
      "  data.frame(x = 1, y = 2)",
      "}"
    ),
    file.path(study, "R", "tab_1.R")
  )
  writeLines(
    c(
      "paper:",
      "  study_handle: pkg-shaped-demo",
      "  title: Package-shaped YAML study",
      "  year: '2026'",
      "  authors: Test",
      "  source_repository: unpublished local files",
      "repo: example/pkg-shaped-demo",
      "steps:",
      "  - id: tab_1",
      "    type: table",
      "    engine: r",
      "    code: R/tab_1.R",
      "    outputs:",
      "      - outputs/tab_1.html"
    ),
    file.path(study, "inst", "replication.yml")
  )

  expect_false(requireNamespace("demoPkgShaped", quietly = TRUE))
  expect_equal(replicateEverything:::detect_study_kind_from_root(study), "folder")

  withr::with_dir(study, {
    reps <- list_replications("local")
    ids <- vapply(reps, function(r) as.character(r$id[[1]] %|na|% r$id), character(1))
    expect_true("tab_1" %in% ids)
    code <- get_code("local", "tab_1")
    expect_true(any(grepl("make_tab_1", code, fixed = TRUE)))
    result <- run_replication("local", "tab_1")
    expect_equal(result$x, 1)
  })
  expect_false(requireNamespace("demoPkgShaped", quietly = TRUE))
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

test_that("named .rda inputs still run on the YAML path", {
  study <- withr::local_tempdir("rda-inputs-")
  dir.create(file.path(study, "code"))
  dir.create(file.path(study, "data"))
  tiny_tbl <- data.frame(x = 1:3)
  save(tiny_tbl, file = file.path(study, "data", "tiny.rda"))
  writeLines(
    c(
      "paper:",
      "  study_handle: rda-inputs-demo",
      "  title: Named rda inputs",
      "  year: '2026'",
      "  authors: Test",
      "  source_repository: unpublished local files",
      "steps:",
      "  - id: tab_1",
      "    type: table",
      "    engine: r",
      "    inputs:",
      "      - data/tiny.rda",
      "    code: code/tab_1.R",
      "    outputs:",
      "      - outputs/tab_1.html"
    ),
    file.path(study, "replication.yml")
  )
  writeLines(
    c(
      "make_tab_1 <- function(data) {",
      "  nrow(data)",
      "}"
    ),
    file.path(study, "code", "tab_1.R")
  )
  withr::with_dir(study, {
    got <- run_replication("local", "tab_1")
    expect_equal(got, 3L)
  })
})
