test_that("shiny_runtime_estimate_seconds prefers bake after timeout", {
  expect_equal(
    shiny_runtime_estimate_seconds(list(
      timed_out = TRUE,
      bake_seconds = 120,
      seconds = 20,
      timeout_seconds = 20
    )),
    120
  )
  expect_equal(
    shiny_runtime_estimate_seconds(list(
      timed_out = FALSE,
      bake_seconds = 30,
      seconds = 90,
      timeout_seconds = 60
    )),
    90
  )
  expect_true(is.na(shiny_runtime_estimate_seconds(NULL)))
})

test_that("shiny_runtime_estimate_seconds ignores audit cap for completed runs", {
  # Recent timeout reruns store patience=1200 on successful 1s jobs; the cap
  # must not become a 20-minute live-run estimate.
  expect_equal(
    shiny_runtime_estimate_seconds(list(
      timed_out = FALSE,
      bake_seconds = NA_real_,
      seconds = 1,
      timeout_seconds = 1200
    )),
    1
  )
  expect_equal(
    shiny_runtime_estimate_seconds(list(
      timed_out = FALSE,
      bake_seconds = 0.8,
      seconds = 1,
      timeout_seconds = 1200
    )),
    1
  )
  expect_true(is.na(
    shiny_runtime_estimate_seconds(list(
      timed_out = FALSE,
      bake_seconds = NA_real_,
      seconds = NA_real_,
      timeout_seconds = 1200
    ))
  ))
  expect_true(is.na(
    shiny_runtime_estimate_seconds(list(
      timed_out = TRUE,
      bake_seconds = NA_real_,
      seconds = 1200,
      timeout_seconds = 1200
    ))
  ))
  expect_equal(
    shiny_runtime_estimate_seconds(list(
      timed_out = TRUE,
      bake_seconds = 45,
      seconds = 1200,
      timeout_seconds = 1200
    )),
    45
  )
})

test_that("format_run_duration_short covers second/minute/hour bands", {
  expect_match(format_run_duration_short(45), "seconds")
  expect_match(format_run_duration_short(120), "minute")
  expect_match(format_run_duration_short(7200), "hours")
})

test_that("format_live_run_estimate_gate distinguishes WZB block vs local warn", {
  block <- format_live_run_estimate_gate(900, 600, block = TRUE)
  warn <- format_live_run_estimate_gate(900, 600, block = FALSE)
  expect_match(block, "WZB Shiny live-run limit", fixed = TRUE)
  expect_match(block, "please run it locally", fixed = TRUE)
  expect_match(warn, "Long run warning", fixed = TRUE)
  expect_match(warn, "will continue", fixed = TRUE)
  expect_false(grepl("WZB", warn, fixed = TRUE))
})

test_that("shiny_display_action short-circuits when chrome says unavailable", {
  local_mocked_bindings(
    shiny_step_display_chrome = function(...) {
      list(
        displayable = FALSE,
        output_exists = FALSE,
        gap = list(kind = "padlock", message = "proprietary data unavailable"),
        incomplete = TRUE,
        entry = list(id = "fig_x"),
        message = "proprietary data unavailable"
      )
    },
    load_replication_for_display = function(...) {
      stop("should not load artifact when Display is greyed")
    },
    .package = "replicateEverything"
  )
  out <- shiny_display_action("10.0/example", "fig_x")
  expect_false(out$ok)
  expect_true(out$missing)
  expect_true(out$unavailable)
  expect_equal(out$source, "artifact")
  expect_match(out$message, "proprietary data unavailable", fixed = TRUE)
})

test_that("shiny_display_action loads artifact when displayable", {
  local_mocked_bindings(
    shiny_step_display_chrome = function(...) {
      list(
        displayable = TRUE,
        output_exists = TRUE,
        gap = list(kind = NULL),
        incomplete = FALSE,
        entry = list(id = "tab_1"),
        message = ""
      )
    },
    load_replication_for_display = function(...) {
      list(ok = TRUE, value = "<table></table>", raw = "<table></table>", source = "artifact")
    },
    resolve_replication_display = function(...) {
      list(ok = TRUE, value = "<table></table>")
    },
    .package = "replicateEverything"
  )
  out <- shiny_display_action("10.0/example", "tab_1")
  expect_true(out$ok)
  expect_equal(out$source, "artifact")
  expect_equal(out$value, "<table></table>")
})

