test_that("stata_runner_lines wraps the step do-file in capture noisily, not a bare do", {
  # Regression guard: a bare `do "<step>.do"` here means any uncaught runtime
  # error deep in a study's do-file chain pops a modal "Would you like the
  # batch job to continue?" dialog on Windows and hangs unattended/CI runs.
  lines <- replicateEverything:::stata_runner_lines("C:/study/code/tab_1.do", "C:/study")
  expect_true(any(grepl(
    'capture noisily nobreak do "C:/study/code/tab_1.do"', lines, fixed = TRUE
  )))
  expect_false(any(grepl(
    '^do "C:/study/code/tab_1.do"$', lines
  )))
  # Non-interactive preamble must be present before the study do-file.
  expect_true(any(grepl("set more off, permanently", lines, fixed = TRUE)))
  expect_true(any(grepl("pause off", lines, fixed = TRUE)))
  expect_true(any(grepl("nobreak do", lines, fixed = TRUE)))
  # Do not force varabbrev off - deposited scripts often rely on abbreviation.
  # Do not inject a sleep override - sleep is a Stata built-in and cannot be replaced.
  # The error must still surface in the log for stata_log_error() to find,
  # and the nested do's return code must be preserved / re-raised (not
  # silently converted to process exit 0 by `exit, clear STATA`).
  expect_true(any(grepl("REPLICATE_STEP_RC", lines, fixed = TRUE)))
  expect_true(any(grepl("display as error", lines, fixed = TRUE)))
  expect_true(any(grepl("exit `REPLICATE_STEP_RC'", lines, fixed = TRUE)))
  if (.Platform$OS.type == "windows") {
    expect_true(any(grepl("S_SHELL", lines, fixed = TRUE)))
    # Without a VBS path, runner falls back to PowerShell Hidden.
    expect_true(any(grepl("WindowStyle Hidden", lines, fixed = TRUE)))
    vbs <- tempfile(fileext = ".vbs")
    on.exit(unlink(vbs), add = TRUE)
    writeLines("WScript.Quit 0", vbs)
    lines_vbs <- replicateEverything:::stata_runner_lines(
      "C:/study/code/tab_1.do", "C:/study",
      hidden_shell_vbs = vbs
    )
    expect_true(any(grepl("wscript //nologo //B", lines_vbs, fixed = TRUE)))
    expect_true(any(grepl("re_hidden_shell|\\.vbs", lines_vbs)))
  } else {
    expect_false(any(grepl("S_SHELL", lines, fixed = TRUE)))
  }
})

test_that("stata_runner_lines still wires up staging dir globals", {
  staging <- tempfile("staging-")
  on.exit(unlink(staging, recursive = TRUE), add = TRUE)
  lines <- replicateEverything:::stata_runner_lines(
    "C:/study/code/tab_1.do", "C:/study",
    staging_dir = staging
  )
  expect_true(any(grepl("REPLICATE_STATA_RESULT", lines, fixed = TRUE)))
  expect_true(any(grepl('capture noisily nobreak do "C:/study/code/tab_1.do"', lines, fixed = TRUE)))
})

test_that("stata_runner_lines injects REPLICATE_RSCRIPT when provided", {
  rscript_path <- "C:/fake/Rscript.exe"
  lines <- replicateEverything:::stata_runner_lines(
    "C:/study/code/tab_1.do", "C:/study",
    rscript_path = rscript_path
  )
  injected <- replicateEverything:::stata_path_in_do(rscript_path)
  expect_true(any(grepl(
    sprintf("global REPLICATE_RSCRIPT \"%s\"", injected),
    lines,
    fixed = TRUE
  )))
})

test_that("find_rscript_for_stata returns a usable path when Rscript exists", {
  hit <- replicateEverything:::find_rscript_for_stata()
  skip_if_not(nzchar(Sys.which("Rscript")) || nzchar(Sys.which("Rscript.exe")))
  expect_true(nzchar(hit))
  expect_true(file.exists(hit))
})

test_that("stata_deps_install_lines_from_packages never emits a bare ssc install", {
  # Same dialog risk as stata_runner_lines() but for maintainer-only install
  # scripts: a network hiccup mid-install must not leave Stata "interrupted".
  lines <- replicateEverything:::stata_deps_install_lines_from_packages(c("reghdfe", "estout"))
  bare_installs <- grep("(^|\\s)ssc install", lines, value = TRUE)
  bare_installs <- bare_installs[!grepl("cap(ture)?\\s+(noisily\\s+)?ssc install", bare_installs)]
  expect_length(bare_installs, 0)
})

