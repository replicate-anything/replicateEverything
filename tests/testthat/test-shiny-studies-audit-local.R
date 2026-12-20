test_that("shiny_study_audit_status derives pass / ground truth / runtime", {
  empty <- shiny_study_audit_status(NULL)
  expect_false(isTRUE(empty$audited))
  expect_true(is.na(empty$passed))
  expect_true(is.na(empty$ground_truth))
  expect_identical(empty$runtime_label, "")

  jobs <- data.frame(
    doi = rep("10.9999/example", 3),
    success = c(TRUE, TRUE, TRUE),
    substantive_ok = c(TRUE, TRUE, NA),
    seconds = c(1.2, 4.5, 2.0),
    timed_out = c(FALSE, FALSE, FALSE),
    skipped = c(FALSE, FALSE, TRUE),
    timeout_seconds = c(NA_real_, NA_real_, NA_real_),
    stringsAsFactors = FALSE
  )
  ok <- shiny_study_audit_status(jobs)
  expect_true(isTRUE(ok$audited))
  expect_true(isTRUE(ok$passed))
  expect_true(isTRUE(ok$ground_truth))
  expect_equal(ok$seconds, 4.5)
  expect_match(ok$runtime_label, "4\\.5s|5s")

  fail <- shiny_study_audit_status(transform(jobs, success = c(TRUE, FALSE, TRUE)))
  expect_false(isTRUE(fail$passed))

  timeout <- shiny_study_audit_status(transform(
    jobs,
    success = c(FALSE, TRUE, TRUE),
    timed_out = c(TRUE, FALSE, FALSE),
    timeout_seconds = c(60, NA_real_, NA_real_),
    seconds = c(NA_real_, 3, 2)
  ))
  expect_false(isTRUE(timeout$passed))
  expect_true(isTRUE(timeout$timed_out))
  expect_match(timeout$runtime_label, "timeout")

  no_gt <- shiny_study_audit_status(transform(
    jobs,
    substantive_ok = c(NA, NA, NA)
  ))
  expect_true(is.na(no_gt$ground_truth))

  gt_fail <- shiny_study_audit_status(transform(
    jobs,
    substantive_ok = c(TRUE, FALSE, NA)
  ))
  expect_false(isTRUE(gt_fail$ground_truth))
})

test_that("shiny_studies_audit_status_map keys by DOI and folder alias", {
  jobs <- data.frame(
    doi = c("10.9999/a", "10.9999/a", "10.9999/b"),
    folder = c("10.9999_a", "10.9999_a", "study-b"),
    success = c(TRUE, TRUE, FALSE),
    substantive_ok = c(TRUE, NA, NA),
    seconds = c(2, 3, 9),
    timed_out = c(FALSE, FALSE, FALSE),
    skipped = c(FALSE, FALSE, FALSE),
    timeout_seconds = c(NA_real_, NA_real_, NA_real_),
    stringsAsFactors = FALSE
  )
  map <- shiny_studies_audit_status_map(jobs)
  expect_true("10.9999/a" %in% names(map))
  expect_true(isTRUE(map[["10.9999/a"]]$passed))
  expect_true(isTRUE(map[["10.9999_a"]]$passed))
  expect_false(isTRUE(map[["10.9999/b"]]$passed))
})

test_that("studies_table_data Local filter matches local keys", {
  cache <- list(
    studies = list(
      list(key = "10.9999/a", doi = "10.9999/a", handle = "a", folder = "10.9999_a", collections = list("APSR")),
      list(key = "other", doi = "", handle = "other", folder = "other", collections = list("IPI"))
    )
  )
  local_rows <- studies_table_data(
    cache,
    collection = SHINY_STUDIES_LOCAL_COLLECTION,
    local_keys = c("10.9999/a")
  )
  expect_equal(length(local_rows), 1L)
  expect_equal(local_rows[[1]]$key, "10.9999/a")

  none <- studies_table_data(
    cache,
    collection = "Local",
    local_keys = character(0)
  )
  expect_equal(length(none), 0L)
})

test_that("shiny_studies_add_local_collection_choice inserts after All studies", {
  named <- c("All studies" = "__all_studies__", "APSR" = "APSR")
  out <- shiny_studies_add_local_collection_choice(named, available = TRUE)
  expect_equal(unname(out)[1:2], c("__all_studies__", "__local__"))
  expect_equal(names(out)[2], "Local")

  unchanged <- shiny_studies_add_local_collection_choice(named, available = FALSE)
  expect_identical(unchanged, named)

  pairs <- list(
    list(value = "__all_studies__", label = "All studies"),
    list(value = "IPI", label = "IPI")
  )
  pairs_out <- shiny_studies_add_local_collection_choice(pairs, available = TRUE)
  expect_equal(pairs_out[[2]]$value, "__local__")
  expect_equal(pairs_out[[2]]$label, "Local")
})

test_that("shiny_studies_local_filter_keys reads replication.yml identifiers", {
  tmp <- withr::local_tempdir()
  writeLines(
    c(
      "paper:",
      "  doi: https://doi.org/10.9999/local-example",
      "  study_handle: local-example",
      "  title: Local example"
    ),
    file.path(tmp, "replication.yml")
  )
  keys <- shiny_studies_local_filter_keys(tmp)
  expect_true("10.9999/local-example" %in% keys)
  expect_true("local-example" %in% keys)
  expect_true(basename(tmp) %in% keys)
  expect_false(shiny_studies_local_collection_available(file.path(tmp, "missing")))
  expect_true(shiny_studies_local_collection_available(tmp))
})

test_that("check_and_bake_toc summarizes pass/fail checks", {
  result <- list(
    ok = FALSE,
    study_path = "/tmp/study",
    folder = "demo",
    checks = data.frame(
      check = c("yaml", "outputs", "tests"),
      passed = c(TRUE, FALSE, TRUE),
      message = c("ok", "missing", "ok"),
      stringsAsFactors = FALSE
    )
  )
  toc <- check_and_bake_toc(result)
  expect_s3_class(toc, "check_and_bake_toc")
  expect_equal(toc$n_pass, 2L)
  expect_equal(toc$n_fail, 1L)
  expect_equal(toc$failed, "outputs")
  txt <- format_check_and_bake_toc(toc)
  expect_match(txt, "FAIL")
  expect_match(txt, "outputs")

  out_dir <- withr::local_tempdir()
  path <- write_check_and_bake_toc(toc, out_dir)
  expect_true(file.exists(path))
  payload <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  expect_equal(as.integer(payload$n_fail), 1L)
  expect_equal(unlist(payload$failed), "outputs")
})
