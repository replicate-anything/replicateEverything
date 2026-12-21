test_that("audit_runtime_category buckets short/medium/slow", {
  expect_equal(audit_runtime_category(5), "short")
  expect_equal(audit_runtime_category(29.9), "short")
  expect_equal(audit_runtime_category(30), "medium")
  expect_equal(audit_runtime_category(299), "medium")
  expect_equal(audit_runtime_category(300), "slow")
  expect_equal(audit_runtime_category(NA_real_), NA_character_)
  expect_equal(
    audit_runtime_category(c(1, 60, 600)),
    c("short", "medium", "slow")
  )
})

test_that("audit_runtime_advice describes categories", {
  expect_match(audit_runtime_advice("short", 12), "seconds")
  expect_match(audit_runtime_advice("short", 12), "12s")
  expect_match(audit_runtime_advice("short", 0.3), "0\\.3s")
  expect_false(grepl("last audit: 0s", audit_runtime_advice("short", 0.3), fixed = TRUE))
  expect_match(audit_runtime_advice("medium", 90), "minute")
  expect_match(audit_runtime_advice("slow", 400), "minutes")
  expect_equal(audit_runtime_advice(NA_character_), "")
})

test_that("lookup_replication_audit_runtime reads snapshot rows", {
  root <- tempfile("audit-runtime-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)

  results <- data.frame(
    doi = "10.9999/example",
    title = "Example",
    object = "tab_1",
    object_label = "Table 1",
    type = "table",
    engine = "r",
    success = TRUE,
    run_ok = TRUE,
    substantive_ok = NA,
    seconds = 12.5,
    runtime_category = "short",
    timed_out = FALSE,
    error_snippet = "",
    stringsAsFactors = FALSE
  )
  audit <- structure(
    list(
      patience = 20,
      started_at = Sys.time(),
      finished_at = Sys.time(),
      results = results,
      summary = list(studies = 1L, runs = 1L, success = 1L, failed = 0L, timed_out = 0L)
    ),
    class = "audit_everything"
  )
  saveRDS(audit, file.path(root, "audit_latest.rds"))

  # Clear session cache so the temp snapshot is used
  if (exists(".registry_audit_cache", envir = asNamespace("replicateEverything"), inherits = FALSE)) {
    cache <- get(".registry_audit_cache", envir = asNamespace("replicateEverything"))
    rm(list = ls(envir = cache), envir = cache)
  }

  hit <- lookup_replication_audit_runtime(
    "10.9999/example",
    "tab_1",
    engine = "r",
    registry_root = root
  )
  expect_true(hit$available)
  expect_equal(hit$runtime_category, "short")
  expect_equal(hit$seconds, 12.5)
  expect_match(hit$advice, "seconds")
})

test_that("audit_jobs_from_replications lists each engine", {
  reps <- list(
    list(id = "tab_1", type = "table", label = "Table 1", code = "code/tab_1.R"),
    list(
      id = "tab_1_stata",
      type = "table",
      label = "Table 1",
      engine = "stata",
      code = "code/tab_1.do"
    ),
    list(id = "fig_1", type = "figure", label = "Figure 1", code = "code/fig_1.R"),
    list(id = "prep_data", type = "step", label = "Prepare data", engine = "python", code = "code/steps/prep.ipynb")
  )
  jobs <- audit_jobs_from_replications(reps)
  # Runnable audit jobs are display sinks only; pipeline prep_data is omitted unless skipped
  expect_equal(nrow(jobs), 3L)
  expect_setequal(jobs$what, c("tab_1", "tab_1_stata", "fig_1"))
  expect_setequal(jobs$engine, c("r", "stata", "r"))
  expect_true(all(is.na(jobs$skip_reason)))
})

test_that("audit_jobs_from_replications records incomplete steps as skipped", {
  reps <- list(
    list(id = "fig_5", type = "figure", label = "Figure 5", engine = "stata", code = "code/fig_5.do"),
    list(
      id = "fig_1",
      type = "figure",
      label = "Figure 1",
      engine = "stata",
      code = "code/fig_1.do",
      incomplete = TRUE,
      requires_engine = "mathematica",
      blocked_reason = "Needs wolframscript."
    ),
    list(
      id = "compute_mvpf_main",
      type = "transform",
      label = "Compute MVPF",
      engine = "stata",
      code = "code/compute_mvpf_main.do",
      incomplete = TRUE,
      requires_engine = "mathematica",
      blocked_reason = "Needs wolframscript."
    ),
    list(
      id = "tab_h1",
      type = "table",
      label = "Table H.1",
      engine = "stata",
      code = "code/tab_h1.do",
      incomplete = TRUE,
      data_unavailable = "proprietary",
      blocked_reason = "Restricted bank data."
    )
  )
  jobs <- audit_jobs_from_replications(reps)
  expect_true("fig_5" %in% jobs$what)
  expect_true(is.na(jobs$skip_reason[jobs$what == "fig_5"]))
  expect_true("fig_1" %in% jobs$what)
  expect_match(jobs$skip_reason[jobs$what == "fig_1"], "Mathematica")
  expect_true("compute_mvpf_main" %in% jobs$what)
  expect_match(jobs$skip_reason[jobs$what == "compute_mvpf_main"], "Mathematica")
  expect_true("tab_h1" %in% jobs$what)
  expect_match(jobs$skip_reason[jobs$what == "tab_h1"], "proprietary")
})

test_that("audit_timeout_message names the audit cap", {
  msg <- audit_timeout_message(60)
  expect_match(msg, "Timed out after 60 seconds")
  expect_match(msg, "audit cap")
  expect_match(msg, "timeout_seconds: 60")
  expect_match(audit_timeout_message(60, "processx_wait failed"), "processx_wait")
})

test_that("audit_result_status labels skipped distinctly", {
  expect_equal(
    audit_result_status(c(TRUE, FALSE, FALSE, NA), c(FALSE, TRUE, FALSE, FALSE), c(FALSE, FALSE, FALSE, TRUE)),
    c("OK", "Timed out", "Failed", "Skipped")
  )
})

test_that("audit_error_snippet truncates long messages", {
  err <- simpleError(paste(rep("x", 400L), collapse = ""))
  out <- audit_error_snippet(err, max_chars = 50L)
  expect_equal(nchar(out), 53L)
  expect_match(out, "\\.\\.\\.$")
})

test_that("filter_index_by_collections keeps rows with matching tags", {
  index <- data.frame(
    folder = c("a", "b", "c"),
    collections = c("APSR", "World Bank|PED", ""),
    stringsAsFactors = FALSE
  )
  out <- filter_index_by_collections(index, "APSR")
  expect_equal(nrow(out), 1L)
  expect_equal(out$folder, "a")

  out2 <- filter_index_by_collections(index, c("PED", "IPI"))
  expect_equal(nrow(out2), 1L)
  expect_equal(out2$folder, "b")

  expect_equal(nrow(filter_index_by_collections(index, NULL)), 3L)
})

test_that("audit_everything_qmd resolves registry report path", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  registry_qmd <- file.path(monorepo_root, "registry", "audit_everything.qmd")
  testthat::skip_if_not(file.exists(registry_qmd), "registry audit_everything.qmd missing")

  path <- audit_everything_qmd(file.path(monorepo_root, "registry"))
  expect_true(nzchar(path))
  expect_equal(normalizePath(path, winslash = "/"), normalizePath(registry_qmd, winslash = "/"))
})

