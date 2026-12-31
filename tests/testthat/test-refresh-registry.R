test_that("refresh_registry light path rebuilds index and summary without live audit", {
  registry_root <- file.path(testthat::test_path(".."), "fixtures", "registry")
  testthat::skip_if_not(dir.exists(registry_root), "fixture registry missing")

  tmp <- withr::local_tempdir()
  reg <- file.path(tmp, "registry")
  dir.create(file.path(reg, "studies"), recursive = TRUE)
  file.copy(
    file.path(registry_root, "studies", "10.9999_example.yml"),
    file.path(reg, "studies", "10.9999_example.yml")
  )
  stub <- yaml::read_yaml(file.path(reg, "studies", "10.9999_example.yml"))
  stub$maintainer <- list(name = "Test Maintainer", email = "test@example.org")
  stub$collections <- list("APSR")
  stub$languages <- list("r")
  yaml::write_yaml(stub, file.path(reg, "studies", "10.9999_example.yml"))

  audit_called <- FALSE
  local_mocked_bindings(
    audit_everything = function(...) {
      audit_called <<- TRUE
      stop("audit_everything should not run when audit = FALSE")
    },
    .package = "replicateEverything"
  )

  out <- suppressMessages(refresh_registry(
    registry_root = reg,
    audit = FALSE,
    verbose = FALSE
  ))

  expect_false(audit_called)
  expect_true(file.exists(file.path(reg, "index.csv")))
  expect_true(file.exists(file.path(reg, "shiny_studies.json")))
  expect_true(file.exists(file.path(reg, "audit_summary.json")))
  expect_null(out$audit)
  expect_equal(out$index$n, 1L)
})

test_that("refresh_registry audit = TRUE passes through to audit_everything", {
  registry_root <- file.path(testthat::test_path(".."), "fixtures", "registry")
  testthat::skip_if_not(dir.exists(registry_root), "fixture registry missing")

  tmp <- withr::local_tempdir()
  reg <- file.path(tmp, "registry")
  dir.create(file.path(reg, "studies"), recursive = TRUE)
  file.copy(
    file.path(registry_root, "studies", "10.9999_example.yml"),
    file.path(reg, "studies", "10.9999_example.yml")
  )
  stub <- yaml::read_yaml(file.path(reg, "studies", "10.9999_example.yml"))
  stub$maintainer <- list(name = "Test Maintainer", email = "test@example.org")
  stub$collections <- list("APSR")
  stub$languages <- list("r")
  yaml::write_yaml(stub, file.path(reg, "studies", "10.9999_example.yml"))

  captured <- NULL
  local_mocked_bindings(
    audit_everything = function(...) {
      captured <<- list(...)
      structure(
        list(results = data.frame(), summary = list(runs = 0L)),
        class = "audit_everything"
      )
    },
    .package = "replicateEverything"
  )

  out <- suppressMessages(refresh_registry(
    registry_root = reg,
    audit = TRUE,
    patience = 11,
    verbose = FALSE,
    seed = FALSE
  ))

  expect_false(is.null(captured))
  expect_equal(captured$patience, 11)
  expect_null(captured$dois)
  expect_s3_class(out$audit, "audit_everything")
})

test_that("refresh_registry audit = dois character passes dois through", {
  registry_root <- file.path(testthat::test_path(".."), "fixtures", "registry")
  testthat::skip_if_not(dir.exists(registry_root), "fixture registry missing")

  tmp <- withr::local_tempdir()
  reg <- file.path(tmp, "registry")
  dir.create(file.path(reg, "studies"), recursive = TRUE)
  file.copy(
    file.path(registry_root, "studies", "10.9999_example.yml"),
    file.path(reg, "studies", "10.9999_example.yml")
  )
  stub <- yaml::read_yaml(file.path(reg, "studies", "10.9999_example.yml"))
  stub$maintainer <- list(name = "Test Maintainer", email = "test@example.org")
  stub$collections <- list("APSR")
  stub$languages <- list("r")
  yaml::write_yaml(stub, file.path(reg, "studies", "10.9999_example.yml"))

  captured <- NULL
  local_mocked_bindings(
    audit_everything = function(...) {
      captured <<- list(...)
      structure(
        list(results = data.frame(), summary = list(runs = 0L)),
        class = "audit_everything"
      )
    },
    .package = "replicateEverything"
  )

  suppressMessages(refresh_registry(
    registry_root = reg,
    audit = c("10.9999/example", "  "),
    verbose = FALSE,
    seed = FALSE
  ))

  expect_equal(captured$dois, "10.9999/example")
})