test_that("get_replication_meta merges stata_packages for folder-backed stub", {
  with_fixture_stata_opts({
    meta <- get_replication_meta(fixture_stata_doi())
    expect_equal(
      as.character(meta$stata_packages),
      "estout"
    )
    expect_equal(meta$languages[[1]], "stata")
    expect_true(length(meta$steps %|na|% list()) > 0L)
  })
})

test_that("auto_detect_monorepo_root finds sibling registry", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  testthat::skip_if_not(
    file.exists(file.path(monorepo_root, "registry", "index.csv")),
    "monorepo registry missing"
  )
  detected <- auto_detect_monorepo_root()
  testthat::expect_equal(detected, monorepo_root)
})

test_that("get_replication_meta finds local Stata study from fixture registry", {
  with_fixture_stata_opts({
    meta <- get_replication_meta(fixture_stata_doi())
    reps <- folder_display_replications(meta)
    expect_true(length(reps) > 0L)
    tab1 <- reps[vapply(reps, function(x) identical(x$id, "tab_1"), logical(1))]
    expect_length(tab1, 1L)
    expect_equal(tab1[[1]]$engine[[1]], "stata")
  })
})

test_that("stata_deps_install_targets generates install from stata_packages", {
  study <- fixture_stata_study_root()
  meta <- fixture_stata_meta()
  targets <- replicateEverything:::stata_deps_install_targets(study, meta = meta)
  expect_true(targets$generated)
  expect_equal(targets$packages, "estout")
  expect_true(file.exists(targets$scripts[[1]]))
  lines <- readLines(targets$scripts[[1]], warn = FALSE)
  expect_true(any(grepl("ssc install estout", lines)))
})

test_that("stata_deps_probe_lines_from_packages checks commands and reghdfe stack", {
  lines <- replicateEverything:::stata_deps_probe_lines_from_packages(c("ivreg2", "estout"))
  expect_true(any(grepl("which ivreg2", lines)))
  expect_true(any(grepl("which eststo", lines)))
  reghdfe_lines <- replicateEverything:::stata_deps_probe_lines_from_packages(
    c("ftools", "reghdfe", "estout")
  )
  expect_true(any(grepl("which require", reghdfe_lines)))
  expect_true(any(grepl("noi reghdfe", reghdfe_lines)))
})

test_that("install_stata_dependencies probes only when install_stata_deps is FALSE", {
  study <- tempfile("study-")
  dir.create(study, recursive = TRUE)
  on.exit(unlink(study, recursive = TRUE), add = TRUE)
  withr::local_options(list(replicateEverything.install_stata_deps = FALSE))
  expect_silent(
    replicateEverything:::install_stata_dependencies(
      study,
      install_deps = TRUE
    )
  )
})

test_that("stata_dependencies_satisfied returns NA without probe config", {
  expect_true(is.na(
    replicateEverything:::stata_dependencies_satisfied(tempdir(), meta = list())
  ))
})

test_that("stata_dependencies_satisfied returns TRUE when generated probe passes", {
  skip_if(is.null(replicateEverything:::find_stata_executable()), "Stata not installed")
  study <- fixture_stata_study_root()
  meta <- fixture_stata_meta()
  probe_ok <- replicateEverything:::stata_dependencies_satisfied(
    study,
    timeout = 180L,
    meta = meta
  )
  if (!isTRUE(probe_ok)) {
    skip("estout/eststo not installed in Stata (expected on maintainer machines)")
  }
  expect_true(probe_ok)
})

test_that("stata_log_suggests_missing_dependency detects SSC install prompts", {
  text <- "install it:\n - install from SSC\nr(9);"
  expect_true(replicateEverything:::stata_log_suggests_missing_dependency(text))
})

test_that("stata_dependency_hint points to study replication.yml not hardcoded SSC", {
  study <- fixture_stata_study_root()
  meta <- fixture_stata_meta()
  text <- "unrecognized command: foo\nr(199);"
  hint <- replicateEverything:::stata_dependency_hint(
    text,
    study_root = study,
    meta = meta
  )
  expect_true(grepl("replication.yml", hint))
  expect_true(grepl("stata_packages", hint))
  expect_false(grepl("ssc install reghdfe", hint))
})

test_that("replication_engine detects Stata entries", {
  rep <- list(
    id = "tab_1",
    engine = "stata",
    code = "code/tab_1.do"
  )
  expect_equal(replication_engine(rep), "stata")
  expect_true(is_stata_replication(rep))

  r_rep <- list(id = "fig_1", code = "code/fig_1.R")
  expect_equal(replication_engine(r_rep), "r")
  expect_false(is_stata_replication(r_rep))

  do_rep <- list(id = "tab_1", code = "code/tab_1.do")
  expect_equal(replication_engine(do_rep), "stata")
})