test_that("shiny_run_action and run_live_display refuse when live_run is FALSE", {
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) {
      list(id = "tab_1", engine = "r", shiny_run = TRUE)
    },
    load_replication_for_display = function(...) {
      stop("should not live-run when live_run is FALSE")
    },
    .package = "replicateEverything"
  )
  withr::with_options(list(replicate_shiny.live_run = FALSE), {
    out <- shiny_run_action(
      "10.0/example",
      "tab_1",
      execute = TRUE,
      check_compatibility = FALSE
    )
    expect_false(isTRUE(out$ok_to_execute))
    expect_equal(out$gate, "live_run_engine")
    live <- run_live_display("10.0/example", "tab_1")
    expect_false(isTRUE(live$ok))
    expect_match(conditionMessage(live$error), "Live Run is disabled")
  })
})

test_that("shiny_run_action skips shiny_run: false without live execute", {
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) {
      list(id = "heavy", shiny_run = FALSE)
    },
    load_replication_for_display = function(...) {
      stop("should not live-run when shiny_run is false")
    },
    .package = "replicateEverything"
  )
  out <- shiny_run_action(
    "10.0/example",
    "heavy",
    check_compatibility = FALSE,
    on_wzb = FALSE,
    execute = TRUE
  )
  expect_false(out$ok)
  expect_false(out$ok_to_execute)
  expect_true(out$skipped)
  expect_equal(out$gate, "shiny_run")
  expect_match(out$message, "live run not available", fixed = TRUE)
})

test_that("shiny_run_action skips disabled Live Run engines", {
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) {
      list(id = "tab_1_stata", engine = "stata", shiny_run = TRUE)
    },
    load_replication_for_display = function(...) {
      stop("should not live-run when engine is disabled")
    },
    .package = "replicateEverything"
  )
  withr::with_options(list(
    replicate_shiny.live_run = TRUE,
    replicate_shiny.live_run_disable_engines = c("stata", "python")
  ), {
    out <- shiny_run_action(
      "10.0/example",
      "tab_1_stata",
      language = "stata",
      check_compatibility = FALSE,
      on_wzb = FALSE,
      execute = TRUE
    )
    expect_false(out$ok)
    expect_false(out$ok_to_execute)
    expect_true(out$skipped)
    expect_equal(out$gate, "live_run_engine")
    expect_match(out$message, "Stata steps", fixed = TRUE)
  })
})

test_that("shiny_run_action hard-blocks long estimates on WZB and soft-warns locally", {
  chrome <- list(
    displayable = TRUE,
    output_exists = TRUE,
    gap = list(kind = NULL),
    incomplete = FALSE,
    entry = list(id = "slow"),
    message = ""
  )
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) list(id = "slow", shiny_run = TRUE),
    shiny_step_display_chrome = function(...) chrome,
    check_study_compatibility = function(...) {
      list(ready = TRUE, message = "", error = NULL)
    },
    lookup_replication_audit_runtime = function(...) {
      list(
        available = TRUE,
        timed_out = TRUE,
        bake_seconds = 900,
        seconds = 20,
        timeout_seconds = 20,
        advice = ""
      )
    },
    load_replication_for_display = function(...) {
      list(ok = TRUE, value = "ok", raw = "ok", source = "live")
    },
    resolve_replication_display = function(...) {
      list(ok = TRUE, value = "ok")
    },
    .package = "replicateEverything"
  )

  wzb <- shiny_run_action(
    "10.0/example",
    "slow",
    on_wzb = TRUE,
    estimate_limit_seconds = 600,
    check_compatibility = TRUE,
    execute = FALSE
  )
  expect_false(wzb$ok_to_execute)
  expect_true(wzb$estimate_blocked)
  expect_equal(wzb$gate, "estimate")
  expect_match(wzb$message, "WZB", fixed = TRUE)

  local <- shiny_run_action(
    "10.0/example",
    "slow",
    on_wzb = FALSE,
    estimate_limit_seconds = 600,
    check_compatibility = TRUE,
    execute = TRUE
  )
  expect_true(local$ok)
  expect_true(local$ok_to_execute)
  expect_false(local$estimate_blocked)
  expect_match(local$long_run_warning, "Long run warning", fixed = TRUE)
})

