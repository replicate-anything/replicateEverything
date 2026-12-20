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
  expect_match(conditionMessage(bad), "Expected 5 models")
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
  writeLines(
    "claim_id,value_published\nt1_a,1.23\n",
    file.path(tmp, "truth", "tab_1.csv")
  )
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/truth-demo",
      "steps:",
      "- id: tab_1",
      "  type: table",
      "  truth: truth/tab_1.csv",
      "- id: tab_2",
      "  type: table"
    ),
    file.path(tmp, "replication.yml")
  )
  expect_true(nzchar(resolve_step_truth_path(tmp, "tab_1")))
  expect_true(file.exists(resolve_step_truth_path(tmp, "tab_1")))
  expect_identical(resolve_step_truth_path(tmp, "tab_2"), "")
  truth <- load_step_truth(tmp, "tab_1")
  expect_equal(as.numeric(truth$value_published), 1.23)
  expect_identical(truth_expected_column(truth, "published"), "value_published")
  expect_identical(truth_expected_column(truth, "corrected"), "value_published")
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