test_that("registry audit summary paths resolve under registry root", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  registry_root <- file.path(monorepo_root, "registry")
  testthat::skip_if_not(dir.exists(registry_root), "registry folder missing")

  expect_equal(
    basename(registry_audit_summary_path(registry_root)),
    "audit_summary.json"
  )
  expect_equal(
    basename(registry_audit_rds_path(registry_root)),
    "audit_latest.rds"
  )
})

test_that("audit_progress_console_label maps health-bar buckets", {
  expect_equal(
    replicateEverything:::audit_progress_console_label("replicating"),
    "ok"
  )
  expect_equal(
    replicateEverything:::audit_progress_console_label("timed_out"),
    "timeout"
  )
  expect_equal(
    replicateEverything:::audit_progress_console_label("substantive_fail"),
    "substantive_fail"
  )
  expect_equal(
    replicateEverything:::audit_progress_console_label("missing_engine"),
    "missing_engine"
  )
  expect_equal(
    replicateEverything:::audit_progress_console_label("other"),
    "other"
  )
})

test_that("audit_job_status_message includes console status", {
  expect_message(
    replicateEverything:::audit_job_status_message(
      "Figure 1",
      "fig_1",
      "stata",
      "replicating"
    ),
    "Figure 1 \\(fig_1, stata\\) \\[ok\\]"
  )
  expect_message(
    replicateEverything:::audit_job_status_message(
      "Figure 2",
      "fig_2",
      "stata",
      "timed_out"
    ),
    "\\[timeout\\]"
  )
})

test_that("audit_progress_category buckets status fields", {
  expect_equal(
    replicateEverything:::audit_progress_category(success = TRUE),
    "replicating"
  )
  expect_equal(
    replicateEverything:::audit_progress_category(
      success = FALSE,
      timed_out = TRUE
    ),
    "timed_out"
  )
  expect_equal(
    replicateEverything:::audit_progress_category(
      success = FALSE,
      substantive_ok = FALSE
    ),
    "substantive_fail"
  )
  expect_equal(
    replicateEverything:::audit_progress_category(
      skipped = TRUE,
      error_snippet = "Figure 1 not available because of missing Mathematica engine"
    ),
    "missing_engine"
  )
  expect_equal(
    replicateEverything:::audit_progress_category(
      skipped = TRUE,
      error_snippet = "Table 1 not available because of proprietary data"
    ),
    "other"
  )
  expect_equal(
    replicateEverything:::audit_progress_category(success = FALSE),
    "other"
  )
})

