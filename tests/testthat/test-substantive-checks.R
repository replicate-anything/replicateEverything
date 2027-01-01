test_that("check_glm_table_benchmark accepts matching glm list", {
  df <- data.frame(
    x = rep(c(-1, 1), each = 50),
    y = c(rep(0, 40), rep(1, 10), rep(1, 40), rep(0, 10))
  )
  m <- glm(y ~ x, data = df, family = binomial())
  spec <- list(
    terms = "x",
    coef = unname(coef(m)["x"]),
    se = sqrt(unname(vcov(m)["x", "x"])),
    nobs = stats::nobs(m)
  )
  expect_true(check_glm_table_benchmark(list(m), spec, tolerance = 1e-6))
})

test_that("check_glm_table_benchmark rejects coefficient mismatch", {
  df <- data.frame(x = rep(c(-1, 1), each = 50), y = rbinom(100, 1, 0.5))
  m <- glm(y ~ x, data = df, family = binomial())
  spec <- list(
    terms = "x",
    coef = unname(coef(m)["x"]) + 1,
    se = sqrt(unname(vcov(m)["x", "x"])),
    nobs = stats::nobs(m)
  )
  expect_error(
    check_glm_table_benchmark(list(m), spec, tolerance = 0.001),
    "Published benchmark check failed"
  )
})

test_that("load_substantive_check_fn injects glm benchmark helper", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-10.1017-S0003055403000534"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "F&L study repo missing")
  skip_if_not(
    file.exists(file.path(study_root, "tests/substantive/tab_1.R")),
    "substantive check missing"
  )

  fn <- load_substantive_check_fn(study_root, "tab_1")
  expect_true(is.function(fn))
  df <- data.frame(
    x = rep(c(-1, 1), each = 50),
    y = c(rep(0, 40), rep(1, 10), rep(1, 40), rep(0, 10))
  )
  m <- glm(y ~ x, data = df, family = binomial())
  bad <- tryCatch(
    fn(list(m)),
    error = function(e) e
  )
  expect_s3_class(bad, "error")
  expect_no_match(conditionMessage(bad), "could not find function")
  expect_true(
    grepl("Expected 5 models", conditionMessage(bad), fixed = TRUE) ||
      grepl("length(object) == 5L", conditionMessage(bad), fixed = TRUE)
  )
})

test_that("run_substantive_check loads study check script", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-10.1017-S0003055403000534"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "F&L study repo missing")
  skip_if_not(
    file.exists(file.path(study_root, "tests/substantive/tab_1.R")),
    "substantive check missing"
  )

  df <- data.frame(
    x = rep(c(-1, 1), each = 50),
    y = c(rep(0, 40), rep(1, 10), rep(1, 40), rep(0, 10))
  )
  m <- glm(y ~ x, data = df, family = binomial())
  bad <- run_substantive_check(
    list(m),
    doi = "10.1017/S0003055403000534",
    what = "tab_1",
    study_root = study_root
  )
  expect_true(bad$checked)
  expect_false(bad$ok)
})

test_that("check_replication reports substantive check coverage", {
  with_fixture_opts({
    study_dir <- file.path(
      getOption("replicateEverything.study_folders_root"),
      "rep-10.9999-example"
    )
    skip_if_not(dir.exists(study_dir), "fixture study repo missing")
    result <- check_replication(
      study_dir,
      full_replication = FALSE,
      registry_root = getOption("replicateEverything.registry_root")
    )
    substantive <- result$checks[grepl("^substantive_", result$checks$check), , drop = FALSE]
    expect_gt(nrow(substantive), 0L)
    expect_true(all(substantive$passed))
    expect_true(any(grepl("Recommended: tests/substantive/", substantive$message)))
  })
})

test_that("resolve_step_truth_path finds truth CSV and yaml pointer", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "truth"), recursive = TRUE)
  dir.create(file.path(tmp, "claims"), recursive = TRUE)
  dir.create(file.path(tmp, "ground_truth"), recursive = TRUE)
  writeLines(
    "claim_id,value_published\nt1_a,1.23\n",
    file.path(tmp, "truth", "tab_1.csv")
  )
  writeLines(
    "claim_id,value_published\nt3_a,9.99\n",
    file.path(tmp, "claims", "tab_3.csv")
  )
  writeLines(
    "claim_id,value_published\nt4_a,0.01\n",
    file.path(tmp, "ground_truth", "tab_4.csv")
  )
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/truth-demo",
      "steps:",
      "- id: tab_1",
      "  type: table",
      "- id: tab_2",
      "  type: table",
      "- id: tab_3",
      "  type: table",
      "  truth: claims/tab_3.csv",
      "- id: tab_4",
      "  type: table",
      "- id: tab_5",
      "  type: table",
      "  truth: missing/tab_5.csv",
      "- id: tab_6",
      "  type: table",
      "  truth: ground_truth/tab_4.csv"
    ),
    file.path(tmp, "replication.yml")
  )
  expect_true(file.exists(resolve_step_truth_path(tmp, "tab_1")))
  expect_identical(resolve_step_truth_path(tmp, "tab_2"), "")
  expect_true(grepl("claims/tab_3.csv$", resolve_step_truth_path(tmp, "tab_3")))
  expect_identical(resolve_step_truth_path(tmp, "tab_4"), "")
  expect_identical(resolve_step_truth_path(tmp, "tab_5"), "")
  expect_true(grepl("ground_truth/tab_4.csv$", resolve_step_truth_path(tmp, "tab_6")))
  truth <- load_step_truth(tmp, "tab_1")
  expect_equal(as.numeric(truth$value_published), 1.23)
  expect_identical(truth_expected_column(truth), "value_published")
  expect_identical(truth_expected_column(truth, "published"), "value_published")
  expect_identical(truth_expected_column(truth, "corrected"), "value_published")
})

