test_that("mismatch memo is read from notes/mismatches.md and rendered", {
  study <- withr::local_tempdir()
  dir.create(file.path(study, "notes"))
  writeLines(
    c(
      "# Explained deviations",
      "",
      "## Major deviations",
      "",
      "None.",
      "",
      "## Minor deviations",
      "",
      "Table 5 GDP max matches Fearon-Laitin.",
      "",
      "- Published GDP max 66.74.",
      "",
      "# Unexplained deviations",
      "",
      "## Major deviations",
      "",
      "None.",
      "",
      "## Minor deviations",
      "",
      "- Resource means."
    ),
    file.path(study, "notes", "mismatches.md")
  )

  path <- replicateEverything:::study_mismatch_memo_path(study)
  expect_true(file.exists(path))
  memo <- replicateEverything:::resolve_study_mismatch_memo(study_root = study)
  expect_true(memo$present)
  expect_match(memo$text, "Explained deviations", fixed = TRUE)
  expect_match(memo$html, "<h3>Explained deviations</h3>", fixed = TRUE)
  expect_match(memo$html, "<h4>Major deviations</h4>", fixed = TRUE)
  expect_match(memo$html, "<h4>Minor deviations</h4>", fixed = TRUE)
  expect_match(memo$html, "<li>Published GDP max 66.74.</li>", fixed = TRUE)
  expect_false(grepl("<script>", memo$html, fixed = TRUE))
})

test_that("registry refresh copies a study mismatch memo", {
  tmp <- withr::local_tempdir()
  study <- file.path(tmp, "rep-10.9999-example")
  dir.create(file.path(study, "notes"), recursive = TRUE)
  writeLines("doi: 10.9999/example\n", file.path(study, "replication.yml"))
  writeLines("# Explained deviations\n\n## Major deviations\n\nNone.\n", file.path(study, "notes", "mismatches.md"))

  reg <- file.path(tmp, "registry")
  dir.create(file.path(reg, "docs"), recursive = TRUE)
  utils::write.csv(
    data.frame(
      doi = "10.9999/example",
      folder = "10.9999_example",
      title = "Example study",
      stringsAsFactors = FALSE
    ),
    file.path(reg, "index.csv"),
    row.names = FALSE
  )

  local_mocked_bindings(
    resolve_local_study_folder = function(doi) study,
    .package = "replicateEverything"
  )
  copied <- replicateEverything:::copy_registry_mismatch_memos(reg, verbose = FALSE)
  expect_equal(copied, "10.9999_example")
  expect_true(file.exists(file.path(reg, "notes", "10.9999_example.md")))
  expect_true(file.exists(file.path(reg, "docs", "notes", "10.9999_example.html")))
  html <- paste(readLines(file.path(reg, "docs", "notes", "10.9999_example.html"), warn = FALSE), collapse = "\n")
  expect_match(html, "Major deviations", fixed = TRUE)
  expect_match(html, "None.", fixed = TRUE)

  listed <- replicateEverything:::list_registry_mismatch_memos(reg)
  expect_equal(listed$folder, "10.9999_example")
  expect_equal(listed$href, "notes/10.9999_example.html")
})