test_that("audit_progress_counts aggregates from results and summary", {
  results <- data.frame(
    success = c(TRUE, FALSE, FALSE, NA, FALSE),
    timed_out = c(FALSE, TRUE, FALSE, FALSE, FALSE),
    skipped = c(FALSE, FALSE, FALSE, TRUE, FALSE),
    substantive_ok = c(NA, NA, FALSE, NA, NA),
    error_snippet = c(
      "",
      "Timed out",
      "benchmark miss",
      "Fig not available because of missing Mathematica engine",
      "Stata failed"
    ),
    stringsAsFactors = FALSE
  )
  counts <- replicateEverything:::audit_progress_counts(results = results)
  expect_equal(unname(counts[["replicating"]]), 1L)
  expect_equal(unname(counts[["timed_out"]]), 1L)
  expect_equal(unname(counts[["substantive_fail"]]), 1L)
  expect_equal(unname(counts[["missing_engine"]]), 1L)
  expect_equal(unname(counts[["other"]]), 1L)
  expect_equal(unname(counts[["total"]]), 5L)

  from_summary <- replicateEverything:::audit_progress_counts(
    summary = list(
      runs = 10L,
      success = 6L,
      failed = 3L,
      timed_out = 1L,
      substantive_failed = 1L,
      skipped = 1L,
      missing_engine = 1L
    )
  )
  expect_equal(unname(from_summary[["replicating"]]), 6L)
  expect_equal(unname(from_summary[["timed_out"]]), 1L)
  expect_equal(unname(from_summary[["substantive_fail"]]), 1L)
  expect_equal(unname(from_summary[["missing_engine"]]), 1L)
  expect_equal(unname(from_summary[["other"]]), 1L) # failed-timeout-sub = 1; skip-miss = 0
  expect_equal(unname(from_summary[["total"]]), 10L)

  baked <- replicateEverything:::audit_progress_counts(
    summary = list(
      runs = 96L,
      success = 1L,
      progress = list(
        replicating = 85L,
        timed_out = 7L,
        substantive_fail = 0L,
        missing_engine = 0L,
        other = 4L,
        total = 96L
      )
    )
  )
  expect_equal(unname(baked[["replicating"]]), 85L)
  expect_equal(unname(baked[["other"]]), 4L)
  expect_equal(unname(baked[["total"]]), 96L)
})

