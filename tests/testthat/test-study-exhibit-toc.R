test_that("build / write / read registry exhibit_toc round-trips", {
  tmp <- withr::local_tempdir()
  study <- file.path(tmp, "study")
  reg <- file.path(tmp, "registry")
  dir.create(study, recursive = TRUE)
  dir.create(reg, recursive = TRUE)
  writeLines(
    c(
      "paper:",
      "  doi: https://doi.org/10.9999/toc-example",
      "  title: TOC example",
      "steps:",
      "- id: tab_1",
      "  group: tab_1",
      "  engine: r",
      "  type: table",
      "  label: Table 1",
      "  description: Demo table",
      "  code: code/tab_1.R",
      "  outputs:",
      "  - outputs/tab_1.html",
      "- id: tab_1_stata",
      "  group: tab_1",
      "  engine: stata",
      "  type: table",
      "  label: Table 1",
      "  code: code/tab_1.do",
      "  outputs:",
      "  - outputs/tab_1_stata.html",
      "- id: prep_data",
      "  type: transform",
      "  label: Prep",
      "  engine: r",
      "  code: code/prep.R",
      "  shiny_run: false"
    ),
    file.path(study, "replication.yml")
  )

  expect_null(read_study_exhibit_toc(reg, folder = "10.9999_toc-example"))

  toc <- build_study_exhibit_toc_from_root(study, audit_jobs = empty_audit_jobs_df())
  expect_s3_class(toc, "study_exhibit_toc")
  expect_identical(toc$schema, "study_exhibit_toc")
  expect_equal(toc$schema_version, 2L)
  expect_equal(toc$doi, "10.9999/toc-example")
  expect_equal(length(toc$steps), 3L)

  path <- write_study_exhibit_toc(toc, registry_root = reg)
  expect_true(file.exists(path))
  expect_identical(
    normalizePath(path, winslash = "/"),
    normalizePath(registry_exhibit_toc_path(reg, "10.9999_toc-example"), winslash = "/")
  )
  # Must not write into the study repo
  expect_false(file.exists(file.path(study, "outputs", "study_exhibit_toc.json")))

  loaded <- read_study_exhibit_toc(reg, folder = "10.9999_toc-example")
  expect_s3_class(loaded, "study_exhibit_toc")
  expect_equal(length(loaded$steps), 3L)

  entries <- study_exhibit_toc_as_entries(loaded)
  expect_equal(length(entries), 3L)
  ids <- vapply(entries, function(x) x$id, character(1))
  expect_true(all(c("tab_1", "tab_1_stata", "prep_data") %in% ids))
  prep <- entries[[match("prep_data", ids)]]
  expect_false(isTRUE(prep$shiny_run))
  expect_equal(prep$type, "transform")
  tab1_status <- exhibit_entry_audit_status(entries[[match("tab_1", ids)]])
  expect_true(is.na(tab1_status$build_ok))
  expect_true(is.na(tab1_status$verified))
  expect_identical(tab1_status$runtime_label, "")

  expect_null(load_study_exhibit_toc(doi = "10.9999/missing", registry_root = reg))
  expect_null(read_study_exhibit_toc(file.path(tmp, "nope.json")))
})