test_that("claim_matches reports printed digits and optional zero tolerance", {
  expect_true(claim_printed_match(1.204, 1.20, digits = 2))
  expect_false(claim_printed_match(1.206, 1.20, digits = 2))
  expect_true(claim_within_tolerance(1.206, 1.20, tolerance = 0.01))
  expect_true(claim_within_tolerance(3.54, 3.50, tolerance = 0.04))
  expect_true(claim_matches(3.53, 3.50, digits = 2, tolerance = 0.04))
  expect_true(claim_matches(1.206, 1.20, digits = 2, tolerance = 0.005))
  expect_false(claim_matches(101, 100, digits = 0, tolerance = 0))
  withr::local_options(replicateEverything.zero_tolerance = TRUE)
  expect_false(claim_matches(3.53, 3.50, digits = 2, tolerance = 0.04))
  expect_true(claim_matches(3.504, 3.50, digits = 2, tolerance = 0.04))
})

test_that("compare_truth_claims uses published values and per-claim tolerance", {
  truth <- data.frame(
    claim_id = c("a", "b"),
    value_published = c(1.23, 4),
    digits = c(2, 0),
    tolerance = c(0.01, 0),
    stringsAsFactors = FALSE
  )
  expect_true(compare_truth_claims(truth, c(1.234, 4)))
  expect_error(compare_truth_claims(truth, c(1.30, 4)), "check failed")
})

test_that("rep-template truth table and substantive check smoke", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-template"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "rep-template missing")
  skip_if_not(
    file.exists(file.path(study_root, "truth", "tab_1.csv")),
    "template truth CSV missing"
  )
  skip_if_not(
    file.exists(file.path(study_root, "tests/substantive/tab_1.R")),
    "template substantive check missing"
  )
  path <- resolve_step_truth_path(study_root, "tab_1")
  expect_true(grepl("truth/tab_1.csv$", path))
  truth <- load_step_truth(study_root, "tab_1")
  expect_true(all(c("claim_id", "value_published", "source") %in% names(truth)))
  expect_false("value_corrected" %in% names(truth))
  skip_if_not_installed("estimatr")
  data_path <- file.path(study_root, "data", "data.csv")
  skip_if_not(file.exists(data_path), "template data missing")
  dat <- utils::read.csv(data_path, stringsAsFactors = FALSE)
  fit <- estimatr::lm_robust(Y ~ X, data = dat)
  ok <- run_substantive_check(
    fit,
    doi = "rep-template",
    what = "tab_1",
    study_root = study_root
  )
  expect_true(ok$checked)
  expect_true(ok$ok, info = ok$message)
})

