test_that("is_prep_entry does not treat figures as prep", {
  fig <- list(
    id = "fig_2",
    type = "figure",
    outputs = list("outputs/fig_2.png")
  )
  expect_false(replicateEverything:::is_prep_entry(fig))
})

test_that("is_prep_entry recognizes pipeline steps", {
  step <- list(
    id = "construct_analysis_dataset",
    type = "transform",
    outputs = list("data/processed/all_asperson_fulldata.dta")
  )
  expect_true(replicateEverything:::is_prep_entry(step))
})

test_that("format_function_name adds _stata suffix for Stata format scripts", {
  rep <- list(
    id = "tab_2",
    type = "table",
    engine = "stata",
    format = "code/helpers/format_stata.R"
  )
  expect_equal(
    replicateEverything:::format_function_name(rep),
    "format_tab_2_stata"
  )
})

test_that("ensure_replication_dependencies skips Stata SSC packages on entries", {
  rep <- list(
    id = "tab_1",
    engine = "stata",
    dependencies = c("reghdfe", "estout")
  )
  paper <- list(dependencies = c("haven"))
  expect_silent(
    replicateEverything:::ensure_replication_dependencies(
      rep,
      paper_meta = paper,
      install_missing = FALSE
    )
  )
  expect_error(
    replicateEverything:::ensure_replication_dependencies(
      list(id = "tab_1", engine = "r", dependencies = "not_a_real_pkg_xyz"),
      paper_meta = list(),
      install_missing = FALSE
    ),
    "Missing required replication dependencies"
  )
})

test_that("prep_steps_for_build selects required prep in DAG order", {
  meta <- list(
    steps = list(
      list(id = "step_a", type = "transform"),
      list(id = "step_b", type = "transform"),
      list(id = "step_c", type = "transform"),
      list(id = "fig_1", type = "figure", parents = list("step_c")),
      list(id = "tab_1", type = "table", parents = list("step_b", "step_a"))
    )
  )
  reps <- replicateEverything:::folder_display_replications(meta)
  steps <- replicateEverything:::prep_steps_for_build(meta, reps)
  expect_equal(
    sort(vapply(steps, function(x) x$id, character(1))),
    c("step_a", "step_b", "step_c")
  )
  all_steps <- replicateEverything:::prep_steps_for_build(meta, NULL)
  expect_length(all_steps, 3L)
})

test_that("prep_steps_for_build skips incomplete transforms", {
  meta <- list(
    steps = list(
      list(id = "macros", type = "transform"),
      list(
        id = "compute_mvpf_main",
        type = "transform",
        parents = list("macros")
      ),
      list(
        id = "compute_mvpf_main_mathematica",
        type = "transform",
        parents = list("macros"),
        incomplete = TRUE,
        requires_engine = "mathematica"
      ),
      list(
        id = "tab_1",
        type = "table",
        parents = list("compute_mvpf_main")
      )
    )
  )
  prep <- replicateEverything:::prep_steps_for_build(
    meta,
    replicateEverything:::folder_display_replications(meta)
  )
  ids <- vapply(prep, function(x) as.character(x$id), character(1))
  expect_true("compute_mvpf_main" %in% ids)
  expect_false("compute_mvpf_main_mathematica" %in% ids)
  all_prep <- replicateEverything:::prep_steps_for_build(meta, NULL)
  all_ids <- vapply(all_prep, function(x) as.character(x$id), character(1))
  expect_false("compute_mvpf_main_mathematica" %in% all_ids)
})

test_that("collect_required_prep_ids follows transitive parents", {
  meta <- list(
    steps = list(
      list(id = "step_a", type = "transform"),
      list(id = "step_b", type = "transform", parents = list("step_a")),
      list(id = "fig_1", type = "figure", parents = list("step_b"))
    )
  )
  ids <- replicateEverything:::collect_required_prep_ids(
    meta,
    replicateEverything:::folder_display_replications(meta)
  )
  expect_equal(ids, c("step_a", "step_b"))
})