test_that("exhibit TOC merges per-step build_ok / verified / runtime", {
  jobs <- data.frame(
    doi = rep("10.9999/toc-example", 2),
    object = c("tab_1", "tab_1_stata"),
    success = c(TRUE, FALSE),
    run_ok = c(TRUE, FALSE),
    substantive_ok = c(TRUE, NA),
    seconds = c(1.2, 9),
    timed_out = c(FALSE, TRUE),
    skipped = c(FALSE, FALSE),
    timeout_seconds = c(180, 60),
    stringsAsFactors = FALSE
  )
  ok <- exhibit_step_audit_status(jobs[1, , drop = FALSE])
  expect_true(isTRUE(ok$build_ok))
  expect_true(isTRUE(ok$verified))

  run_ok_ground_truth_fail <- data.frame(
    success = FALSE,
    run_ok = TRUE,
    substantive_ok = FALSE,
    seconds = 2,
    timed_out = FALSE,
    skipped = FALSE,
    stringsAsFactors = FALSE
  )
  split <- exhibit_step_audit_status(run_ok_ground_truth_fail)
  expect_true(isTRUE(split$build_ok))
  expect_false(isTRUE(split$verified))
  expect_equal(ok$runtime_seconds, 1.2)
  expect_match(ok$runtime_label, "1\\.2s")

  fail <- exhibit_step_audit_status(jobs[2, , drop = FALSE])
  expect_false(isTRUE(fail$build_ok))
  expect_true(is.na(fail$verified))
  expect_true(isTRUE(fail$timed_out))
  expect_match(fail$runtime_label, "timeout")

  empty <- exhibit_entry_audit_status(list(id = "tab_1", type = "table"))
  expect_true(is.na(empty$build_ok))

  baked <- exhibit_entry_audit_status(list(
    id = "tab_1",
    build_ok = TRUE,
    verified = FALSE,
    runtime_seconds = 3.5,
    timed_out = FALSE,
    runtime_label = "3.5s"
  ))
  expect_true(isTRUE(baked$build_ok))
  expect_false(isTRUE(baked$verified))
  expect_equal(baked$runtime_seconds, 3.5)
  expect_identical(baked$runtime_label, "3.5s")

  meta <- list(
    paper = list(doi = "https://doi.org/10.9999/toc-example"),
    steps = list(
      list(
        id = "tab_1", group = "tab_1", engine = "r", type = "table",
        label = "Table 1", code = "code/tab_1.R",
        outputs = list("outputs/tab_1.html")
      ),
      list(
        id = "tab_1_stata", group = "tab_1", engine = "stata", type = "table",
        label = "Table 1", code = "code/tab_1.do",
        outputs = list("outputs/tab_1_stata.html")
      )
    )
  )
  toc <- build_study_exhibit_toc(meta, audit_jobs = jobs)
  entries <- study_exhibit_toc_as_entries(toc)
  ids <- vapply(entries, function(x) x$id, character(1))
  r_entry <- entries[[match("tab_1", ids)]]
  s_entry <- entries[[match("tab_1_stata", ids)]]
  expect_true(isTRUE(r_entry$build_ok))
  expect_true(isTRUE(r_entry$verified))
  expect_equal(r_entry$runtime_seconds, 1.2)
  expect_false(isTRUE(s_entry$build_ok))
  expect_true(isTRUE(s_entry$timed_out))

  # Unaffected R step stays unknown when only the Stata sibling was audited
  jobs_stata_only <- jobs[jobs$object == "tab_1_stata", , drop = FALSE]
  toc_partial <- build_study_exhibit_toc(meta, audit_jobs = jobs_stata_only)
  entries_partial <- study_exhibit_toc_as_entries(toc_partial)
  ids_partial <- vapply(entries_partial, function(x) x$id, character(1))
  r_partial <- exhibit_entry_audit_status(entries_partial[[match("tab_1", ids_partial)]])
  s_partial <- exhibit_entry_audit_status(entries_partial[[match("tab_1_stata", ids_partial)]])
  expect_true(is.na(r_partial$build_ok))
  expect_true(is.na(r_partial$verified))
  expect_false(isTRUE(s_partial$build_ok))
  expect_true(isTRUE(s_partial$timed_out))
})

