test_that("resolve_index_study_location falls back when doi is blank", {
  row <- data.frame(
    folder = "rep-10.1017-S0003055403000534--alt-1",
    handle = "rep-10.1017-S0003055403000534--alt-1",
    doi = "",
    stringsAsFactors = FALSE
  )
  expect_equal(
    replicateEverything:::resolve_index_study_location(row),
    "rep-10.1017-S0003055403000534--alt-1"
  )
})

test_that("resolve_index_study_location works for one-row tibble slices", {
  skip_if_not_installed("tibble")
  idx <- tibble::tibble(
    folder = "10.1017S0003055403000534",
    handle = "10.1017S0003055403000534",
    doi = "10.1017/s0003055403000534",
    repo = "replicate-anything/rep-10.1017-S0003055403000534"
  )
  row <- idx[1, , drop = FALSE]
  expect_equal(
    replicateEverything:::resolve_index_study_location(row),
    "10.1017/s0003055403000534"
  )
})

test_that("install_registry_dependencies does not treat blank index doi as local cwd", {
  row <- data.frame(
    folder = "rep-10.1017-S0003055403000534--alt-1",
    handle = "rep-10.1017-S0003055403000534--alt-1",
    doi = "",
    repo = "replicate-anything/rep-10.1017-S0003055403000534--alt-1",
    stringsAsFactors = FALSE
  )
  idx <- rbind(
    data.frame(
      folder = "10.1017S0003055403000534",
      handle = "10.1017S0003055403000534",
      doi = "10.1017/s0003055403000534",
      repo = "replicate-anything/rep-10.1017-S0003055403000534",
      stringsAsFactors = FALSE
    ),
    row
  )
  install_calls <- list()
  stub_load_index <- function() idx
  stub_install_study <- function(
    location,
    registry_root = NULL,
    repo = NULL,
    folder = NULL,
    from_registry_index = FALSE,
    engines = NULL
  ) {
    install_calls[[length(install_calls) + 1L]] <<- list(
      location = location,
      registry_root = registry_root,
      repo = repo,
      folder = folder,
      from_registry_index = from_registry_index,
      engines = engines
    )
    invisible(TRUE)
  }
  local_mocked_bindings(
    load_index = stub_load_index,
    install_study_dependencies = stub_install_study,
    .package = "replicateEverything"
  )
  out <- install_registry_dependencies(verbose = FALSE)
  expect_length(install_calls, 2L)
  expect_equal(install_calls[[1L]]$location, "10.1017/s0003055403000534")
  expect_true(install_calls[[1L]]$from_registry_index)
  expect_equal(install_calls[[2L]]$location, "rep-10.1017-S0003055403000534--alt-1")
  expect_true(install_calls[[2L]]$from_registry_index)
  expect_true(out[["rep-10.1017-S0003055403000534--alt-1"]]$ok)
})

test_that("install_registry_dependencies reports row context on failure", {
  idx <- data.frame(
    folder = "10.1017S0003055403000534",
    handle = "10.1017S0003055403000534",
    doi = "10.1017/s0003055403000534",
    repo = "replicate-anything/rep-10.1017-S0003055403000534",
    stringsAsFactors = FALSE
  )
  local_mocked_bindings(
    load_index = function() idx,
    install_study_dependencies = function(...) {
      stop("stub failure", call. = FALSE)
    },
    .package = "replicateEverything"
  )
  expect_warning(
    out <- install_registry_dependencies(verbose = FALSE),
    "Dependency install failed"
  )
  expect_false(out[["10.1017/s0003055403000534"]]$ok)
  expect_match(
    out[["10.1017/s0003055403000534"]]$error,
    "Registry row 1/1"
  )
  expect_match(
    out[["10.1017/s0003055403000534"]]$error,
    "location: 10.1017/s0003055403000534"
  )
})

test_that("from_registry_index rejects blank location without cwd lookup", {
  withr::local_tempdir()
  expect_error(
    replicateEverything:::prepare_doi_for_replication("", allow_local = FALSE),
    "Registry bulk install"
  )
})

test_that("maintainer_dependency_hint mentions install functions", {
  hint <- maintainer_dependency_hint("10.1017/S0003055426101749")
  expect_type(hint, "character")
  expect_match(hint, "install_dependencies")
  expect_match(hint, "everywhere")
  expect_match(hint, "check_study_compatibility")
  expect_match(hint, "Renviron")
})