test_that("shiny_run_action does not warn for a 1s run with a 1200s audit cap", {
  chrome <- list(
    displayable = TRUE,
    output_exists = TRUE,
    gap = list(kind = NULL),
    incomplete = FALSE,
    entry = list(id = "fast"),
    message = ""
  )
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) list(id = "fast", shiny_run = TRUE),
    shiny_step_display_chrome = function(...) chrome,
    check_study_compatibility = function(...) {
      list(ready = TRUE, message = "", error = NULL)
    },
    lookup_replication_audit_runtime = function(...) {
      list(
        available = TRUE,
        timed_out = FALSE,
        bake_seconds = NA_real_,
        seconds = 1,
        timeout_seconds = 1200,
        advice = "Expected time: typically seconds (last audit: 1s)."
      )
    },
    load_replication_for_display = function(...) {
      list(ok = TRUE, value = "ok", raw = "ok", source = "live")
    },
    resolve_replication_display = function(...) {
      list(ok = TRUE, value = "ok")
    },
    .package = "replicateEverything"
  )

  local <- shiny_run_action(
    "10.0/example",
    "fast",
    on_wzb = FALSE,
    estimate_limit_seconds = 600,
    check_compatibility = TRUE,
    execute = TRUE
  )
  expect_true(local$ok)
  expect_equal(local$estimate_seconds, 1)
  expect_false(isTRUE(local$estimate_blocked))
  expect_identical(as.character(local$long_run_warning), "")
  expect_false(grepl("20 minutes", as.character(local$long_run_warning), fixed = TRUE))

  wzb <- shiny_run_action(
    "10.0/example",
    "fast",
    on_wzb = TRUE,
    estimate_limit_seconds = 600,
    check_compatibility = TRUE,
    execute = FALSE
  )
  expect_true(wzb$ok_to_execute)
  expect_false(isTRUE(wzb$estimate_blocked))
  expect_equal(wzb$estimate_seconds, 1)
})

test_that("shiny_run_action scopes compatibility to the selected step engines", {
  seen <- NULL
  meta <- list(
    paper = list(doi = "10.0/example"),
    languages = c("r", "stata"),
    steps = list(
      list(id = "tab_1", group = "tab_1", engine = "r", type = "table", code = "code/tab_1.R", shiny_run = TRUE),
      list(id = "tab_1_stata", group = "tab_1", engine = "stata", type = "table", code = "code/tab_1.do", shiny_run = TRUE),
      list(id = "tab_1_stata_format", type = "format", parent = "tab_1_stata", code = "code/format_stata.R")
    )
  )
  local_mocked_bindings(
    get_replication_meta = function(...) meta,
    shiny_step_display_chrome = function(...) {
      list(
        displayable = TRUE,
        output_exists = TRUE,
        gap = list(kind = NULL),
        incomplete = FALSE,
        entry = list(id = "tab_1"),
        message = ""
      )
    },
    check_study_compatibility = function(..., engines = NULL) {
      seen <<- engines
      list(ready = TRUE, message = "", error = NULL)
    },
    lookup_replication_audit_runtime = function(...) {
      list(available = FALSE, timed_out = FALSE, seconds = 1, timeout_seconds = NA_real_)
    },
    .package = "replicateEverything"
  )
  out <- shiny_run_action(
    "10.0/example",
    "tab_1",
    language = "r",
    on_wzb = FALSE,
    check_compatibility = TRUE,
    execute = FALSE
  )
  expect_true(out$ok_to_execute)
  expect_equal(seen, "r")

  out_stata <- shiny_run_action(
    "10.0/example",
    "tab_1",
    language = "stata",
    on_wzb = FALSE,
    check_compatibility = TRUE,
    execute = FALSE
  )
  expect_true(out_stata$ok_to_execute)
  expect_equal(sort(seen), c("r", "stata"))
})

test_that("shiny_run_action uses compatibility message field when not ready", {
  local_mocked_bindings(
    get_replication_meta = function(...) list(paper = list(doi = "10.0/example")),
    find_replication_entry = function(...) list(id = "tab_1", shiny_run = TRUE),
    shiny_step_display_chrome = function(...) {
      list(
        displayable = TRUE,
        output_exists = TRUE,
        gap = list(kind = NULL),
        incomplete = FALSE,
        entry = list(id = "tab_1"),
        message = ""
      )
    },
    check_study_compatibility = function(...) {
      list(
        ready = FALSE,
        message = "PACKAGE HINT: missing foo",
        error = "PACKAGE HINT: missing foo"
      )
    },
    load_replication_for_display = function(...) {
      stop("should not live-run when compat fails")
    },
    .package = "replicateEverything"
  )
  out <- shiny_run_action(
    "10.0/example",
    "tab_1",
    on_wzb = FALSE,
    check_compatibility = TRUE,
    execute = TRUE
  )
  expect_false(out$ok)
  expect_equal(out$gate, "compat")
  expect_match(out$message, "PACKAGE HINT: missing foo", fixed = TRUE)
})

test_that("check_study_compatibility attaches message/error when not ready", {
  skip_if_not(
    exists("with_fixture_opts", mode = "function"),
    "fixture helpers unavailable"
  )
  with_fixture_opts({
    audit <- check_study_compatibility(fixture_doi(), materialize_study = FALSE)
    expect_s3_class(audit, "study_system_compatibility")
    expect_true("message" %in% names(audit))
    if (isTRUE(audit$ready)) {
      expect_equal(audit$message, "")
      expect_null(audit$error)
    } else {
      expect_true(nzchar(audit$message))
      expect_identical(audit$error, audit$message)
    }
  })
})
