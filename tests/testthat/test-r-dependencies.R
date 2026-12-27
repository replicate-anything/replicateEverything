test_that("parse_r_dependency_item treats strings as CRAN", {
  spec <- replicateEverything:::parse_r_dependency_item("ggplot2")
  expect_equal(spec$name, "ggplot2")
  expect_equal(spec$source, "cran")
})

test_that("parse_r_dependency_item accepts github and url maps", {
  gh <- replicateEverything:::parse_r_dependency_item(
    list(name = "excheckr", github = "owner/excheckr")
  )
  expect_equal(gh$source, "github")
  expect_equal(gh$github, "owner/excheckr")

  url <- replicateEverything:::parse_r_dependency_item(
    list(name = "localpkg", url = "https://example.com/localpkg_1.0.tar.gz")
  )
  expect_equal(url$source, "url")
  expect_equal(url$url, "https://example.com/localpkg_1.0.tar.gz")

  alias <- replicateEverything:::parse_r_dependency_item(
    list(package = "excheckr", github = "owner/excheckr")
  )
  expect_equal(alias$name, "excheckr")
})

test_that("parse_r_dependency_item rejects invalid maps", {
  expect_error(
    replicateEverything:::parse_r_dependency_item(list(github = "owner/repo")),
    "must include name"
  )
  expect_error(
    replicateEverything:::parse_r_dependency_item(
      list(name = "x", github = "a/b", url = "https://example.com/x.tar.gz")
    ),
    "both github: and url:"
  )
})

test_that("parse_r_dependency_specs handles character vectors and mixed lists", {
  from_vec <- replicateEverything:::parse_r_dependency_specs(c("ggplot2", "haven"))
  expect_length(from_vec, 2L)
  expect_equal(vapply(from_vec, `[[`, "", "name"), c("ggplot2", "haven"))

  mixed <- replicateEverything:::parse_r_dependency_specs(
    list("ggplot2", list(name = "excheckr", github = "owner/excheckr"))
  )
  expect_equal(mixed[[1]]$source, "cran")
  expect_equal(mixed[[2]]$source, "github")
})

test_that("study_declared_r_packages reads map-style non-CRAN names", {
  meta <- list(
    paper = list(
      dependencies = list(
        "ggplot2",
        list(name = "excheckr", github = "owner/excheckr")
      )
    )
  )
  expect_equal(
    replicateEverything:::study_declared_r_packages(meta),
    c("ggplot2", "excheckr")
  )
  specs <- replicateEverything:::study_declared_r_dependency_specs(meta)
  expect_equal(specs[[2]]$github, "owner/excheckr")
})

test_that("install_r_dependency_specs errors for bare non-CRAN packages", {
  skip_if(
    requireNamespace("excheckr", quietly = TRUE),
    "excheckr already installed; missing-package path not exercised"
  )
  local_mocked_bindings(
    is_cran_package_name = function(package, available = NULL) FALSE,
    .package = "replicateEverything"
  )
  expect_error(
    replicateEverything:::install_r_dependency_specs(
      list(list(name = "excheckr", source = "cran"))
    ),
    "not on CRAN and no explicit non-CRAN source"
  )
  expect_error(
    replicateEverything:::install_r_dependency_specs(
      list(list(name = "excheckr", source = "cran"))
    ),
    "github: owner/repo"
  )
})

test_that("install_r_dependency_specs accepts satisfied CRAN string specs", {
  skip_if_not_installed("yaml")
  expect_invisible(
    replicateEverything:::install_r_dependency_specs(
      list(list(name = "yaml", source = "cran"))
    )
  )
})

test_that("confirm_and_install_non_cran_r fails clearly when non-interactive", {
  expect_error(
    replicateEverything:::confirm_and_install_non_cran_r(
      list(name = "excheckr", source = "github", github = "owner/excheckr"),
      ask = FALSE
    ),
    "will not silent-install"
  )
  expect_error(
    replicateEverything:::confirm_and_install_non_cran_r(
      list(name = "excheckr", source = "github", github = "owner/excheckr"),
      ask = FALSE
    ),
    "owner/excheckr"
  )
})

