test_that("installed-layout loader expr is library(), not load_all", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "R"))
  writeLines("Package: replicateEverything", file.path(tmp, "DESCRIPTION"))
  writeLines("lazy-load", file.path(tmp, "R", "replicateEverything.rdb"))
  expr <- replicateEverything:::printed_code_loader_expr(tmp)
  expect_equal(expr, "library(replicateEverything)")
  expect_false(grepl("load_all", expr, fixed = TRUE))
})

test_that("source-tree loader expr uses load_all when sources exist", {
  skip_if_not_installed("pkgload")
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "R"))
  writeLines("Package: replicateEverything", file.path(tmp, "DESCRIPTION"))
  writeLines("dummy <- 1", file.path(tmp, "R", "dummy.R"))
  expr <- replicateEverything:::printed_code_loader_expr(tmp)
  expect_match(expr, "pkgload::load_all", fixed = TRUE)
  expect_false(identical(expr, "library(replicateEverything)"))
})

test_that("rda recipe returns the stored object", {
  expr <- replicateEverything:::suggest_data_load_expr("data/wave.rda")
  expect_match(expr, "load\\(", fixed = FALSE)
  expect_false(identical(expr, 'load("data/wave.rda")'))
  expect_match(expr, "env\\[\\[nms", fixed = FALSE)
})

test_that("multi-file recipe names inputs and matches formals", {
  rep <- list(
    id = "tab_2",
    data = c("data/table_wgm.csv", "data/vacc_cov.csv")
  )
  lines <- c(
    "make_tab_2 <- function(data) data$table_wgm"
  )
  recipe <- replicateEverything:::yaml_implied_call_lines(rep, lines)
  expect_true(any(grepl("table_wgm = utils::read.csv", recipe, fixed = TRUE)))
  expect_true(any(grepl("vacc_cov = utils::read.csv", recipe, fixed = TRUE)))
  expect_true(any(grepl("make_tab_2\\(data\\)", recipe)))
})

test_that("multi-file recipe calls matching formal names", {
  rep <- list(
    id = "prep_data_tab_2",
    data = c("data/wave2_survey.rda", "data/vignette_labels.rda")
  )
  lines <- c(
    "prep_data_tab_2 <- function(wave2_survey = NULL, vignette_labels = NULL) wave2_survey",
    "make_prep_data_tab_2 <- prep_data_tab_2"
  )
  recipe <- replicateEverything:::yaml_implied_call_lines(rep, lines)
  expect_true(any(grepl(
    "make_prep_data_tab_2\\(wave2_survey = data\\$wave2_survey, vignette_labels = data\\$vignette_labels\\)",
    recipe
  )))
})

test_that("multi-file recipe falls back to positional inputs", {
  rep <- list(
    id = "tab_2",
    data = c("data/wave2_survey.rda", "data/vignette_labels.rda")
  )
  lines <- "make_tab_2 <- function(survey, labels) survey"
  recipe <- replicateEverything:::yaml_implied_call_lines(rep, lines)
  expect_true(any(grepl("make_tab_2\\(data\\[\\[1\\]\\], data\\[\\[2\\]\\]\\)", recipe)))
})

test_that("get_code includes a format child script", {
  with_fixture_opts({
    withr::with_options(
      list(replicateEverything.quiet_get_code = TRUE),
      code <- get_code(fixture_doi(), "fig_1", mode = "definitions")
    )
    expect_true(length(code) > 0L)
  })

  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "code"))
  dir.create(file.path(tmp, "data"))
  dir.create(file.path(tmp, "R"))
  writeLines("x\n1", file.path(tmp, "data", "example.csv"))
  writeLines(
    "make_fig_1 <- function(data) data",
    file.path(tmp, "code", "fig_1.R")
  )
  writeLines(
    "format_fig_1 <- function(object) object",
    file.path(tmp, "R", "format_outputs.R")
  )
  writeLines(
    paste(
      "paper:",
      "  study_handle: format-child-demo",
      "  title: Format child",
      "  author: Demo, Test",
      "steps:",
      "  - id: fig_1",
      "    type: figure",
      "    data: data/example.csv",
      "    code: code/fig_1.R",
      "    format: format_fig_1",
      "  - id: fig_1_format",
      "    type: format",
      "    parent: fig_1",
      "    code: R/format_outputs.R",
      sep = "\n"
    ),
    file.path(tmp, "replication.yml")
  )
  withr::with_dir(tmp, {
    withr::with_options(
      list(replicateEverything.quiet_get_code = TRUE),
      run <- get_code("local", "fig_1", mode = "run")
    )
    expect_true(any(grepl("format_fig_1 <- function", run, fixed = TRUE)))
    expect_true(any(grepl("make_fig_1\\(data\\) \\|> format_fig_1\\(\\)", run)))
  })
})

test_that("fixture printed R code evaluates from the study root", {
  with_fixture_opts({
    study <- file.path(
      getOption("replicateEverything.study_folders_root"),
      "rep-10.9999-example"
    )
    skip_if_not(dir.exists(study), "fixture study repo missing")
    withr::with_dir(study, {
      withr::with_options(
        list(replicateEverything.quiet_get_code = TRUE),
        code <- get_code("local", "tab_1", mode = "run")
      )
      out <- eval(parse(text = paste(code, collapse = "\n")), envir = new.env(parent = globalenv()))
      expect_false(is.null(out))
    })
  })
})

test_that("check_printed_code passes the R fixture and records Stata paths", {
  with_fixture_opts({
    study <- file.path(
      getOption("replicateEverything.study_folders_root"),
      "rep-10.9999-example"
    )
    skip_if_not(dir.exists(study), "fixture study repo missing")
    meta <- yaml::read_yaml(file.path(study, "replication.yml"))
    rows <- replicateEverything:::check_printed_code(study, meta)
    expect_true(all(rows$passed))
    expect_true(any(rows$check == "printed_tab_1"))
  })

  stata_root <- fixture_stata_study_root()
  skip_if_not(dir.exists(stata_root), "stata fixture missing")
  stata_meta <- yaml::read_yaml(file.path(stata_root, "replication.yml"))
  stata_rows <- replicateEverything:::check_printed_code(stata_root, stata_meta)
  expect_true(any(stata_rows$check == "printed_tab_1"))
  expect_true(all(stata_rows$passed[stata_rows$check == "printed_tab_1"]))
})

test_that("inherited data paths rewrite to the base study", {
  tmp <- withr::local_tempdir()
  base <- file.path(tmp, "base")
  ext <- file.path(tmp, "ext")
  dir.create(file.path(base, "data"), recursive = TRUE)
  dir.create(ext)
  writeLines("x", file.path(base, "data", "repdata.dta"))
  meta <- list(.extends_context = list(local_root = base))
  rewritten <- replicateEverything:::rewrite_declared_paths_for_print(
    "data/repdata.dta",
    ext,
    meta
  )
  expect_equal(rewritten, "../base/data/repdata.dta")
})

test_that("nested source resolves a study-root helper path", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "code"))
  writeLines("paper:\n  study_handle: src-demo\nsteps: []\n", file.path(tmp, "replication.yml"))
  writeLines("helper_flag <- TRUE", file.path(tmp, "code", "helpers.R"))
  script <- file.path(tmp, "code", "tab_1.R")
  writeLines(
    c('source("code/helpers.R")', "make_tab_1 <- function() helper_flag"),
    script
  )
  env <- new.env(parent = globalenv())
  replicateEverything:::source_replication_functions(script, env)
  expect_true(exists("make_tab_1", envir = env, inherits = FALSE))
})
