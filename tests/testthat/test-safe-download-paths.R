test_that("downloader rejects HTTP, private hosts, and unknown hosts", {
  expect_error(assert_download_url_allowed("http://github.com/x"), "HTTPS")
  expect_error(
    assert_download_url_allowed("https://127.0.0.1/secret"),
    "private or metadata"
  )
  expect_error(
    assert_download_url_allowed("https://169.254.169.254/latest"),
    "private or metadata"
  )
  expect_error(
    assert_download_url_allowed("https://localhost/x"),
    "private or metadata"
  )
  expect_error(
    assert_download_url_allowed("https://evil.example/payload"),
    "not allowlisted"
  )
  expect_silent(assert_download_url_allowed("https://github.com/org/repo/archive/main.zip"))
  expect_error(safe_http_head("http://github.com/x"), "HTTPS")
  expect_error(safe_http_head("https://127.0.0.1/"), "private or metadata")
  expect_silent(assert_download_url_allowed("https://raw.githubusercontent.com/org/repo/main/replication.yml"))
  expect_silent(assert_download_url_allowed("https://dataverse.harvard.edu/api/access/datafile/1"))
})

test_that("yaml-declared Dataverse hosts cannot widen the download allowlist", {
  expect_error(
    assert_download_url_allowed("https://dataverse.example.edu/api"),
    "not allowlisted"
  )
  expect_error(
    assert_download_url_allowed(
      "https://dataverse.example.edu/api",
      extra_hosts = "dataverse.example.edu"
    ),
    "not allowlisted"
  )
  expect_error(
    assert_declared_download_server("dataverse.example.edu"),
    "cannot widen"
  )
  expect_silent(assert_declared_download_server("dataverse.harvard.edu"))
  withr::with_options(
    list(replicateEverything.download_allow_hosts = "dataverse.example.edu"),
    {
      expect_silent(assert_download_url_allowed("https://dataverse.example.edu/api"))
      expect_silent(assert_declared_download_server("dataverse.example.edu"))
    }
  )
})

test_that("bundled Shiny apps do not keep raw download fallbacks", {
  pkg_app <- file.path(testthat::test_path(".."), "..", "inst", "shiny", "app.R")
  root_app <- file.path(testthat::test_path(".."), "..", "..", "app.R")
  skip_if_not(file.exists(pkg_app), "inst/shiny/app.R missing")
  pkg_txt <- paste(readLines(pkg_app, warn = FALSE), collapse = "\n")
  expect_false(grepl("download.file(", pkg_txt, fixed = TRUE))
  expect_false(grepl("httr::GET(", pkg_txt, fixed = TRUE))
  if (file.exists(root_app)) {
    root_txt <- paste(readLines(root_app, warn = FALSE), collapse = "\n")
    expect_false(grepl("download.file(", root_txt, fixed = TRUE))
    expect_false(grepl("httr::GET(", root_txt, fixed = TRUE))
  }
})

test_that("relative yaml paths cannot escape the study root", {
  root <- tempfile("study-root-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  writeLines("ok", file.path(root, "replication.yml"))
  expect_error(
    assert_study_rel_path("../secret.csv", root, allow_absolute = FALSE),
    "\\.\\."
  )
  ok <- assert_study_rel_path("data/file.csv", root, allow_absolute = FALSE)
  expect_true(path_is_under_root(ok, root))
})

test_that("hosted resolution rejects absolute yaml inputs", {
  root <- tempfile("study-root-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  withr::with_options(list(replicate_shiny.hosted = TRUE), {
    expect_false(study_resolution_is_local(root))
    expect_error(
      resolve_declared_path(file.path(tempdir(), "outside.csv"), root),
      "local unpublished"
    )
  })
})

test_that("local unpublished folders may use absolute inputs", {
  root <- tempfile("study-root-")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  outside <- tempfile(fileext = ".csv")
  writeLines("x", outside)
  on.exit(unlink(outside), add = TRUE)
  withr::with_options(list(replicate_shiny.hosted = FALSE), {
    expect_true(study_resolution_is_local(root))
    resolved <- resolve_declared_path(outside, root)
    expect_true(file.exists(resolved))
  })
})

test_that("safe_unzip rejects parent-directory archive entries", {
  py <- Sys.which("python")
  if (!nzchar(py)) {
    py <- Sys.which("python3")
  }
  skip_if_not(nzchar(py), "Python not available to craft a zip fixture")
  zip_path <- tempfile(fileext = ".zip")
  dest <- tempfile("unzip-dest-")
  dir.create(dest)
  on.exit(unlink(c(zip_path, dest), recursive = TRUE), add = TRUE)
  cmd <- sprintf(
    "import zipfile; z=zipfile.ZipFile(r'%s','w'); z.writestr('../escape.txt','no'); z.close()",
    gsub("\\\\", "/", zip_path)
  )
  status <- system2(py, c("-c", shQuote(cmd)), stdout = FALSE, stderr = FALSE)
  skip_if_not(identical(as.integer(status), 0L) && file.exists(zip_path), "could not craft zip")
  expect_error(safe_unzip(zip_path, dest), "unsafe path")
})

test_that("study_execution_env drops GitHub and SSH secrets", {
  withr::local_envvar(c(
    GITHUB_PAT = "secret-pat",
    GITHUB_TOKEN = "secret-token",
    SSH_AUTH_SOCK = "/tmp/ssh.sock",
    REPLICATE_REGISTRY_TOKEN = "reg-secret"
  ))
  env <- study_execution_env()
  expect_false("GITHUB_PAT" %in% names(env))
  expect_false("GITHUB_TOKEN" %in% names(env))
  expect_false("SSH_AUTH_SOCK" %in% names(env))
  expect_false("REPLICATE_REGISTRY_TOKEN" %in% names(env))
})

test_that("Python timeout helper kills a sleeping child", {
  skip_if_not_installed("processx")
  py <- Sys.which("python")
  if (!nzchar(py)) {
    py <- Sys.which("python3")
  }
  skip_if_not(nzchar(py), "Python not available")
  log <- tempfile(fileext = ".log")
  on.exit(unlink(log), add = TRUE)
  expect_error(
    run_processx_with_timeout(
      command = py,
      args = c("-c", "import time; time.sleep(30)"),
      timeout = 1,
      stdout = log,
      stderr = log,
      label = "Python"
    ),
    "did not finish within"
  )
})