test_that("check_study_compatibility wraps study audit", {
  with_fixture_stata_opts({
    audit <- check_study_compatibility(fixture_stata_doi(), materialize_study = TRUE)
    expect_s3_class(audit, "study_system_compatibility")
    expect_equal(audit$languages, "stata")
  })
})

test_that("assert_study_ready_for_replication stops with hint when R deps missing", {
  meta <- list(
    paper = list(dependencies = list("__not_a_real_pkg_xyz__")),
    steps = list(list(id = "tab_1", engine = "r", type = "table", code = "code/tab_1.R")),
    languages = "r"
  )
  expect_error(
    replicateEverything:::assert_study_ready_for_replication(
      "10.9999/test",
      meta = meta,
      install_deps = FALSE
    ),
    "install_dependencies"
  )
})

test_that("step_live_run_engines covers the selected step and its format child", {
  meta <- list(
    languages = c("r", "stata"),
    steps = list(
      list(id = "tab_1", group = "tab_1", engine = "r", type = "table", code = "code/tab_1.R"),
      list(id = "tab_1_format", type = "format", parent = "tab_1", code = "code/tab_1.R"),
      list(id = "tab_1_stata", group = "tab_1", engine = "stata", type = "table", code = "code/tab_1.do"),
      list(id = "tab_1_stata_format", type = "format", parent = "tab_1_stata", code = "code/format_stata.R")
    )
  )
  expect_equal(
    replicateEverything:::step_live_run_engines(meta, "tab_1", language = "r"),
    "r"
  )
  expect_equal(
    sort(replicateEverything:::step_live_run_engines(meta, "tab_1", language = "stata")),
    c("r", "stata")
  )
})

test_that("evaluate_study_compatibility scopes a missing Stata install to Stata runs", {
  meta <- list(
    paper = list(dependencies = list("stats")),
    languages = c("r", "stata"),
    steps = list(
      list(id = "tab_1", engine = "r", type = "table", code = "code/tab_1.R"),
      list(id = "tab_1_stata", engine = "stata", type = "table", code = "code/tab_1.do")
    )
  )
  local_mocked_bindings(
    find_stata_executable = function(...) NULL,
    .package = "replicateEverything"
  )
  full <- replicateEverything:::evaluate_study_compatibility(
    meta,
    ctx = list(),
    do_materialize = FALSE
  )
  expect_false(isTRUE(full$ready))
  r_only <- replicateEverything:::evaluate_study_compatibility(
    meta,
    ctx = list(),
    do_materialize = FALSE,
    engines = "r"
  )
  expect_true(isTRUE(r_only$ready))
  expect_null(r_only$dependencies$stata)
  stata_only <- replicateEverything:::evaluate_study_compatibility(
    meta,
    ctx = list(),
    do_materialize = FALSE,
    engines = "stata"
  )
  expect_false(isTRUE(stata_only$ready))
  expect_equal(stata_only$dependencies$stata$missing, "Stata executable")
})

test_that("assert_study_ready scopes engines so missing Stata does not block R", {
  meta <- list(
    paper = list(dependencies = list("stats")),
    languages = c("r", "stata"),
    steps = list(
      list(id = "tab_1", engine = "r", type = "table", code = "code/tab_1.R"),
      list(id = "tab_1_stata", engine = "stata", type = "table", code = "code/tab_1.do")
    )
  )
  # No Stata on PATH / STATA unset: full-study assert fails.
  old_stata <- Sys.getenv("STATA", unset = NA)
  on.exit({
    if (is.na(old_stata)) Sys.unsetenv("STATA") else Sys.setenv(STATA = old_stata)
  }, add = TRUE)
  Sys.unsetenv("STATA")
  expect_error(
    replicateEverything:::assert_study_ready_for_replication(
      "10.9999/test-r-stata",
      meta = meta,
      install_deps = FALSE,
      engines = NULL
    ),
    "install_dependencies|Stata",
    perl = TRUE
  )
  # R-only scope should pass when R deps are available.
  expect_silent(
    replicateEverything:::assert_study_ready_for_replication(
      "10.9999/test-r-stata",
      meta = meta,
      install_deps = FALSE,
      engines = "r"
    )
  )
})

fixture_example_study_root <- function() {
  normalizePath(
    file.path(testthat::test_path(".."), "fixtures", "rep-10.9999-example"),
    winslash = "/",
    mustWork = FALSE
  )
}