test_that("audit_report is read-only and summarizes health buckets", {
  root <- tempfile("audit-report-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)

  jobs <- data.frame(
    doi = c("10.1/a", "10.1/b"),
    title = c("Study A", "Study B"),
    object = c("fig_1", "tab_1"),
    engine = c("r", "r"),
    success = c(TRUE, FALSE),
    timed_out = c(FALSE, TRUE),
    skipped = c(FALSE, FALSE),
    substantive_ok = c(NA, NA),
    error_snippet = c("", "Timed out"),
    progress_category = c("replicating", "timed_out"),
    stringsAsFactors = FALSE
  )
  replicateEverything:::write_registry_audit_jobs(jobs, registry_root = root)
  replicateEverything:::refresh_registry_audit_summary(registry_root = root)

  mtime_before <- file.info(file.path(root, "audit_jobs.csv"))$mtime
  rep <- audit_report(registry_root = root, by_study = TRUE)
  mtime_after <- file.info(file.path(root, "audit_jobs.csv"))$mtime

  expect_s3_class(rep, "audit_report")
  expect_equal(as.integer(rep$progress[["replicating"]]), 1L)
  expect_equal(as.integer(rep$progress[["timed_out"]]), 1L)
  expect_true(is.data.frame(rep$by_study))
  expect_equal(nrow(rep$by_study), 2L)
  expect_equal(mtime_before, mtime_after)
})

test_that("bake substantive_ok fills from baked HTML vs truth", {
  tmp <- withr::local_tempdir()
  study <- file.path(tmp, "study")
  dir.create(file.path(study, "truth"), recursive = TRUE)
  dir.create(file.path(study, "outputs"), recursive = TRUE)
  writeLines(
    c(
      "claim_id,html_row,html_col,statistic,value_published,digits,tolerance,source",
      "c1,Oil,I,coef,1.23,2,0.005,Table 1"
    ),
    file.path(study, "truth", "tab_1.csv")
  )
  writeLines(
    paste0(
      "<table><thead><tr><th>Independent Variable</th><th>I</th></tr></thead>",
      "<tbody><tr><td>Oil</td><td>1.23</td></tr></tbody></table>"
    ),
    file.path(study, "outputs", "tab_1.html")
  )

  reg <- file.path(tmp, "registry")
  dir.create(reg)
  jobs <- data.frame(
    doi = "10.9999/demo",
    folder = "study",
    title = "Demo",
    object = "tab_1",
    object_label = "Table 1",
    type = "table",
    engine = "r",
    success = TRUE,
    run_ok = TRUE,
    substantive_ok = NA,
    seconds = 0.2,
    runtime_category = "short",
    timed_out = FALSE,
    skipped = FALSE,
    timeout_seconds = NA_real_,
    error_snippet = "",
    progress_category = "replicating",
    last_checked_at = "2026-12-30T00:00:00Z",
    last_success_at = "2026-12-30T00:00:00Z",
    source = "bake",
    stringsAsFactors = FALSE
  )
  replicateEverything:::write_registry_audit_jobs(jobs, registry_root = reg)
  withr::local_options(replicateEverything.study_folders_root = tmp)
  filled <- replicateEverything:::fill_bake_substantive_ok_from_artifacts(
    registry_root = reg,
    verbose = FALSE
  )
  expect_true(isTRUE(filled$substantive_ok[[1]]))
  wrote <- replicateEverything:::write_bake_coef_audits_from_artifacts(
    registry_root = reg,
    verbose = FALSE
  )
  expect_true(length(wrote) == 1L)
  coef_df <- replicateEverything:::read_study_coef_audit("study", registry_root = reg)
  expect_true(is.data.frame(coef_df) && nrow(coef_df) == 1L)
  expect_true("printed_match" %in% names(coef_df))
  expect_true("within_tolerance" %in% names(coef_df))
  jobs_audit <- jobs
  jobs_audit$source <- "audit"
  jobs_audit$substantive_ok <- NA
  replicateEverything:::write_registry_audit_jobs(jobs_audit, registry_root = reg)
  unlink(file.path(reg, "audit_coef"), recursive = TRUE)
  filled_audit <- replicateEverything:::fill_bake_substantive_ok_from_artifacts(
    registry_root = reg,
    verbose = FALSE
  )
  expect_true(isTRUE(filled_audit$substantive_ok[[1]]))
  wrote_audit <- replicateEverything:::write_bake_coef_audits_from_artifacts(
    registry_root = reg,
    verbose = FALSE
  )
  expect_true(length(wrote_audit) == 1L)
  expect_true(replicateEverything:::substantive_ok_from_display_claims(
    data.frame(status = c("match", "known"), stringsAsFactors = FALSE)
  ))
  expect_false(replicateEverything:::substantive_ok_from_display_claims(
    data.frame(status = c("match", "fail"), stringsAsFactors = FALSE)
  ))
})