test_that("one-DOI audit upsert preserves other CSV rows and summary totals", {
  root <- tempfile("audit-jobs-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)

  prior <- data.frame(
    doi = c("10.1111/aaa", "10.1111/bbb"),
    folder = c("a", "b"),
    title = c("Study A", "Study B"),
    object = c("fig_1", "tab_1"),
    object_label = c("Figure 1", "Table 1"),
    type = c("figure", "table"),
    engine = c("r", "r"),
    success = c(TRUE, TRUE),
    run_ok = c(TRUE, TRUE),
    substantive_ok = c(NA, NA),
    seconds = c(1.5, 2.0),
    runtime_category = c("short", "short"),
    timed_out = c(FALSE, FALSE),
    skipped = c(FALSE, FALSE),
    timeout_seconds = c(20, 20),
    error_snippet = c("", ""),
    progress_category = c("replicating", "replicating"),
    last_checked_at = c("2026-01-01T00:00:00Z", "2026-01-01T00:00:00Z"),
    last_success_at = c("2026-01-01T00:00:00Z", "2026-01-01T00:00:00Z"),
    source = c("audit", "audit"),
    stringsAsFactors = FALSE
  )
  replicateEverything:::write_registry_audit_jobs(prior, registry_root = root)

  audit <- structure(
    list(
      patience = 20,
      substantive = TRUE,
      collections = NULL,
      started_at = as.POSIXct("2026-07-30 12:00:00", tz = "UTC"),
      finished_at = as.POSIXct("2026-07-30 12:01:00", tz = "UTC"),
      results = data.frame(
        doi = "10.1111/aaa",
        title = "Study A",
        object = "fig_1",
        object_label = "Figure 1",
        type = "figure",
        engine = "r",
        success = FALSE,
        run_ok = FALSE,
        substantive_ok = NA,
        seconds = 20,
        runtime_category = "short",
        timed_out = TRUE,
        skipped = FALSE,
        timeout_seconds = 20,
        error_snippet = "Timed out after 20 seconds (audit cap)",
        stringsAsFactors = FALSE
      ),
      summary = list(
        studies = 1L,
        runs = 1L,
        success = 0L,
        failed = 1L,
        timed_out = 1L,
        skipped = 0L,
        substantive_failed = 0L,
        missing_engine = 0L,
        progress = list(
          replicating = 0L,
          timed_out = 1L,
          substantive_fail = 0L,
          missing_engine = 0L,
          other = 0L,
          total = 1L
        ),
        missing_source_repository = character(0)
      )
    ),
    class = "audit_everything"
  )

  paths <- replicateEverything:::write_registry_audit_record(
    audit,
    registry_root = root
  )
  expect_true(file.exists(paths$jobs))
  expect_true(file.exists(paths$summary))

  jobs <- replicateEverything:::read_registry_audit_jobs(root)
  expect_equal(nrow(jobs), 2L)
  expect_true("10.1111/bbb" %in% jobs$doi)

  aaa <- jobs[jobs$doi == "10.1111/aaa", , drop = FALSE]
  expect_equal(nrow(aaa), 1L)
  expect_true(isTRUE(aaa$timed_out[[1]]))
  expect_equal(aaa$progress_category[[1]], "timed_out")
  # Prior success time preserved on timeout.
  expect_equal(aaa$last_success_at[[1]], "2026-01-01T00:00:00Z")

  sm <- jsonlite::fromJSON(paths$summary)
  expect_equal(as.integer(sm$runs), 2L)
  expect_equal(as.integer(sm$progress$replicating), 1L)
  expect_equal(as.integer(sm$progress$timed_out), 1L)
  expect_equal(as.integer(sm$progress$total), 2L)
})

test_that("refresh_registry_audit_summary rebuilds progress from full CSV", {
  root <- tempfile("audit-refresh-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)

  jobs <- data.frame(
    doi = c("10.1/a", "10.1/b", "10.1/c"),
    object = c("fig_1", "fig_1", "tab_1"),
    engine = c("r", "stata", "r"),
    success = c(TRUE, FALSE, NA),
    timed_out = c(FALSE, TRUE, FALSE),
    skipped = c(FALSE, FALSE, TRUE),
    substantive_ok = c(NA, NA, NA),
    error_snippet = c(
      "",
      "Timed out",
      "Fig not available because of missing Mathematica engine"
    ),
    stringsAsFactors = FALSE
  )
  replicateEverything:::write_registry_audit_jobs(jobs, registry_root = root)
  paths <- refresh_registry_audit_summary(registry_root = root)
  sm <- jsonlite::fromJSON(paths$summary)
  expect_equal(as.integer(sm$progress$replicating), 1L)
  expect_equal(as.integer(sm$progress$timed_out), 1L)
  expect_equal(as.integer(sm$progress$missing_engine), 1L)
  expect_equal(as.integer(sm$progress$total), 3L)
})

test_that("audit store write attempts to recompile the user-facing report", {
  root <- tempfile("audit-report-hook-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)

  called <- new.env(parent = emptyenv())
  called$n <- 0L
  old_skip <- getOption("replicateEverything.skip_audit_report_render")
  old_hook <- getOption("replicateEverything.audit_report_render_hook")
  on.exit({
    options(
      replicateEverything.skip_audit_report_render = old_skip,
      replicateEverything.audit_report_render_hook = old_hook
    )
  }, add = TRUE)
  options(
    replicateEverything.skip_audit_report_render = FALSE,
    replicateEverything.audit_report_render_hook = function(registry_root = NULL, verbose = FALSE) {
      called$n <- called$n + 1L
      called$root <- registry_root
      invisible("hooked")
    }
  )

  jobs <- data.frame(
    doi = "10.1/a",
    object = "tab_1",
    engine = "r",
    success = TRUE,
    timed_out = FALSE,
    skipped = FALSE,
    stringsAsFactors = FALSE
  )
  replicateEverything:::write_registry_audit_jobs(jobs, registry_root = root)
  replicateEverything:::refresh_registry_audit_summary(registry_root = root)
  expect_equal(called$n, 1L)
  expect_equal(
    normalizePath(called$root, winslash = "/", mustWork = FALSE),
    normalizePath(root, winslash = "/", mustWork = FALSE)
  )
})

test_that("partial jobs CSV read does not crash last-checked lookup", {
  root <- tempfile("audit-partial-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  writeLines("doi,object,engine", file.path(root, "audit_jobs.csv"))
  jobs <- replicateEverything:::read_registry_audit_jobs(root)
  expect_true(is.data.frame(jobs))
  stamp <- replicateEverything:::registry_job_last_checked_at("10.1/a", registry_root = root)
  expect_equal(stamp, "")
})