mock_install_engine_helpers <- function(calls_env) {
  local_mocked_bindings(
    paper_context = function(...) list(),
    install_study_r_packages = function(...) {
      calls_env$calls <- c(calls_env$calls, "r")
      invisible(TRUE)
    },
    install_study_python_packages = function(...) {
      calls_env$calls <- c(calls_env$calls, "python")
      invisible(TRUE)
    },
    install_study_stata_packages = function(...) {
      calls_env$calls <- c(calls_env$calls, "stata")
      invisible(TRUE)
    },
    .package = "replicateEverything",
    .env = parent.frame()
  )
}

test_that("normalize_install_dependency_engines accepts vectors and julia", {
  expect_equal(
    replicateEverything:::normalize_install_dependency_engines(NULL),
    c("r", "python", "stata")
  )
  expect_equal(
    replicateEverything:::normalize_install_dependency_engines("all"),
    c("r", "python", "stata")
  )
  expect_equal(
    replicateEverything:::normalize_install_dependency_engines("R"),
    "r"
  )
  expect_equal(
    replicateEverything:::normalize_install_dependency_engines(
      c("R", "Stata", "Python", "Julia")
    ),
    c("r", "stata", "python", "julia")
  )
  expect_error(
    replicateEverything:::normalize_install_dependency_engines("matlab"),
    "Unknown engine"
  )
})

test_that("install_dependencies engines = 'r' skips python and stata helpers", {
  skip_if_not(dir.exists(fixture_example_study_root()), "example fixture missing")
  calls_env <- new.env(parent = emptyenv())
  calls_env$calls <- character(0)
  mock_install_engine_helpers(calls_env)
  suppressMessages(
    install_dependencies(fixture_example_study_root(), engines = "r")
  )
  expect_equal(calls_env$calls, "r")
})

test_that("install_dependencies default still attempts all current engines", {
  skip_if_not(dir.exists(fixture_example_study_root()), "example fixture missing")
  calls_env <- new.env(parent = emptyenv())
  calls_env$calls <- character(0)
  mock_install_engine_helpers(calls_env)
  suppressMessages(install_dependencies(fixture_example_study_root()))
  expect_equal(calls_env$calls, c("r", "python", "stata"))
})

test_that("install_dependencies accepts a multi-engine vector", {
  skip_if_not(dir.exists(fixture_example_study_root()), "example fixture missing")
  calls_env <- new.env(parent = emptyenv())
  calls_env$calls <- character(0)
  mock_install_engine_helpers(calls_env)
  expect_message(
    install_dependencies(
      fixture_example_study_root(),
      engines = c("r", "stata", "python", "julia")
    ),
    "skipping julia"
  )
  expect_equal(calls_env$calls, c("r", "python", "stata"))
})

test_that("install_dependencies errors on an invalid engine name", {
  expect_error(
    install_dependencies(".", engines = "matlab"),
    "Unknown engine"
  )
})

test_that("install_dependencies everywhere passes engines through", {
  idx <- data.frame(
    folder = "10.9999_example",
    handle = "fixture-paper",
    doi = "10.9999/example",
    repo = "replicate-anything/rep-10.9999-example",
    stringsAsFactors = FALSE
  )
  seen <- NULL
  local_mocked_bindings(
    load_index = function() idx,
    install_study_dependencies = function(..., engines = NULL) {
      seen <<- engines
      invisible(TRUE)
    },
    .package = "replicateEverything"
  )
  suppressMessages(
    install_dependencies("everywhere", engines = "r", verbose = FALSE)
  )
  expect_equal(seen, "r")
})

test_that("stata search paths include Stata 19", {
  bins <- replicateEverything:::stata_executable_candidates()
  expect_true(any(grepl("Stata19|stata19", bins)))
})

test_that("find_stata_executable respects STATA env var", {
  fake <- tempfile(fileext = ".exe")
  on.exit(unlink(fake), add = TRUE)
  writeLines("stub", fake)
  old <- Sys.getenv("STATA", unset = NA)
  on.exit({
    if (is.na(old)) Sys.unsetenv("STATA") else Sys.setenv(STATA = old)
  }, add = TRUE)
  Sys.setenv(STATA = fake)
  expect_equal(
    replicateEverything:::find_stata_executable(),
    normalizePath(fake, winslash = "/", mustWork = FALSE)
  )
})
