#' Build outputs and validate a study (contributor)
#'
#' Optionally bakes display artifacts with [build_study_outputs()], then runs
#' the contributor checklist (internal `check_replication()`). On success the
#' study is ready for a maintainer to register it with [register_study()]
#' (stub written only into the central registry repository).
#'
#' @param location Study repo path or GitHub address. Defaults to `"."` -- the
#'   current working directory. \code{"local"} and \code{"here"} are synonyms
#'   for that same study (the one `doi = "local"` / `"here"` resolves to for
#'   [list_replications()] / [run_replication()] / [get_code()]).
#' @param build_artifacts If `TRUE`, build precomputed outputs first.
#' @param install_deps Passed to the build function.
#' @param full_replication If `TRUE`, also run every table and figure live.
#' @param registry_root Optional registry checkout (passed to build/check helpers).
#' @return Invisibly, a checklist result (`folder_replication_check` or
#'   `package_replication_check`).
#'
#' @examples
#' \dontrun{
#' # setwd() to the study repo (or open its RStudio project) first.
#' setwd("path/to/rep-my-study")
#'
#' # Manual smoke check before the full contributor checklist -- no
#' # registry required:
#' list_replications("local")
#' describe_study_dag("local")
#' run_replication("local", "tab_1")  # one light step
#'
#' check_and_bake_study(".")
#' check_and_bake_study("../rep-10.1017-S0003055403000534")
#' check_and_bake_study("../rep-template", build_artifacts = TRUE)
#' }
#'
#' @export
check_and_bake_study <- function(
  location = ".",
  build_artifacts = TRUE,
  install_deps = TRUE,
  full_replication = FALSE,
  registry_root = NULL
) {
  study_root <- resolve_study_root(location)
  kind <- detect_study_kind_from_root(study_root)

  if (isTRUE(build_artifacts)) {
    build_study_outputs(
      location = study_root,
      install_deps = install_deps,
      registry_root = registry_root
    )
  }

  result <- check_replication(
    study_root,
    full_replication = full_replication,
    registry_root = registry_root
  )

  result$folder <- registry_folder_from_paper(
    read_study_meta_from_root(study_root, kind = kind)$paper
  )
  result$study_kind <- kind
  toc <- check_and_bake_toc(result)
  result$toc <- toc
  toc_path <- tryCatch(
    write_check_and_bake_toc(toc, study_root),
    error = function(e) NULL
  )
  if (!is.null(toc_path) && nzchar(toc_path)) {
    result$toc_path <- toc_path
  }
  # Exhibit / contents TOC for fast Shiny list load (not the checklist summary).
  exhibit_toc_path <- tryCatch(
    build_and_write_study_exhibit_toc(study_root)$path,
    error = function(e) NULL
  )
  if (!is.null(exhibit_toc_path) && nzchar(exhibit_toc_path)) {
    result$exhibit_toc_path <- exhibit_toc_path
  }
  toc_txt <- format_check_and_bake_toc(toc)
  if (nzchar(toc_txt)) {
    message(toc_txt)
  }

  if (!isTRUE(result$ok)) {
    message("Study validation failed:")
    failed <- result$checks[!result$checks$passed, , drop = FALSE]
    for (i in seq_len(nrow(failed))) {
      message("  [FAIL] ", failed$check[i], ": ", failed$message[i])
    }
    vignette <- if (identical(kind, "package")) {
      "package-replication-checklist"
    } else {
      "folder-replication-checklist"
    }
    message(
      "\nSee vignette('", vignette, "', package = 'replicateEverything') ",
      "for requirements."
    )
    cls <- if (identical(kind, "package")) {
      c("package_replication_check", "replication_check", "list")
    } else {
      c("folder_replication_check", "replication_check", "list")
    }
    return(invisible(structure(result, class = cls)))
  }

  message("All checks passed (", nrow(result$checks), " items).")
  message(
    "A registry maintainer can register this study with register_study() ",
    "(stub is written only into the registry repository)."
  )
  if (!is.null(toc_path) && nzchar(toc_path)) {
    message("TOC summary: ", toc_path)
  }

  cls <- if (identical(kind, "package")) {
    c("package_replication_check", "replication_check", "list")
  } else {
    c("folder_replication_check", "replication_check", "list")
  }
  invisible(structure(result, class = cls))
}

