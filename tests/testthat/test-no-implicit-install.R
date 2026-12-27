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

test_that("ensure_replication_package does not GitHub-install when maintainer path is off", {
  pkg <- "replicateEverythingNotARealStudyPkg"
  withr::with_options(
    list(
      replicateEverything.install_dependencies = FALSE,
      replicateEverything.use_sibling_packages = FALSE
    ),
    {
      expect_warning(
        ok <- ensure_replication_package(
          pkg,
          meta = list(
            repo = "example/not-a-real-study-package",
            paper = list(package = pkg, package_ref = "main")
          ),
          ctx = list(repo = "example/not-a-real-study-package")
        ),
        "do not install study packages"
      )
      expect_false(isTRUE(ok))
      expect_false(requireNamespace(pkg, quietly = TRUE))
    }
  )
})

test_that("install_replication_package_github does not upgrade dependencies", {
  src <- paste(deparse(install_replication_package_github), collapse = "\n")
  expect_match(src, 'upgrade\\s*=\\s*"never"', perl = TRUE)
  expect_false(grepl('upgrade\\s*=\\s*"always"', src, perl = TRUE))
})

test_that("Display, get_code, and list_replications do not enable GitHub install", {
  expect_false(isTRUE(getOption("replicateEverything.install_dependencies", FALSE)))
  # These APIs may warn when a package-backed study is unresolved; they must
  # not flip the maintainer install option.
  withr::with_options(
    list(replicateEverything.install_dependencies = FALSE),
    {
      try(list_replications("10.9999/example"), silent = TRUE)
      try(get_code("10.9999/example", "tab_1"), silent = TRUE)
      expect_false(allow_study_package_github_install())
    }
  )
})
