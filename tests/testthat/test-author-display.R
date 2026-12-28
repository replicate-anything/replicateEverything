test_that("BibTeX author strings keep family names unambiguous", {
  authors <- "Vargas Castillo, Andrés and Blair, Robert A. and Moscoso-Rojas, Manuel"
  expect_equal(
    parse_author_names(authors),
    c("Vargas Castillo, Andrés", "Blair, Robert A.", "Moscoso-Rojas, Manuel")
  )
  expect_equal(first_author_family(authors), "Vargas Castillo")
  expect_equal(format_author_label(authors), "Vargas Castillo et al.")
  expect_equal(
    format_authors_summary(authors, max_authors = Inf),
    "Andrés Vargas Castillo, Robert A. Blair, and Manuel Moscoso-Rojas"
  )
})

test_that("first_author_family keeps compound BibTeX family names", {
  authors <- "Solís Arce, Julio S. and Warren, Shana S."
  expect_equal(first_author_family(authors), "Solís Arce")
  expect_equal(format_author_label(authors), "Solís Arce and Warren")
})

test_that("BibTeX von particles stay with the family name", {
  authors <- "van der Windt, Peter and Voors, Maarten"
  expect_equal(first_author_family(authors), "van der Windt")
  expect_equal(format_author_label(authors), "van der Windt and Voors")
  expect_equal(
    format_authors_summary(authors),
    "Peter van der Windt and Maarten Voors"
  )
})

test_that("Given Family BibTeX names parse by the last family token", {
  expect_equal(first_author_family("Macartan Humphreys"), "Humphreys")
  expect_equal(
    authors_to_bibtex("Macartan Humphreys and Jeremy M. Weinstein"),
    "Humphreys, Macartan and Weinstein, Jeremy M."
  )
})

test_that("paper_bibtex_author reads paper.author only", {
  expect_equal(
    paper_bibtex_author(list(author = "Velez, Yamil Ricardo", authors = "Wrong")),
    "Velez, Yamil Ricardo"
  )
  expect_equal(
    paper_bibtex_author(list(authors = "Humphreys, Macartan")),
    ""
  )
})

test_that("overlay_registry_study_author prefers the registry stub", {
  tmp <- withr::local_tempdir()
  studies <- file.path(tmp, "studies")
  dir.create(studies)
  writeLines(
    c(
      "paper:",
      "  doi: https://doi.org/10.9999/overlay",
      "  title: Overlay Paper",
      "  author: \"Registry, Author\""
    ),
    file.path(studies, "10.9999_overlay.yml")
  )
  withr::local_options(list(replicateEverything.registry_root = tmp))
  meta <- list(paper = list(
    doi = "https://doi.org/10.9999/overlay",
    title = "Overlay Paper",
    author = "Repo, Author"
  ))
  out <- overlay_registry_study_author(meta, ctx = list(folder = "10.9999_overlay"))
  expect_equal(out$paper$author, "Registry, Author")
  expect_null(out$paper$authors)
})

test_that("merge_folder_study_meta_fields does not copy study-repo authors", {
  stub <- list(paper = list(
    doi = "10.9999/example",
    title = "Fixture",
    author = "Registry, Author"
  ))
  study <- list(
    paper = list(
      doi = "10.9999/example",
      title = "Fixture",
      author = "Repo, Author",
      authors = "Repo, Author"
    ),
    steps = list(list(id = "tab_1"))
  )
  merged <- merge_folder_study_meta_fields(stub, study)
  expect_equal(merged$paper$author, "Registry, Author")
  expect_null(merged$paper$authors)
})

test_that("corporate BibTeX authors stay institutional names", {
  authors <- "{ReplicateEverything Team}"
  expect_equal(parse_author_names(authors), authors)
  expect_equal(format_author_name(authors), "ReplicateEverything Team")
  expect_equal(format_author_label(authors), "ReplicateEverything Team")
  expect_equal(format_authors_summary(authors), "ReplicateEverything Team")
  expect_equal(first_author_family(authors), "ReplicateEverything Team")
})

test_that("authors_to_bibtex canonicalizes BibTeX names", {
  expect_equal(
    authors_to_bibtex(c("Madsen, Mikael Rask", "Mayoral, Juan", "Voeten, Erik")),
    "Madsen, Mikael Rask and Mayoral, Juan and Voeten, Erik"
  )
  expect_equal(
    authors_to_bibtex("{ReplicateEverything Team}"),
    "{ReplicateEverything Team}"
  )
  expect_equal(
    authors_to_bibtex("A Author"),
    "Author, A"
  )
})

test_that("legacy comma lists are not treated as BibTeX", {
  legacy <- "Velez, Yamil Ricardo, Liu, Patrick, Clifford, Scott"
  expect_false(author_string_is_bibtex(legacy))
  expect_false(check_paper_author(list(author = legacy))$passed)
  expect_true(check_paper_author(list(
    author = "Velez, Yamil Ricardo and Liu, Patrick and Clifford, Scott"
  ))$passed)
})
