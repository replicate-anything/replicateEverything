test_that("study-package GitHub install is off unless maintainer option is set", {
  withr::with_options(
    list(replicateEverything.install_dependencies = FALSE),
    expect_false(allow_study_package_github_install())
  )
  withr::with_options(
    list(replicateEverything.install_dependencies = TRUE),
    expect_true(allow_study_package_github_install())
  )
})

test_that("install_replication_package_github does not upgrade dependencies", {
  src <- paste(deparse(install_replication_package_github), collapse = "\n")
  expect_match(src, 'upgrade\\s*=\\s*"never"', perl = TRUE)
  expect_false(grepl('upgrade\\s*=\\s*"always"', src, perl = TRUE))
})

test_that("Display, get_code, and list_replications do not enable GitHub install", {
  expect_false(isTRUE(getOption("replicateEverything.install_dependencies", FALSE)))
  withr::with_options(
    list(replicateEverything.install_dependencies = FALSE),
    {
      try(list_replications("10.9999/example"), silent = TRUE)
      try(get_code("10.9999/example", "tab_1"), silent = TRUE)
      expect_false(allow_study_package_github_install())
    }
  )
})

test_that("mock installer is never called on Display, Code, or list", {
  called <- FALSE
  testthat::with_mocked_bindings(
    try_install_replication_package_github = function(...) {
      called <<- TRUE
      FALSE
    },
    .package = "replicateEverything",
    {
      try(list_replications("10.9999/example"), silent = TRUE)
      try(get_code("10.9999/example", "tab_1"), silent = TRUE)
      try(
        replicateEverything:::resolve_replication_display(
          "10.9999/example",
          "tab_1",
          "<table></table>",
          source = "artifact"
        ),
        silent = TRUE
      )
    }
  )
  expect_false(called)
})