test_that("confirm_and_install_non_cran_r installs after interactive yes", {
  skip_if_not_installed("yaml")
  install_calls <- character(0)
  local_mocked_bindings(
    run_non_cran_r_install = function(spec) {
      install_calls <<- c(install_calls, spec$github %|na|% spec$url)
      invisible(TRUE)
    },
    .package = "replicateEverything"
  )
  local_mocked_bindings(
    askYesNo = function(msg, default = FALSE) TRUE,
    .package = "utils"
  )
  # Use an already-installed package name so the post-install load check passes.
  expect_invisible(
    replicateEverything:::confirm_and_install_non_cran_r(
      list(name = "yaml", source = "github", github = "owner/yaml"),
      ask = TRUE
    )
  )
  expect_equal(install_calls, "owner/yaml")
})

test_that("install_r_dependency_specs routes declared github through confirm", {
  skip_if_not_installed("yaml")
  skip_if(
    requireNamespace("excheckr", quietly = TRUE),
    "excheckr already installed; confirm path not exercised"
  )
  confirmed <- character(0)
  local_mocked_bindings(
    confirm_and_install_non_cran_r = function(spec, ask = NULL) {
      confirmed <<- c(confirmed, paste0(spec$name, "@", spec$github))
      invisible(TRUE)
    },
    .package = "replicateEverything"
  )
  expect_invisible(
    replicateEverything:::install_r_dependency_specs(
      list(
        list(name = "yaml", source = "cran"),
        list(name = "excheckr", source = "github", github = "owner/excheckr")
      ),
      ask = TRUE
    )
  )
  expect_equal(confirmed, "excheckr@owner/excheckr")
})

test_that("undeclared_non_cran_message names the package and yaml shape", {
  msg <- replicateEverything:::undeclared_non_cran_message("excheckr")
  expect_match(msg, "excheckr")
  expect_match(msg, "github: owner/repo", fixed = TRUE)
  expect_match(msg, "url:", fixed = TRUE)
})

test_that("DESCRIPTION Suggests includes dplyr", {
  desc_path <- system.file("DESCRIPTION", package = "replicateEverything")
  if (!nzchar(desc_path) || !file.exists(desc_path)) {
    desc_path <- file.path(testthat::test_path(".."), "..", "DESCRIPTION")
  }
  skip_if_not(file.exists(desc_path), "DESCRIPTION not found")
  desc <- read.dcf(desc_path)
  suggests <- paste(desc[1, "Suggests"], collapse = " ")
  expect_true(grepl("dplyr", suggests, fixed = TRUE))
})

test_that("prepare_r_replication_search_path detaches undeclared plyr", {
  skip_if_not_installed("plyr")
  skip_if_not_installed("dplyr")
  had_plyr <- "package:plyr" %in% search()
  had_dplyr <- "package:dplyr" %in% search()
  on.exit({
    if (!had_plyr && "package:plyr" %in% search()) {
      try(detach("package:plyr", unload = FALSE), silent = TRUE)
    }
    if (!had_dplyr && "package:dplyr" %in% search()) {
      try(detach("package:dplyr", unload = FALSE), silent = TRUE)
    }
  }, add = TRUE)

  if (!"package:dplyr" %in% search()) {
    suppressPackageStartupMessages(attachNamespace("dplyr"))
  }
  if (!"package:plyr" %in% search()) {
    suppressPackageStartupMessages(attachNamespace("plyr"))
  }
  # Ensure plyr masks dplyr::count for this test.
  if ("package:plyr" %in% search() && "package:dplyr" %in% search()) {
    plyr_pos <- match("package:plyr", search())
    dplyr_pos <- match("package:dplyr", search())
    if (!is.na(plyr_pos) && !is.na(dplyr_pos) && plyr_pos > dplyr_pos) {
      try(detach("package:plyr", unload = FALSE), silent = TRUE)
      suppressPackageStartupMessages(attachNamespace("plyr"))
    }
  }
  expect_identical(find("count")[[1]], "package:plyr")

  replicateEverything:::prepare_r_replication_search_path(c("tidyverse", "dplyr"))
  expect_false("package:plyr" %in% search())
  expect_identical(find("count")[[1]], "package:dplyr")
})
