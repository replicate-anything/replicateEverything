write_transform_fixture <- function(tmp, fail = FALSE) {
  dir.create(file.path(tmp, "code"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(tmp, "outputs"), recursive = TRUE, showWarnings = FALSE)
  body <- if (isTRUE(fail)) {
    c(
      "make_prep_data <- function(data = NULL) {",
      "  stop('transform failed')",
      "}"
    )
  } else {
    c(
      "make_prep_data <- function(data = NULL) {",
      "  data.frame(value = 2L)",
      "}"
    )
  }
  writeLines(body, file.path(tmp, "code", "prep_data.R"))
  yaml::write_yaml(
    list(
      paper = list(
        study_handle = "transform-atomic-tmp",
        title = "Transform atomic",
        year = 2026,
        authors = "Test",
        materials = "folder"
      ),
      languages = list("r"),
      steps = list(
        list(
          id = "prep_data",
          type = "transform",
          label = "Prep",
          code = "code/prep_data.R",
          outputs = list("outputs/prep_data.rds")
        )
      )
    ),
    file.path(tmp, "replication.yml")
  )
}

test_that("forced transform recompute replaces declared rds atomically", {
  with_fixture_opts({
    fixtures_root <- getOption("replicateEverything.study_folders_root")
    skip_if_not(dir.exists(fixtures_root), "fixture study root missing")
    tmp <- file.path(fixtures_root, "rep-transform-atomic-tmp")
    unlink(tmp, recursive = TRUE, force = TRUE)
    write_transform_fixture(tmp, fail = FALSE)
    saveRDS(data.frame(value = 1L), file.path(tmp, "outputs", "prep_data.rds"))
    withr::defer(unlink(tmp, recursive = TRUE, force = TRUE))

    withr::with_options(list(replicateEverything.quiet_run = TRUE), {
      invisible(capture.output({
        run_replication("transform-atomic-tmp", "prep_data", force = TRUE, format = FALSE)
      }))
    })
    got <- readRDS(file.path(tmp, "outputs", "prep_data.rds"))
    expect_equal(got$value, 2L)
    expect_false(file.exists(file.path(tmp, "outputs", paste0("prep_data.rds.stale-", Sys.getpid()))))
  })
})

test_that("forced transform keeps an rds the step wrote and returned as a path", {
  with_fixture_opts({
    fixtures_root <- getOption("replicateEverything.study_folders_root")
    skip_if_not(dir.exists(fixtures_root), "fixture study root missing")
    tmp <- file.path(fixtures_root, "rep-transform-path-return-tmp")
    unlink(tmp, recursive = TRUE, force = TRUE)
    dir.create(file.path(tmp, "code"), recursive = TRUE, showWarnings = FALSE)
    dir.create(file.path(tmp, "outputs"), recursive = TRUE, showWarnings = FALSE)
    writeLines(
      c(
        "make_prep_data <- function(data = NULL) {",
        "  out_path <- file.path(\"outputs\", \"prep_data.rds\")",
        "  saveRDS(data.frame(value = 3L), out_path)",
        "  out_path",
        "}"
      ),
      file.path(tmp, "code", "prep_data.R")
    )
    yaml::write_yaml(
      list(
        paper = list(
          study_handle = "transform-path-return-tmp",
          title = "Transform path return",
          year = 2026,
          authors = "Test",
          materials = "folder"
        ),
        languages = list("r"),
        steps = list(
          list(
            id = "prep_data",
            type = "transform",
            label = "Prep",
            code = "code/prep_data.R",
            outputs = list("outputs/prep_data.rds")
          )
        )
      ),
      file.path(tmp, "replication.yml")
    )
    saveRDS(data.frame(value = 1L), file.path(tmp, "outputs", "prep_data.rds"))
    withr::defer(unlink(tmp, recursive = TRUE, force = TRUE))

    withr::with_options(list(replicateEverything.quiet_run = TRUE), {
      invisible(capture.output({
        run_replication("transform-path-return-tmp", "prep_data", force = TRUE, format = FALSE)
      }))
    })
    got <- readRDS(file.path(tmp, "outputs", "prep_data.rds"))
    expect_true(is.data.frame(got))
    expect_equal(got$value, 3L)
  })
})

test_that("failed forced transform does not present the old rds as fresh", {
  with_fixture_opts({
    fixtures_root <- getOption("replicateEverything.study_folders_root")
    skip_if_not(dir.exists(fixtures_root), "fixture study root missing")
    tmp <- file.path(fixtures_root, "rep-transform-atomic-fail-tmp")
    unlink(tmp, recursive = TRUE, force = TRUE)
    write_transform_fixture(tmp, fail = TRUE)
    saveRDS(data.frame(value = 1L), file.path(tmp, "outputs", "prep_data.rds"))
    withr::defer(unlink(tmp, recursive = TRUE, force = TRUE))

    expect_error(
      run_replication("transform-atomic-fail-tmp", "prep_data", force = TRUE, format = FALSE),
      "transform failed"
    )
    expect_false(file.exists(file.path(tmp, "outputs", "prep_data.rds")))
  })
})
