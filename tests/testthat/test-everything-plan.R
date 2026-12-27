test_that("what=everything runs a shared ancestor once", {
  with_fixture_opts({
    fixtures_root <- getOption("replicateEverything.study_folders_root")
    skip_if_not(dir.exists(fixtures_root), "fixture study root missing")
    tmp <- file.path(fixtures_root, "rep-everything-once-tmp")
    unlink(tmp, recursive = TRUE, force = TRUE)
    dir.create(file.path(tmp, "code"), recursive = TRUE)
    dir.create(file.path(tmp, "outputs", "prep_a"), recursive = TRUE)
    withr::defer(unlink(tmp, recursive = TRUE, force = TRUE))

    writeLines(
      c(
        "make_prep_a <- function(data = NULL) {",
        "  root <- Sys.getenv('REPLICATE_STUDY_ROOT')",
        "  dir.create(file.path(root, 'outputs', 'prep_a'), recursive = TRUE, showWarnings = FALSE)",
        "  path <- file.path(root, 'outputs', 'prep_a', 'runs.txt')",
        "  cat('ran\\n', file = path, append = TRUE)",
        "  writeLines('ok', file.path(root, 'outputs', 'prep_a', 'data.csv'))",
        "  data.frame(x = 1)",
        "}",
        "make_tab_1 <- function(data = NULL) { data.frame(ok = 1) }",
        "make_fig_1 <- function(data = NULL) { data.frame(ok = 1) }"
      ),
      file.path(tmp, "code", "steps.R")
    )
    yaml::write_yaml(
      list(
        paper = list(
          study_handle = "everything-once-tmp",
          title = "Everything once",
          year = 2026,
          authors = "Test",
          materials = "folder"
        ),
        languages = list("r"),
        steps = list(
          list(
            id = "prep_a",
            type = "transform",
            label = "Prep A",
            code = "code/steps.R",
            outputs = list("outputs/prep_a/")
          ),
          list(
            id = "tab_1",
            type = "table",
            label = "Table 1",
            parents = list("prep_a"),
            code = "code/steps.R",
            outputs = list("outputs/tab_1.html")
          ),
          list(
            id = "fig_1",
            type = "figure",
            label = "Figure 1",
            parents = list("prep_a"),
            code = "code/steps.R",
            outputs = list("outputs/fig_1.png")
          )
        )
      ),
      file.path(tmp, "replication.yml")
    )

    withr::with_options(list(replicateEverything.quiet_run = TRUE), {
      invisible(capture.output({
        run_replication("everything-once-tmp", "everything", force = TRUE, format = FALSE)
      }))
    })
    runs <- readLines(file.path(tmp, "outputs", "prep_a", "runs.txt"), warn = FALSE)
    expect_equal(length(runs), 1L)
  })
})