test_that("Acemoglu study exhibit TOC builds and writes to registry", {
  acemoglu <- normalizePath(
    file.path("..", "..", "..", "rep-10.1257-aer.91.5.1369"),
    winslash = "/",
    mustWork = FALSE
  )
  if (!dir.exists(acemoglu) || !file.exists(file.path(acemoglu, "replication.yml"))) {
    acemoglu <- normalizePath(
      file.path(getwd(), "..", "..", "..", "rep-10.1257-aer.91.5.1369"),
      winslash = "/",
      mustWork = FALSE
    )
  }
  skip_if_not(
    dir.exists(acemoglu) && file.exists(file.path(acemoglu, "replication.yml")),
    "Acemoglu study repo not checked out beside package"
  )

  registry_root <- normalizePath(
    file.path("..", "..", "..", "registry"),
    winslash = "/",
    mustWork = FALSE
  )
  if (!dir.exists(registry_root)) {
    registry_root <- normalizePath(
      file.path(getwd(), "..", "..", "..", "registry"),
      winslash = "/",
      mustWork = FALSE
    )
  }
  skip_if_not(dir.exists(registry_root), "registry checkout not found")

  toc <- build_study_exhibit_toc_from_root(
    acemoglu,
    registry_root = registry_root
  )
  expect_true(length(toc$steps) >= 8L)
  types <- vapply(toc$steps, function(x) as.character(x$type %|na|% ""), character(1))
  expect_true(any(types == "table"))
  engines <- unique(vapply(toc$steps, function(x) as.character(x$engine %|na|% ""), character(1)))
  expect_true("r" %in% engines)
  expect_true("stata" %in% engines)

  entries <- study_exhibit_toc_as_entries(toc)
  ids <- vapply(entries, function(x) x$id, character(1))
  if ("tab_1" %in% ids) {
    tab1 <- exhibit_entry_audit_status(entries[[match("tab_1", ids)]])
    if (!is.na(tab1$build_ok) || nzchar(tab1$runtime_label)) {
      expect_true(isTRUE(tab1$build_ok))
      expect_true(is.na(tab1$verified) || isTRUE(tab1$verified) || isFALSE(tab1$verified))
      expect_true(is.finite(tab1$runtime_seconds) || nzchar(tab1$runtime_label))
    }
  }

  path <- write_study_exhibit_toc(toc, registry_root = registry_root)
  expect_true(file.exists(path))
  expect_match(normalizePath(path, winslash = "/"), "exhibit_toc/10\\.1257_aer\\.91\\.5\\.1369\\.json$")
  roundtrip <- load_study_exhibit_toc(
    doi = "10.1257/aer.91.5.1369",
    registry_root = registry_root
  )
  expect_equal(length(roundtrip$steps), length(toc$steps))
})

test_that("rewrite_audited_study_exhibit_tocs writes registry TOC", {
  tmp <- withr::local_tempdir()
  study <- file.path(tmp, "rep-10.9999-toc-rewrite")
  dir.create(study, recursive = TRUE)
  writeLines(
    c(
      "paper:",
      "  doi: 10.9999/toc-rewrite",
      "  title: TOC rewrite",
      "steps:",
      "- id: tab_1",
      "  type: table",
      "  engine: r",
      "  label: Table 1",
      "  code: code/tab_1.R",
      "  outputs:",
      "  - outputs/tab_1.html"
    ),
    file.path(study, "replication.yml")
  )
  reg <- file.path(tmp, "registry")
  dir.create(reg, recursive = TRUE)
  jobs <- empty_audit_jobs_df()
  jobs <- rbind(
    jobs,
    data.frame(
      doi = "10.9999/toc-rewrite",
      folder = "10.9999_toc-rewrite",
      title = "TOC rewrite",
      object = "tab_1",
      object_label = "Table 1",
      type = "table",
      engine = "r",
      success = TRUE,
      run_ok = TRUE,
      substantive_ok = TRUE,
      seconds = 1.2,
      runtime_category = "fast",
      timed_out = FALSE,
      skipped = FALSE,
      timeout_seconds = 20,
      error_snippet = "",
      progress_category = "ok",
      last_checked_at = "2026-01-01T00:00:00Z",
      last_success_at = "2026-01-01T00:00:00Z",
      source = "audit",
      stringsAsFactors = FALSE
    )
  )
  write.csv(jobs, file.path(reg, "audit_jobs.csv"), row.names = FALSE)

  old_root <- getOption("replicateEverything.study_folders_root")
  on.exit(options(replicateEverything.study_folders_root = old_root), add = TRUE)
  options(replicateEverything.study_folders_root = tmp)

  audit <- structure(
    list(
      results = data.frame(
        doi = "10.9999/toc-rewrite",
        folder = "10.9999_toc-rewrite",
        object = "tab_1",
        stringsAsFactors = FALSE
      )
    ),
    class = "audit_everything"
  )
  written <- rewrite_audited_study_exhibit_tocs(audit, registry_root = reg)
  expect_true(length(written) >= 1L)
  expect_true(file.exists(registry_exhibit_toc_path(reg, "10.9999_toc-rewrite")))
  expect_false(file.exists(file.path(study, "outputs", "study_exhibit_toc.json")))
  toc <- load_study_exhibit_toc(doi = "10.9999/toc-rewrite", registry_root = reg)
  expect_true(!is.null(toc))
  tab1 <- toc$steps[[1]]
  expect_true(isTRUE(tab1$build_ok))
  expect_true(isTRUE(tab1$verified))
})

