test_that("PLOS ONE source root is a YAML study with figure and table steps", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  pkg_dir <- file.path(monorepo_root, "rep-10.1371-journal.pone.0278337")
  skip_if_not(dir.exists(pkg_dir), "vaccine solidarity study missing")

  meta <- read_study_meta_from_root(pkg_dir)
  expect_true(replicateEverything:::yaml_meta_uses_file_code_paths(meta))
  reps <- folder_display_replications(meta)
  expect_gt(length(reps), 0L)
  ids <- vapply(reps, function(x) x$id, character(1))
  expect_true("fig_1" %in% ids)
  expect_true("tab_1" %in% ids)
})

test_that("study_repo_slug prefers yaml repo over index ctx", {
  meta <- list(
    repo = "replicate-anything/rep-10.1371-journal.pone.0278337",
    paper = list(package_repo = "org/study-package")
  )
  ctx <- list(repo = "replicate-anything/registry")
  expect_equal(
    replicateEverything:::study_repo_slug(meta, ctx),
    "replicate-anything/rep-10.1371-journal.pone.0278337"
  )
})

test_that("github_remote_sha returns NA for invalid repo", {
  expect_equal(
    github_remote_sha("replicate-anything/nonexistent-repo-xyz", "main"),
    NA_character_
  )
})

test_that("installed_package_remote_sha returns NA for missing package", {
  expect_equal(
    installed_package_remote_sha("nonexistent_package_xyz_123"),
    NA_character_
  )
})

test_that("read_yaml_url loads vaccine study replication.yml", {
  skip_on_cran()
  url <- paste0(
    "https://raw.githubusercontent.com/",
    "replicate-anything/rep-10.1371-journal.pone.0278337/main/replication.yml"
  )
  meta <- read_yaml_url(url)
  if (is.null(meta)) {
    url <- paste0(
      "https://raw.githubusercontent.com/",
      "replicate-anything/rep-10.1371-journal.pone.0278337/main/inst/replication.yml"
    )
    meta <- read_yaml_url(url)
  }
  skip_if(is.null(meta), "could not reach GitHub")
  expect_gt(length(meta$steps %|na|% list()), 0)
})

plos_listing_yaml <- function() {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  local_root <- file.path(monorepo_root, "rep-10.1371-journal.pone.0278337")
  local_yml <- file.path(local_root, "replication.yml")
  if (file.exists(local_yml)) {
    return(list(
      source = "local",
      root = local_root,
      monorepo_root = monorepo_root,
      meta = yaml::read_yaml(local_yml)
    ))
  }
  url <- paste0(
    "https://raw.githubusercontent.com/",
    "replicate-anything/rep-10.1371-journal.pone.0278337/main/replication.yml"
  )
  meta <- read_yaml_url(url)
  if (is.null(meta)) {
    url <- paste0(
      "https://raw.githubusercontent.com/",
      "replicate-anything/rep-10.1371-journal.pone.0278337/main/inst/replication.yml"
    )
    meta <- read_yaml_url(url)
  }
  list(source = "remote", root = NULL, monorepo_root = NULL, meta = meta)
}

test_that("list_replications lists PLOS ONE figures without installing a study package", {
  skip_on_cran()
  if (requireNamespace("rep1371journalpone0278337", quietly = TRUE)) {
    try(detach(paste0("package:", "rep1371journalpone0278337"), unload = TRUE), silent = TRUE)
  }
  loaded <- plos_listing_yaml()
  skip_if(is.null(loaded$meta), "could not load PLOS ONE replication.yml")
  expect_true(
    replicateEverything:::yaml_meta_uses_file_code_paths(loaded$meta),
    info = "PLOS ONE yaml still uses bare function names in code:"
  )
  list_once <- function() {
    reps <- list_replications(
      "10.1371/journal.pone.0278337",
      folder = "10.1371_journal.pone.0278337"
    )
    types <- vapply(reps, function(x) as.character(x$type %|na|% ""), character(1))
    expect_true(any(types == "figure"))
    expect_true(any(types == "table"))
  }
  if (identical(loaded$source, "local")) {
    withr::with_options(
      list(
        replicateEverything.registry_root = file.path(loaded$monorepo_root, "registry"),
        replicateEverything.study_folders_root = loaded$monorepo_root,
        replicateEverything.use_sibling_packages = TRUE
      ),
      list_once()
    )
  } else {
    # Isolated package checks have no sibling study or registry checkout.
    # List the public YAML already fetched above so listing does not depend
    # on a second registry-stub round trip.
    study_dir <- tempfile("plos-listing-")
    dir.create(study_dir)
    on.exit(unlink(study_dir, recursive = TRUE), add = TRUE)
    yaml::write_yaml(loaded$meta, file.path(study_dir, "replication.yml"))
    withr::with_dir(study_dir, {
      reps <- list_replications("local")
      types <- vapply(reps, function(x) as.character(x$type %|na|% ""), character(1))
      expect_true(any(types == "figure"))
      expect_true(any(types == "table"))
    })
  }
})

test_that("fetch_folder_study_replication_yaml loads PLOS ONE metadata without install", {
  skip_on_cran()
  meta <- list(
    repo = "replicate-anything/rep-10.1371-journal.pone.0278337",
    paper = list(
      materials = "folder",
      study_repo = "replicate-anything/rep-10.1371-journal.pone.0278337",
      study_ref = "main"
    )
  )
  ctx <- list(folder = "10.1371_journal.pone.0278337", repo = "replicate-anything/registry")
  study_meta <- replicateEverything:::fetch_folder_study_replication_yaml(meta, ctx)
  skip_if(is.null(study_meta), "could not reach GitHub")
  expect_gt(length(study_meta$steps %|na|% list()), 0)
})

test_that("find_replication_entry reads study yaml when registry stub is minimal", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  stub <- file.path(
    monorepo_root,
    "registry",
    "studies",
    "10.1371_journal.pone.0278337.yml"
  )
  study_yml <- file.path(
    monorepo_root,
    "rep-10.1371-journal.pone.0278337",
    "replication.yml"
  )
  skip_if_not(file.exists(stub), "registry stub missing")
  skip_if_not(file.exists(study_yml), "study replication.yml missing")

  stub_meta <- yaml::read_yaml(stub)
  expect_true(is.null(stub_meta$steps) || length(stub_meta$steps) == 0L)
  meta <- yaml::read_yaml(study_yml)
  rep <- find_replication_entry(meta, "fig_1")
  expect_equal(rep$id, "fig_1")
  expect_equal(rep$type, "figure")
})

test_that("get_code reads PLOS ONE yaml file paths", {
  monorepo_root <- normalizePath(
    file.path(testthat::test_path(".."), "..", ".."),
    winslash = "/",
    mustWork = FALSE
  )
  pkg_dir <- file.path(monorepo_root, "rep-10.1371-journal.pone.0278337")
  skip_if_not(dir.exists(pkg_dir), "vaccine solidarity study missing")

  withr::with_options(
    list(
      replicateEverything.registry_root = file.path(monorepo_root, "registry"),
      replicateEverything.study_folders_root = monorepo_root
    ),
    {
      lines <- replicateEverything::get_code(
        "10.1371/journal.pone.0278337",
        "fig_1",
        folder = "10.1371_journal.pone.0278337"
      )
      code <- paste(lines, collapse = "\n")
      expect_true(grepl("make_figure_1", code, fixed = TRUE))
    }
  )
})
