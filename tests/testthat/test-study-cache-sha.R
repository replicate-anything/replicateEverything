test_that("archive URL can pin to a commit SHA", {
  sha <- "0123456789abcdef0123456789abcdef01234567"
  expect_equal(
    study_repo_archive_url("org/study", sha),
    paste0("https://github.com/org/study/archive/", sha, ".zip")
  )
})

test_that("verified cache dirs are keyed by repo SHA", {
  root <- tempfile("study-cache-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  sha <- "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  verified <- study_cache_checkout_dir("org/study", sha = sha, ref = "main", cache_root = root)
  expect_true(grepl("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", verified, fixed = TRUE))
  expect_false(grepl("unverified", verified, fixed = TRUE))
  unverified <- study_cache_checkout_dir(
    "org/study",
    sha = NA_character_,
    ref = "main",
    cache_root = root
  )
  expect_true(grepl("unverified-main", unverified, fixed = TRUE))
})

test_that("unverified cache marker is detected", {
  root <- tempfile("study-unverified-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  expect_false(study_cache_is_unverified(root))
  writeLines("unverified", file.path(root, ".replicate_cache_unverified"))
  expect_true(study_cache_is_unverified(root))
  writeLines("bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", file.path(root, ".replicate_ref_sha"))
  expect_equal(
    study_cache_recorded_sha(root),
    "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  )
})