#' Sync a study into the registry repository (internal)
#'
#' Builds a lightweight registry stub from the study's root `replication.yml`
#' (via [build_registry_stub_from_meta()]) and writes it to
#' `studies/<folder>.yml` in a registry checkout, then rebuilds `index.csv`
#' via [build_registry_index()]. Prefer the public [register_study()] entry
#' point for validate-then-sync.
#'
#' Stub and index files belong in the **registry** repository only -- not in the
#' study repo.
#'
#' @param location Study repo path or GitHub address. Defaults to `"."`.
#' @param registry_root Path to the registry repository root. Defaults to
#'   `getOption("replicateEverything.registry_root")`.
#' @param audit If `TRUE`, run [audit_everything()] for this study after sync.
#' @param patience Seconds per replication when `audit = TRUE`.
#' @param install_deps Passed to [audit_everything()] when `audit = TRUE`.
#' @param verbose Passed to [audit_everything()] when `audit = TRUE`.
#' @return Invisibly, a list with `stub_path`, `index_updated`, `folder`, and
#'   optional `audit`.
#' @keywords internal
sync_study_to_registry <- function(
  location = ".",
  registry_root = NULL,
  audit = FALSE,
  patience = 20,
  install_deps = FALSE,
  verbose = TRUE
) {
  study_root <- resolve_study_root(location)
  kind <- detect_study_kind_from_root(study_root)
  meta <- read_study_meta_from_root(study_root, kind = kind)

  if (is.null(registry_root) || !nzchar(registry_root)) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    stop(
      "registry_root not found. Pass the path to the registry repository or set ",
      "options(replicateEverything.registry_root = ...).",
      call. = FALSE
    )
  }

  folder <- registry_folder_from_paper(meta$paper)
  studies_dir <- registry_studies_dir(registry_root)
  dir.create(studies_dir, recursive = TRUE, showWarnings = FALSE)
  stub_path <- file.path(studies_dir, paste0(folder, ".yml"))

  stub <- build_registry_stub_from_meta(meta, study_root, kind = kind)
  materials <- if (identical(kind, "package")) {
    "package-backed"
  } else {
    "folder-backed"
  }
  header <- c(
    paste0("# Lightweight registry stub for a ", materials, " study."),
    paste0("# Generated from study replication.yml by sync_study_to_registry()."),
    paste0("# Registry folder: ", folder),
    ""
  )
  writeLines(c(header, yaml::as.yaml(stub)), stub_path, useBytes = TRUE)

  legacy_dir <- file.path(studies_dir, folder)
  if (dir.exists(legacy_dir)) {
    unlink(legacy_dir, recursive = TRUE)
  }

  index_updated <- build_registry_index(registry_root)
  row <- registry_index_row_from_meta(meta, study_root = study_root)

  message("Synced registry stub: ", stub_path)
  message("Updated index: ", index_updated$index_path)

  audit_out <- NULL
  if (isTRUE(audit)) {
    doi <- as.character(row$doi[[1]] %|na|% "")
    handle <- as.character(row$handle[[1]] %|na|% folder)
    audit_target <- if (nzchar(trimws(doi))) {
      doi
    } else {
      handle
    }
    message("Running audit_everything for ", audit_target)
    audit_out <- audit_everything(
      patience = patience,
      dois = audit_target,
      install_deps = install_deps,
      verbose = verbose,
      registry_root = registry_root
    )
  }

  invisible(list(
    stub_path = stub_path,
    index_updated = index_updated$index_path,
    folder = folder,
    kind = kind,
    audit = audit_out
  ))
}

#' Validate then sync a study into the registry (maintainer)
#'
#' Runs [check_and_bake_study()] then syncs a lightweight stub into the local
#' registry checkout and rebuilds `index.csv`. Use when a maintainer has a
#' study checkout and a registry checkout.
#'
#' @inheritParams check_and_bake_study
#' @param dry_run If `TRUE`, run checks only; do not write registry files.
#' @param audit If `TRUE`, run [audit_everything()] for this study after sync.
#' @return Invisibly, the checklist result; when registration succeeds, also
#'   includes `stub_path` and `index_updated`.
#' @export
#'
#' @examples
#' \dontrun{
#' options(replicateEverything.registry_root = "../registry")
#' register_study(".", registry_root = "../registry")
#' }
register_study <- function(
  location = ".",
  build_artifacts = FALSE,
  install_deps = TRUE,
  full_replication = FALSE,
  registry_root = NULL,
  dry_run = FALSE,
  audit = FALSE
) {
  result <- check_and_bake_study(
    location = location,
    build_artifacts = build_artifacts,
    install_deps = install_deps,
    full_replication = full_replication,
    registry_root = registry_root
  )

  if (!isTRUE(result$ok)) {
    return(invisible(result))
  }

  if (isTRUE(dry_run)) {
    message("dry_run = TRUE: registry not modified.")
    return(invisible(result))
  }

  study_root <- result$study_path %|na|% result$package_path
  synced <- sync_study_to_registry(
    study_root,
    registry_root = registry_root,
    audit = audit
  )

  result$stub_path <- synced$stub_path
  result$index_updated <- synced$index_updated
  result$folder <- synced$folder
  invisible(result)
}