test_that("missing display checks fail closed unless yaml skips", {
  tmp <- tempfile("sub-fail-closed-")
  dir.create(file.path(tmp, "tests", "substantive"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  yaml::write_yaml(
    list(
      paper = list(title = "Fail closed", materials = "folder"),
      steps = list(
        list(id = "tab_1", type = "table", code = "code/tab_1.R"),
        list(id = "prep_data", type = "transform", code = "code/prep.R")
      )
    ),
    file.path(tmp, "replication.yml")
  )
  miss <- run_substantive_check(list(), doi = "local", what = "tab_1", study_root = tmp)
  expect_true(miss$checked)
  expect_false(miss$ok)
  expect_match(miss$message, "Missing substantive check")

  prep <- run_substantive_check(list(), doi = "local", what = "prep_data", study_root = tmp)
  expect_false(prep$checked)

  yaml::write_yaml(
    list(
      paper = list(title = "Fail closed", materials = "folder"),
      steps = list(
        list(
          id = "tab_1",
          type = "table",
          code = "code/tab_1.R",
          substantive_check = "skip"
        )
      )
    ),
    file.path(tmp, "replication.yml")
  )
  skipped <- run_substantive_check(list(), doi = "local", what = "tab_1", study_root = tmp)
  expect_false(skipped$checked)
})

test_that("Coppock ground_truth layout keeps missing figure checks unchecked", {
  tmp <- tempfile("sub-coppock-")
  dir.create(file.path(tmp, "tests", "substantive"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  writeLines("# adapter marker", file.path(tmp, "tests", "substantive", "ground_truth.R"))
  yaml::write_yaml(
    list(
      paper = list(title = "Coppock adapter", materials = "folder"),
      steps = list(list(id = "fig_1", type = "figure", code = "code/fig_1.R"))
    ),
    file.path(tmp, "replication.yml")
  )
  miss <- run_substantive_check(list(), doi = "local", what = "fig_1", study_root = tmp)
  expect_false(miss$checked)
  expect_true(coppock_substantive_layout(tmp))
})

test_that("invoke_substantive_check_fn honors Coppock truth= formal", {
  seen <- new.env(parent = emptyenv())
  seen$truth <- NULL
  fn <- function(object, truth = c("corrected", "published")) {
    truth <- match.arg(truth)
    seen$truth <- truth
    invisible(TRUE)
  }
  invoke_substantive_check_fn(fn, list())
  expect_identical(seen$truth, "corrected")
  invoke_substantive_check_fn(fn, list(), truth = "published")
  expect_identical(seen$truth, "published")

  plain <- function(object) invisible(TRUE)
  expect_true(isTRUE(invoke_substantive_check_fn(plain, list(), truth = "published")))
})

test_that("Coppock-style substantive script runs with one-arg package call", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "coppock_etal_2017"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "coppock_etal_2017 missing")
  skip_if_not(
    file.exists(file.path(study_root, "tests/substantive/tab_1.R")),
    "Coppock substantive check missing"
  )
  skip_if_not(requireNamespace("tibble", quietly = TRUE), "tibble missing")
  skip_if_not(requireNamespace("purrr", quietly = TRUE), "purrr missing")
  skip_if_not(requireNamespace("stringr", quietly = TRUE), "stringr missing")

  fake <- data.frame(
    did_not_respond = c(264, 272, 536),
    invited = c(50, 50, 100),
    n_initial = c(995, 985, 1980),
    responded = c(731, 713, 1444),
    responded_to_invitation = c(39, 33, 72)
  )
  ok <- run_substantive_check(
    fake,
    doi = "10.1017/pan.2016.6",
    what = "tab_1",
    study_root = study_root
  )
  expect_true(ok$checked)
  expect_true(ok$ok)

  pub <- run_substantive_check(
    fake,
    doi = "10.1017/pan.2016.6",
    what = "tab_1",
    study_root = study_root,
    truth = "published"
  )
  expect_true(pub$checked)
  expect_true(pub$ok)
})

test_that("load_substantive_check_fn sources default substantive helpers", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "tests", "substantive"), recursive = TRUE)
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/helpers-demo",
      "steps:",
      "- id: tab_1",
      "  type: table"
    ),
    file.path(tmp, "replication.yml")
  )
  writeLines(
    c(
      "helper_answer <- function() 42L",
      "golden_csv <- function(id) data.frame(id = id, stringsAsFactors = FALSE)"
    ),
    file.path(tmp, "tests", "substantive", "helpers.R")
  )
  writeLines(
    c(
      "substantive_check_tab_1 <- function(object) {",
      "  stopifnot(identical(helper_answer(), 42L))",
      "  stopifnot(identical(golden_csv('tab_1')$id, 'tab_1'))",
      "  invisible(TRUE)",
      "}"
    ),
    file.path(tmp, "tests", "substantive", "tab_1.R")
  )
  fn <- load_substantive_check_fn(tmp, "tab_1")
  expect_true(isTRUE(fn(list())))
})

test_that("load_substantive_check_fn sources yaml helpers pointer", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "R"), recursive = TRUE)
  dir.create(file.path(tmp, "tests", "substantive"), recursive = TRUE)
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/yaml-helpers",
      "helpers:",
      "- R/check_helpers.R",
      "steps:",
      "- id: tab_1",
      "  type: table"
    ),
    file.path(tmp, "replication.yml")
  )
  writeLines(
    "yaml_helper_flag <- function() TRUE",
    file.path(tmp, "R", "check_helpers.R")
  )
  writeLines(
    c(
      "substantive_check_tab_1 <- function(object) {",
      "  stopifnot(isTRUE(yaml_helper_flag()))",
      "  invisible(TRUE)",
      "}"
    ),
    file.path(tmp, "tests", "substantive", "tab_1.R")
  )
  fn <- load_substantive_check_fn(tmp, "tab_1")
  expect_true(isTRUE(fn(list())))
})

test_that("Pedersen substantive helpers resolve compare_keyed and golden_csv", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-10.1073-pnas.2618942123"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "PNAS study repo missing")
  skip_if_not(
    file.exists(file.path(study_root, "tests/substantive/fig_1.R")),
    "PNAS substantive check missing"
  )
  skip_if_not_installed("tidyverse")
  skip_if_not_installed("fixest")
  fn <- load_substantive_check_fn(study_root, "fig_1")
  env <- environment(fn)
  expect_true(is.function(fn))
  expect_true(exists("compare_keyed", envir = env, inherits = TRUE))
  expect_true(exists("golden_csv", envir = env, inherits = TRUE))
  expect_true(is.function(get("golden_csv", envir = env, inherits = TRUE)))
})