test_that("python_dep_import_name strips specifiers and maps known names", {
  imp <- replicateEverything:::python_dep_import_name
  expect_equal(imp("pandas"), "pandas")
  expect_equal(imp("pandas>=1.5"), "pandas")
  expect_equal(imp("numpy==1.26.0"), "numpy")
  expect_equal(imp("scikit-learn"), "sklearn")
  expect_equal(imp("pillow"), "PIL")
  expect_equal(imp("opencv-python"), "cv2")
  expect_equal(imp("pyyaml"), "yaml")
  expect_equal(imp("beautifulsoup4"), "bs4")
  expect_equal(imp("requests[security]"), "requests")
  expect_equal(imp("some-dist ; python_version >= '3.9'"), "some_dist")
})

test_that("python_replication_deps merges entry and study-wide packages", {
  rep <- list(id = "fig_2", engine = "python", dependencies = c("matplotlib"))
  meta <- list(
    python_dependencies = c("pandas", "numpy"),
    paper = list()
  )
  deps <- replicateEverything:::python_replication_deps(rep, meta)
  expect_true(all(c("matplotlib", "pandas", "numpy") %in% deps))
})

test_that("sanitize_notebook_for_nbconvert adds missing stream name", {
  nb <- list(
    nbformat = 4L,
    nbformat_minor = 5L,
    metadata = list(),
    cells = list(
      list(
        cell_type = "code",
        metadata = list(),
        source = list("print('hi')\n"),
        outputs = list(
          list(
            output_type = "stream",
            text = list("hi\n")
          ),
          list(
            output_type = "stream",
            name = "stderr",
            text = list("warn\n")
          )
        )
      )
    )
  )
  src <- tempfile(fileext = ".ipynb")
  on.exit(unlink(src), add = TRUE)
  jsonlite::write_json(nb, src, pretty = TRUE, auto_unbox = TRUE, null = "null")
  out <- replicateEverything:::sanitize_notebook_for_nbconvert(src)
  on.exit(unlink(out), add = TRUE)
  expect_false(identical(normalizePath(out), normalizePath(src)))
  fixed <- jsonlite::fromJSON(out, simplifyVector = FALSE)
  expect_identical(fixed$cells[[1]]$outputs[[1]]$name, "stdout")
  expect_identical(fixed$cells[[1]]$outputs[[2]]$name, "stderr")
})

test_that("python_nbconvert_args keeps a .ipynb notebook path after sanitize", {
  src <- tempfile(fileext = ".ipynb")
  on.exit(unlink(src), add = TRUE)
  jsonlite::write_json(
    list(
      nbformat = 4L,
      nbformat_minor = 5L,
      metadata = list(),
      cells = list(
        list(
          cell_type = "code",
          metadata = list(),
          source = list("print(1)\n"),
          outputs = list(list(output_type = "stream", text = list("1\n")))
        )
      )
    ),
    src,
    pretty = TRUE,
    auto_unbox = TRUE,
    null = "null"
  )
  sanitized <- replicateEverything:::sanitize_notebook_for_nbconvert(src)
  on.exit(unlink(sanitized), add = TRUE)
  expect_true(grepl("\\.ipynb$", sanitized, ignore.case = TRUE))
  out_dir <- tempfile("nbconvert_out_")
  dir.create(out_dir)
  on.exit(unlink(out_dir, recursive = TRUE), add = TRUE)
  args <- replicateEverything:::python_nbconvert_args(
    notebook_path = sanitized,
    output_basename = "executed.ipynb",
    output_dir = out_dir
  )
  expect_true(length(args) >= 11L)
  last <- args[[length(args)]]
  expect_false(grepl("^['\"]|['\"]$", last))
  expect_true(grepl("\\.ipynb$", last, ignore.case = TRUE))
  expect_equal(
    normalizePath(last, winslash = "/", mustWork = FALSE),
    normalizePath(sanitized, winslash = "/", mustWork = FALSE)
  )
  expect_false(any(grepl("^['\"].*['\"]$", args)))
  # Regression: a missing notebook path leaves nbconvert with no input
  # and it prints --help.
  dropped <- args[-length(args)]
  expect_false(grepl("\\.ipynb$", dropped[[length(dropped)]], ignore.case = TRUE))
})
