test_that("strip_ansi_escapes removes color and hyperlink codes", {
  colored <- paste0("file \033[34m./data/raw/foo\033[0m path")
  expect_equal(strip_ansi_escapes(colored), "file ./data/raw/foo path")

  linked <- paste0(
    "missing \033]8;;file:///path\033\\./data/raw/foo\033[0m"
  )
  expect_equal(strip_ansi_escapes(linked), "missing ./data/raw/foo")
})

test_that("replication_error_message strips Stata-style hyperlinks", {
  msg <- paste0("file not found: \033]8;;file:///path\033\\./data/raw/foo\033[0m")
  err <- simpleError(msg)
  expect_equal(replication_error_message(err), "file not found: ./data/raw/foo")
})

test_that("missing_replication_steps_message reports HTTP fetch failure", {
  stub <- list(
    paper = list(
      doi = "10.0000/does-not-exist-xyz",
      materials = "folder",
      title = "Example"
    ),
    repo = "replicate-anything/rep-does-not-exist-xyz"
  )
  empty <- withr::local_tempdir()
  withr::with_options(
    list(
      replicateEverything.study_folders_root = empty,
      replicateEverything.registry_root = empty,
      replicateEverything.use_sibling_packages = FALSE,
      replicateEverything.index = data.frame(
        folder = character(),
        doi = character(),
        repo = character(),
        stringsAsFactors = FALSE
      )
    ),
    {
      msg <- missing_replication_steps_message(stub, ctx = list())
      expect_match(msg, "not found or not public")
      expect_match(
        msg,
        "raw\\.githubusercontent\\.com/replicate-anything/rep-does-not-exist-xyz/main/replication\\.yml"
      )
      expect_match(msg, "HTTP 404|network error", perl = TRUE)
    }
  )
})

test_that("enrich_folder_study_replication_meta errors on missing remote study yaml", {
  stub <- list(
    paper = list(
      doi = "10.0000/does-not-exist-xyz",
      materials = "folder",
      title = "Example"
    ),
    repo = "replicate-anything/rep-does-not-exist-xyz"
  )
  empty <- withr::local_tempdir()
  withr::with_options(
    list(
      replicateEverything.study_folders_root = empty,
      replicateEverything.registry_root = empty,
      replicateEverything.use_sibling_packages = FALSE,
      replicateEverything.index = data.frame(
        folder = character(),
        doi = character(),
        repo = character(),
        stringsAsFactors = FALSE
      )
    ),
    {
      err <- tryCatch(
        enrich_folder_study_replication_meta(stub, ctx = list()),
        error = function(e) e
      )
      expect_true(inherits(err, "error"))
      msg <- conditionMessage(err)
      expect_match(msg, "not found or not public")
      expect_match(
        msg,
        "https://raw\\.githubusercontent\\.com/replicate-anything/rep-does-not-exist-xyz/main/replication\\.yml"
      )
      expect_false(grepl("must declare a non-empty steps:", msg, fixed = TRUE))
    }
  )
})

test_that("missing_replication_steps_message prefers normalize errors", {
  meta <- list(
    steps = list(list(id = "tab_1", type = "table", artifact = "outputs/x.rds"))
  )
  err <- simpleError("Step 'tab_1' uses artifact:; use outputs: only.")
  msg <- missing_replication_steps_message(meta, normalize_error = err)
  expect_match(msg, "artifact:")
  expect_false(grepl("not found or not public", msg, fixed = TRUE))
})

test_that("missing_replication_steps_message reports empty fetched yaml", {
  parsed <- list(paper = list(doi = "10.9999/x"), steps = list())
  header <- "Could not load replication steps for this study."
  msg <- describe_fetched_yaml_without_usable_steps(
    header,
    source_label = "https://example.com/replication.yml",
    parsed = parsed
  )
  expect_match(msg, "no steps: block")
})

test_that("yaml_url_probe reports local missing files", {
  probe <- yaml_url_probe(file.path(tempdir(), "no-such-replication.yml"))
  expect_false(probe$ok)
  expect_match(probe$status, "missing")
})

test_that("get_artifact_path resolves figure from fixture study folder", {
  skip_on_cran()
  with_fixture_opts({
    study <- file.path(
      testthat::test_path(".."), "fixtures", "rep-10.9999-example"
    )
    png_path <- file.path(study, "artifacts", "fig_1.png")
    dir.create(dirname(png_path), recursive = TRUE, showWarnings = FALSE)
    writeBin(as.raw(0), png_path)
    on.exit(unlink(png_path), add = TRUE)

    path <- get_artifact_path(
      fixture_doi(),
      "fig_1",
      folder = "10.9999_example",
      language = "r"
    )
    expect_false(is.null(path))
    expect_true(grepl("fig_1\\.png$", path))
  })
})

test_that("get_artifact_path returns NULL when replication entry lookup fails", {
  skip_on_cran()
  with_fixture_opts({
    path <- get_artifact_path(
      fixture_doi(),
      "fig_2_not_in_meta",
      folder = "10.9999_example",
      language = "r"
    )
    expect_null(path)
  })
})

test_that("infer_folder_study_stub finds study repo from rep slug", {
  skip_on_cran()
  skip_if_offline()
  url <- paste0(
    "https://raw.githubusercontent.com/",
    "replicate-anything/rep-10.1017-s0003055426101749/main/replication.yml"
  )
  skip_if(is.null(read_yaml_url(url)), "could not reach GitHub")
  stub <- infer_folder_study_stub("10.1017/S0003055426101749")
  expect_false(is.null(stub))
  expect_equal(
    tolower(as.character(stub$repo[[1]])),
    "replicate-anything/rep-10.1017-s0003055426101749"
  )
})

test_that("resolve_registry_artifact_path prefers the local declared artifact", {
  tmp <- tempfile()
  dir.create(tmp)
  dir.create(file.path(tmp, "outputs"), recursive = TRUE)
  png_path <- file.path(tmp, "outputs", "fig_2.png")
  writeBin(as.raw(0), png_path)

  rep <- list(id = "fig_2", type = "figure", outputs = list("outputs/fig_2.png"))
  ctx <- list(local_root = tmp, base_url = "https://example.com/main")

  resolved <- resolve_registry_artifact_path("fig_2", ctx, rep)
  expect_equal(
    normalizePath(resolved, winslash = "/", mustWork = FALSE),
    normalizePath(png_path, winslash = "/", mustWork = FALSE)
  )
})

test_that("resolve_registry_artifact_path returns the registry URL when no local file", {
  ctx <- list(local_root = NULL, base_url = "https://example.com/main")
  rep <- list(id = "fig_2", type = "figure", outputs = list("outputs/fig_2.png"))
  expect_equal(
    resolve_registry_artifact_path("fig_2", ctx, rep),
    "https://example.com/main/outputs/fig_2.png"
  )
})
