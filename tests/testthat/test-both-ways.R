both_ways_fingerprint <- function(obj) {
  if (inherits(obj, "ggplot")) {
    n <- tryCatch(
      {
        built <- ggplot2::ggplot_build(obj)
        if (length(built$data)) nrow(built$data[[1]]) else NA_integer_
      },
      error = function(e) NA_integer_
    )
    return(list(
      kind = "ggplot",
      n = n,
      nlayers = length(obj$layers)
    ))
  }
  if (is.character(obj) && length(obj) == 1L) {
    return(list(
      kind = "html",
      nchar = nchar(obj),
      has_table = grepl("<table|<html|<!DOCTYPE", obj, ignore.case = TRUE)
    ))
  }
  if (is.data.frame(obj)) {
    return(list(
      kind = "table",
      nrow = nrow(obj),
      ncol = ncol(obj),
      names = names(obj)
    ))
  }
  list(kind = paste(class(obj), collapse = "/"), length = length(obj))
}

eval_printed_run <- function(study_root, step_id) {
  withr::with_dir(study_root, {
    withr::with_options(
      list(replicateEverything.quiet_get_code = TRUE),
      code <- get_code("local", step_id, mode = "run")
    )
    eval(
      parse(text = paste(code, collapse = "\n")),
      envir = new.env(parent = globalenv())
    )
  })
}

test_that("fixture printed R recipe and run_replication both succeed and match display fingerprints", {
  skip_if_not_installed("ggplot2")
  with_fixture_opts({
    study <- file.path(
      getOption("replicateEverything.study_folders_root"),
      "rep-10.9999-example"
    )
    skip_if_not(dir.exists(study), "fixture study repo missing")
    withr::with_dir(study, {
      for (id in c("tab_1", "fig_1")) {
        printed <- eval_printed_run(study, id)
        expect_false(is.null(printed))
        engine <- NULL
        invisible(utils::capture.output({
          engine <- run_replication("local", id, given = "parents", format = "if_available")
        }))
        expect_false(is.null(engine))
        expect_equal(
          both_ways_fingerprint(printed),
          both_ways_fingerprint(engine),
          info = paste("display fingerprint mismatch for", id)
        )
      }
    })
  })
})

test_that("transform both-ways compares the declared sink, not preview vs full", {
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "code"))
  dir.create(file.path(tmp, "data"))
  dir.create(file.path(tmp, "outputs"))
  writeLines(
    paste(c("x,y", paste(seq_len(8L), seq_len(8L) + 1L, sep = ",")), collapse = "\n"),
    file.path(tmp, "data", "example.csv")
  )
  writeLines(
    c(
      "make_analysis_data <- function(data) {",
      "  data$z <- data$x + data$y",
      "  data",
      "}"
    ),
    file.path(tmp, "code", "analysis_data.R")
  )
  writeLines(
    paste(
      "paper:",
      "  study_handle: both-ways-transform",
      "  title: Transform both ways",
      "  author: Demo, Test",
      "steps:",
      "  - id: analysis_data",
      "    type: transform",
      "    data: data/example.csv",
      "    code: code/analysis_data.R",
      "    outputs:",
      "      - outputs/analysis_data.rds",
      sep = "\n"
    ),
    file.path(tmp, "replication.yml")
  )
  sink <- file.path(tmp, "outputs", "analysis_data.rds")
  saveRDS(data.frame(x = 0, y = 0, z = 0), sink)
  withr::with_dir(tmp, {
    printed <- eval_printed_run(tmp, "analysis_data")
    expect_true(is.data.frame(printed))
    engine <- NULL
    invisible(utils::capture.output({
      engine <- run_replication("local", "analysis_data", given = "parents")
    }))
    expect_true(file.exists(sink))
    stored <- readRDS(sink)
    expect_equal(nrow(printed), nrow(stored))
    expect_equal(names(printed), names(stored))
    if (is.data.frame(engine)) {
      expect_lt(nrow(engine), nrow(stored))
    }
  })
})

test_that("Stata both-ways requires the engine; PATH_OK is a bake skip", {
  stata_root <- fixture_stata_study_root()
  skip_if_not(dir.exists(stata_root), "stata fixture missing")
  stata <- replicateEverything:::find_stata_executable()
  skip_if(
    is.null(stata),
    "Stata not installed; PATH_OK is a bake skip, not a both-ways pass"
  )
  tmp <- withr::local_tempdir()
  file.copy(stata_root, tmp, recursive = TRUE)
  copy_root <- file.path(tmp, basename(stata_root))
  with_fixture_stata_opts({
    printed <- replicateEverything:::check_printed_code(
      copy_root,
      yaml::read_yaml(file.path(copy_root, "replication.yml"))
    )
    printed_tab <- printed[printed$check == "printed_tab_1", , drop = FALSE]
    expect_true(nrow(printed_tab) == 1L)
    expect_true(printed_tab$passed[[1]])
    expect_false(grepl("Stata not installed", printed_tab$message[[1]], fixed = TRUE))
    withr::with_dir(copy_root, {
      engine <- NULL
      invisible(utils::capture.output({
        engine <- run_replication("local", "tab_1", language = "stata", given = "parents")
      }))
      expect_false(is.null(engine))
    })
  })
})

test_that("Python both-ways is a skip without an installed engine or fixture", {
  python <- tryCatch(
    replicateEverything:::find_python_executable(),
    error = function(e) NULL
  )
  skip_if(
    is.null(python),
    "Python not installed; PATH_OK is a bake skip, not a both-ways pass"
  )
  skip("No package Python fixture; both-ways stays unrun rather than PATH_OK")
})
