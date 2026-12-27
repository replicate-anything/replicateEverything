test_that("hosted Shiny disallows local study paths", {
  withr::with_options(list(replicate_shiny.hosted = TRUE), {
    expect_false(shiny_allow_local_study_paths())
    expect_error(
      resolve_doi_input("local", allow_local = shiny_allow_local_study_paths()),
      "DOI|registry|interpret|Enter"
    )
  })
  withr::with_options(list(replicate_shiny.hosted = FALSE), {
    expect_true(shiny_allow_local_study_paths())
  })
})

test_that("both Shiny apps gate local paths on hosted deployments", {
  pkg_app <- file.path(testthat::test_path(".."), "..", "inst", "shiny", "app.R")
  root_app <- file.path(testthat::test_path(".."), "..", "..", "app.R")
  skip_if_not(file.exists(pkg_app) && file.exists(root_app), "Shiny app sources missing")
  pkg_txt <- paste(readLines(pkg_app, warn = FALSE), collapse = "\n")
  root_txt <- paste(readLines(root_app, warn = FALSE), collapse = "\n")
  expect_true(grepl("shiny_allow_local_study_paths", pkg_txt, fixed = TRUE))
  expect_true(grepl("shiny_allow_local_study_paths", root_txt, fixed = TRUE))
})

test_that("PLOS ONE yaml-mapped study is not treated as package-backed", {
  study_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", "..", "rep-10.1371-journal.pone.0278337"),
    winslash = "/",
    mustWork = FALSE
  )
  skip_if_not(dir.exists(study_root), "PLOS ONE study repo missing")
  meta <- yaml::read_yaml(file.path(study_root, "replication.yml"))
  expect_equal(replicateEverything:::detect_study_kind_from_root(study_root), "folder")
  expect_true(yaml_meta_uses_file_code_paths(meta))
})