test_that("get_code includes stata_source for Stata fixture study", {
  with_fixture_stata_opts({
    code <- get_code(fixture_stata_doi(), "tab_1")
    expect_true(any(grepl("esttab", code, fixed = TRUE)))
    expect_true(any(grepl("ANALYSIS", code, fixed = TRUE)))
  })
})

test_that("get_code includes stata_source for monorepo Stata study (integration)", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  study_dir <- file.path(monorepo_root, "rep-10.1596-1813-9450-10626")
  testthat::skip_if_not(dir.exists(study_dir), "Stata study repo missing")

  withr::local_options(list(
    replicateEverything.registry_root = file.path(monorepo_root, "registry"),
    replicateEverything.study_folders_root = monorepo_root,
    replicateEverything.use_sibling_packages = TRUE
  ))

  code <- get_code("10.1596/1813-9450-10626", "tab_1")
  testthat::expect_true(any(grepl("esttab", code, fixed = TRUE)))
  testthat::expect_true(any(grepl("ANALYSIS", code, fixed = TRUE)))
  testthat::expect_true(any(grepl("summ", code, fixed = TRUE) | grepl("esttab", code, fixed = TRUE)))
})

test_that("study_folder_map_keys includes registry and repo aliases", {
  meta <- list(
    paper = list(
      doi = "https://doi.org/10.1596/1813-9450-10626",
      study_folder = "rep-10.1596-1813-9450-10626"
    ),
    repo = "replicate-anything/rep-10.1596-1813-9450-10626"
  )
  ctx <- list(
    doi = "10.1596/1813-9450-10626",
    folder = "10.1596_1813-9450-10626"
  )
  keys <- study_folder_map_keys(meta, ctx)
  expect_true("10.1596_1813-9450-10626" %in% keys)
  expect_true("rep-10.1596-1813-9450-10626" %in% keys)
})

test_that("lookup_study_folders_option matches rep-* alias for fixture study", {
  study_dir <- fixture_stata_study_root()
  meta <- fixture_stata_meta()
  ctx <- paper_context(fixture_stata_doi())

  withr::local_options(list(
    replicateEverything.study_folders = list(
      "rep-10.9999-stata" = study_dir
    ),
    replicateEverything.use_sibling_packages = FALSE,
    replicateEverything.study_folders_root = NULL
  ))

  resolved <- lookup_study_folders_option(meta, ctx)
  expect_equal(
    normalizePath(resolved, winslash = "/", mustWork = FALSE),
    normalizePath(study_dir, winslash = "/", mustWork = FALSE)
  )
})

test_that("stata_result_path accepts list and character paths", {
  smcl <- tempfile(fileext = ".smcl")
  writeLines("test", smcl)
  on.exit(unlink(smcl), add = TRUE)

  expect_equal(
    stata_result_path(list(output_path = smcl)),
    smcl
  )
  expect_equal(stata_result_path(smcl), smcl)

  normalized <- normalize_stata_result_object(smcl)
  expect_true(inherits(normalized, "stata_replication_result"))
  expect_equal(normalized$output_path, smcl)
})

test_that("materialize_folder_study_from_github caches public study repo", {
  testthat::skip_on_cran()
  testthat::skip_if_offline()

  cache_root <- tempfile("study-cache-")
  on.exit(unlink(cache_root, recursive = TRUE), add = TRUE)
  withr::local_options(list(replicateEverything.study_cache_root = cache_root))

  path <- materialize_folder_study_from_github(
    "replicate-anything/rep-10.1596-1813-9450-10626",
    "main"
  )
  expect_true(dir.exists(path))
  expect_true(file.exists(file.path(path, "replication.yml")))
  sha <- study_cache_recorded_sha(path)
  if (is.na(sha)) {
    api_sha <- replicateEverything:::github_remote_sha(
      "replicate-anything/rep-10.1596-1813-9450-10626",
      "main"
    )
    skip_if(is.na(api_sha), "GitHub API did not return a commit SHA")
  }
  expect_false(is.na(sha))
  expect_true(grepl(tolower(sha), gsub("\\\\", "/", path), fixed = TRUE))
  expect_false(study_cache_is_unverified(path))
  expect_equal(
    materialize_folder_study_from_github(
      "replicate-anything/rep-10.1596-1813-9450-10626",
      "main"
    ),
    path
  )
})

test_that("replication_code_language_for reads fixture study metadata", {
  with_fixture_stata_opts({
    expect_equal(
      replication_code_language_for(fixture_stata_doi(), "tab_1"),
      "stata"
    )
  })
})
