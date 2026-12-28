test_that("first_author_surname drops middle initials", {
  expect_equal(first_author_surname("Robert A. Blair"), "Blair")
  expect_equal(first_author_surname("Robert A Blair"), "Blair")
  expect_equal(first_author_surname("Manuel Moscoso"), "Moscoso")
})

test_that("first_author_surname keeps compound surnames", {
  expect_equal(first_author_surname("Andrés Vargas Castillo"), "Vargas Castillo")
})

test_that("first_author_surname reads Last, First form", {
  expect_equal(first_author_surname("Velez, Yamil Ricardo"), "Velez")
})

test_that("first_author_surname uses Madsen from Last, First (not Rask Madsen)", {
  expect_equal(first_author_surname("Madsen, Mikael Rask"), "Madsen")
  expect_equal(
    format_author_label("Madsen, Mikael Rask, Mayoral, Juan, Strezhnev, Anton, Voeten, Erik"),
    "Madsen et al"
  )
  # First Middle Last without comma triggers compound-surname heuristic
  expect_equal(first_author_surname("Mikael Rask Madsen"), "Rask Madsen")
})

test_that("parse_author_names preserves Last, First pairs", {
  authors <- parse_author_names("Velez, Yamil Ricardo, Liu, Patrick, Clifford, Scott")
  expect_equal(
    authors,
    c("Velez, Yamil Ricardo", "Liu, Patrick", "Clifford, Scott")
  )
})

test_that("format_author_label uses corrected surnames", {
  authors <- "Robert A. Blair, Manuel Moscoso, Andrés Vargas Castillo, Michael Weintraub"
  expect_equal(format_author_label(authors), "Blair et al")
})

test_that("format_author_label uses Velez surname from Last, First yaml", {
  authors <- "Velez, Yamil Ricardo, Liu, Patrick, Clifford, Scott"
  expect_equal(format_author_label(authors), "Velez et al")
})

test_that("format_authors_summary uses Last, First display", {
  authors <- "Velez, Yamil Ricardo, Liu, Patrick, Clifford, Scott"
  expect_equal(
    format_authors_summary(authors),
    "Velez, Yamil Ricardo, Liu, Patrick, and Clifford, Scott"
  )
})

test_that("BibTeX author strings keep family names unambiguous", {
  authors <- "Vargas Castillo, Andrés and Blair, Robert A. and Moscoso-Rojas, Manuel"
  expect_equal(
    parse_author_names(authors),
    c("Vargas Castillo, Andrés", "Blair, Robert A.", "Moscoso-Rojas, Manuel")
  )
  expect_equal(first_author_family(authors), "Vargas Castillo")
  expect_equal(format_author_label(authors), "Vargas Castillo et al")
})

test_that("first_author_family keeps compound BibTeX family names", {
  authors <- "Solís Arce, Julio S. and Warren, Shana S."
  expect_equal(first_author_family(authors), "Solís Arce")
  expect_equal(format_author_label(authors), "Solís Arce and Warren")
  # Splitting BibTeX on the first comma leaves only the family name, which
  # first_author_surname then treats as Given Family.
  broken <- strsplit(authors, ",\\s*")[[1]][[1]]
  expect_equal(broken, "Solís Arce")
  expect_false(identical(first_author_surname(broken), "Solís Arce"))
})

test_that("paper_bibtex_author prefers paper.author over paper.authors", {
  expect_equal(
    paper_bibtex_author(list(author = "Velez, Yamil Ricardo", authors = "Wrong")),
    "Velez, Yamil Ricardo"
  )
  expect_equal(
    paper_bibtex_author(list(authors = "Humphreys, Macartan")),
    "Humphreys, Macartan"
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
  expect_equal(first_author_surname(authors), "ReplicateEverything Team")
  expect_equal(first_author_family(authors), "ReplicateEverything Team")
})

test_that("authors_to_bibtex joins Last, First lists with and", {
  expect_equal(
    authors_to_bibtex(c("Madsen, Mikael Rask", "Mayoral, Juan", "Voeten, Erik")),
    "Madsen, Mikael Rask and Mayoral, Juan and Voeten, Erik"
  )
  expect_equal(
    authors_to_bibtex("{ReplicateEverything Team}"),
    "{ReplicateEverything Team}"
  )
})