test_that("Display loads a fixture TOC artifact without running analysis", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  study_dir <- file.path(monorepo_root, "rep-10.1017-S0003055403000534")
  toc_path <- file.path(
    monorepo_root, "registry", "exhibit_toc", "10.1017_s0003055403000534.json"
  )
  skip_if_not(dir.exists(study_dir), "Fearon study repo missing")
  skip_if_not(file.exists(toc_path), "Fearon exhibit TOC missing")
  skip_if_not(
    file.exists(file.path(study_dir, "outputs", "tab_1.html")),
    "Fearon tab_1.html missing"
  )

  withr::local_options(list(
    replicateEverything.registry_root = file.path(monorepo_root, "registry"),
    replicateEverything.study_folders_root = monorepo_root,
    replicateEverything.use_sibling_packages = TRUE
  ))

  toc_t <- system.time({
    toc <- load_study_exhibit_toc(
      doi = "10.1017/S0003055403000534",
      folder = "10.1017_s0003055403000534",
      registry_root = file.path(monorepo_root, "registry")
    )
  })[["elapsed"]]
  expect_s3_class(toc, "study_exhibit_toc")
  expect_true(toc_t < 2)

  local_mocked_bindings(
    run_replication = function(...) stop("Display must not run analysis"),
    run_live_display = function(...) stop("Display must not Live Run"),
    .package = "replicateEverything"
  )
  loaded <- load_display_artifact_from_exhibit_toc(
    "10.1017/S0003055403000534",
    "tab_1",
    language = "r",
    folder = "10.1017_s0003055403000534"
  )
  expect_false(artifact_content_missing(loaded))
  expect_true(is.character(loaded) || inherits(loaded, "html"))

  disp_t <- system.time({
    out <- load_replication_for_display(
      "10.1017/S0003055403000534",
      "tab_1",
      prefer = "artifact",
      fallback_live = FALSE,
      folder = "10.1017_s0003055403000534"
    )
  })[["elapsed"]]
  expect_true(out$ok)
  expect_equal(out$source, "artifact")
  expect_true(disp_t < 5)
})

test_that("exhibit toc uses description when label is omitted", {
  meta <- list(
    paper = list(doi = "https://doi.org/10.9999/toc-desc"),
    steps = list(
      list(
        id = "tab_1",
        type = "table",
        description = "Bivariate correlates of abuse",
        code = "code/tab_1.R",
        outputs = list("outputs/tab_1.html")
      )
    )
  )
  toc <- build_study_exhibit_toc(meta, audit_jobs = empty_audit_jobs_df())
  entries <- study_exhibit_toc_as_entries(toc)
  expect_equal(entries[[1]]$label, "Bivariate correlates of abuse")
})