#' Refresh registry derived files (maintainer; light by default)
#'
#' Light path (`audit = FALSE`, default):
#' 1. Rebuild `index.csv` from `studies/*.yml` stubs
#' 2. Rebuild `shiny_studies.json` (via internal `build_registry_index()`)
#' 3. Seed `audit_jobs.csv` gaps from bake timings / artifacts / prior RDS
#'    (no live engines)
#' 4. Rebuild `audit_summary.json` / `audit_latest.rds` (Shiny health bar)
#'
#' Heavy path: set `audit = TRUE` for a full live [audit_everything()], or pass
#' a character vector of DOIs/handles to audit only those studies. Live audit
#' always runs after the light path and refreshes the derived summary.
#'
#' @param registry_root Path to the registry repository root.
#' @param audit `FALSE` (default) for light refresh only; `TRUE` for a full
#'   live audit; or a character vector of DOIs/handles for a subset audit.
#' @param patience Seconds per replication when auditing.
#' @param install_deps Passed to [audit_everything()].
#' @param verbose Passed to seed / [audit_everything()].
#' @param substantive Passed to [audit_everything()].
#' @param seed If `TRUE` (default), fill audit CSV gaps before rebuilding the
#'   summary. Set `FALSE` to rebuild the summary from the existing CSV only.
#' @return Invisibly, a list with `index`, optional `seed`, and optional `audit`.
#' @export
#'
#' @examples
#' \dontrun{
#' options(replicateEverything.registry_root = "../registry")
#' refresh_registry()
#' refresh_registry(audit = TRUE, patience = 20)
#' refresh_registry(audit = "10.1177/00491241211036161")
#' }
refresh_registry <- function(
  registry_root = NULL,
  audit = FALSE,
  patience = 20,
  install_deps = FALSE,
  verbose = TRUE,
  substantive = TRUE,
  seed = TRUE
) {
  if (is.null(registry_root) || !nzchar(registry_root)) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    stop(
      "registry_root not found. Pass the path to the registry repository or set ",
      "options(replicateEverything.registry_root = ...).",
      call. = FALSE
    )
  }
  registry_root <- normalizePath(registry_root, winslash = "/", mustWork = FALSE)

  index <- build_registry_index(registry_root)
  message("Rebuilt index: ", index$index_path, " (", index$n, " studies)")
  if (!is.null(index$shiny_studies_path) && nzchar(index$shiny_studies_path)) {
    message("Rebuilt Shiny studies cache: ", index$shiny_studies_path)
  }

  seed_out <- NULL
  if (isTRUE(seed)) {
    seed_out <- seed_registry_audit_jobs(
      registry_root = registry_root,
      index = index$index,
      verbose = verbose
    )
  } else {
    refresh_registry_audit_summary(registry_root = registry_root)
  }

  audit_out <- NULL
  audit_dois <- NULL
  run_live <- FALSE
  if (isTRUE(audit)) {
    run_live <- TRUE
  } else if (is.character(audit)) {
    audit_dois <- unique(trimws(as.character(audit)))
    audit_dois <- audit_dois[nzchar(audit_dois)]
    if (length(audit_dois) > 0L) {
      run_live <- TRUE
    }
  } else if (!identical(audit, FALSE) && !is.null(audit)) {
    stop(
      "`audit` must be FALSE, TRUE, or a character vector of DOIs/handles.",
      call. = FALSE
    )
  }

  if (isTRUE(run_live)) {
    if (is.null(audit_dois)) {
      message("Running audit_everything across the registry")
    } else {
      message(
        "Running audit_everything for ",
        length(audit_dois),
        " DOI(s)/handle(s)"
      )
    }
    audit_out <- audit_everything(
      patience = patience,
      dois = audit_dois,
      install_deps = install_deps,
      verbose = verbose,
      registry_root = registry_root,
      substantive = substantive
    )
  }

  invisible(list(index = index, seed = seed_out, audit = audit_out))
}
