#' Validate a folder-backed replication study
#'
#' @describeIn check_replication Folder-backed implementation.
#'
#' Runs a transparent checklist: study layout, `replication.yml`, code and data
#' paths, resolvable code file links (`source()` / Stata `do`), printed-code
#' runs from the study root, baked display outputs under `outputs/`, optional
#' `tests/testthat/`, substantive (published-value) checks under
#' `tests/substantive/`, and (optionally) live execution of every table and figure.
#'
#' @param location Local study path or GitHub address (`org/repo` or URL).
#'   Defaults to the current working directory when it contains
#'   `replication.yml`.
#' @param full_replication If `TRUE`, also run every table and figure via
#'   [run_replication()] and require success.
#' @param registry_root Optional path to the registry checkout (sibling of the
#'   study repo in a monorepo). Defaults to
#'   `getOption("replicateEverything.registry_root")`.
#' @return A list with `ok` (logical), `checks` (data frame), and `study_path`.
#' @keywords internal
check_folder_replication <- function(
  location = ".",
  full_replication = FALSE,
  registry_root = NULL
) {
  checks <- bind_check_results()
  study_root <- tryCatch(
    resolve_study_location(location),
    error = function(e) {
      checks <<- bind_check_results(
        checks,
        check_result("resolve_location", FALSE, conditionMessage(e))
      )
      NULL
    }
  )

  if (is.null(study_root)) {
    return(structure(
      list(ok = FALSE, checks = checks, study_path = NA_character_),
      class = c("folder_replication_check", "replication_check", "list")
    ))
  }
  checks <- bind_check_results(
    checks,
    check_result("resolve_location", TRUE, study_root)
  )

  meta <- read_study_replication_yaml(study_root)
  if (is.null(meta)) {
    checks <- bind_check_results(
      checks,
      check_result("replication_yml", FALSE, "Missing replication.yml at study root")
    )
    return(structure(
      list(ok = FALSE, checks = checks, study_path = study_root),
      class = c("folder_replication_check", "replication_check", "list")
    ))
  }
  if (!is.null(meta$paper$extends %|na|% meta$extends)) {
    meta <- tryCatch(
      merge_extended_study_meta(meta, paper_context(
        meta$paper$study_handle %|na|% meta$paper$doi %|na|% basename(study_root)
      )),
      error = function(e) {
        checks <<- bind_check_results(
          checks,
          check_result("extends", FALSE, conditionMessage(e))
        )
        meta
      }
    )
  }
  checks <- bind_check_results(
    checks,
    check_result("replication_yml", TRUE, "Found replication.yml")
  )

  paper <- meta$paper %|na|% list()
  doi_ok <- !is.null(paper$doi) && nzchar(as.character(paper$doi[[1]]))
  handle_ok <- !is.null(paper$study_handle) && nzchar(as.character(paper$study_handle[[1]]))
  if (!doi_ok && !handle_ok) {
    checks <- bind_check_results(
      checks,
      check_result("paper_doi", FALSE, "paper.doi or paper.study_handle is required")
    )
  } else if (doi_ok) {
    checks <- bind_check_results(
      checks,
      check_result("paper_doi", TRUE, normalize_doi(paper$doi))
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("paper_doi", TRUE, paste0("handle:", paper$study_handle))
    )
  }

  if (is.null(paper$title) || !nzchar(as.character(paper$title[[1]]))) {
    checks <- bind_check_results(
      checks,
      check_result("paper_title", FALSE, "paper.title is required")
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("paper_title", TRUE, as.character(paper$title[[1]]))
    )
  }

  checks <- bind_check_results(checks, check_paper_author(paper))

  # DOI / registry-bound studies require source_repository; handle-only local
  # scaffolds (get_started demos) may omit it until registry registration.
  checks <- bind_check_results(
    checks,
    check_paper_source_repository(paper, required = doi_ok)
  )

  study_repo <- infer_study_repo_slug(study_root, meta)
  if (is.null(study_repo) || !nzchar(as.character(study_repo[[1]]))) {
    checks <- bind_check_results(
      checks,
      check_result(
        "study_repo",
        TRUE,
        "Optional until you publish: set repo or paper.study_repo to the GitHub slug"
      )
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("study_repo", TRUE, as.character(study_repo[[1]]))
    )
  }

  display_reps <- folder_display_replications(meta)
  if (study_has_extension(meta)) {
    display_reps <- display_reps[vapply(display_reps, function(rep) {
      code_rel <- as.character(rep$code[[1]] %|na|% "")
      if (!nzchar(code_rel)) {
        return(FALSE)
      }
      file.exists(file.path(study_root, code_rel))
    }, logical(1))]
  }
  if (length(display_reps) == 0) {
    checks <- bind_check_results(
      checks,
      check_result("replications_list", FALSE, "No figure/table entries in steps:")
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("replications_list", TRUE, paste(length(display_reps), "entries"))
    )
  }

  for (rep in display_reps) {
    rid <- rep$id
    missing <- character(0)
    for (field in c("id", "type", "code")) {
      val <- rep[[field]] %|na|% NULL
      if (is.null(val) || !nzchar(as.character(val[[1]]))) {
        missing <- c(missing, field)
      }
    }
    if (length(missing)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("replication_", rid, "_meta"),
          FALSE,
          paste("Missing fields:", paste(missing, collapse = ", "))
        )
      )
      next
    }
    checks <- bind_check_results(
      checks,
      check_result(paste0("replication_", rid, "_meta"), TRUE, rep$code)
    )

    code_rel <- as.character(rep$code[[1]])
    code_path <- tryCatch(
      confine_study_rel_path(code_rel, study_root),
      error = function(e) NA_character_
    )
    code_ok <- !is.na(code_path) && file.exists(code_path)
    checks <- bind_check_results(
      checks,
      check_result(
        paste0("code_", rid),
        code_ok,
        if (isTRUE(code_ok)) {
          code_path
        } else {
          paste0(
            "Missing ", as.character(rep$code[[1]]),
            ". Default location: code/. Yaml field: code:."
          )
        }
      )
    )

    data_paths <- replication_data_paths(rep)
    base_root <- if (study_has_extension(meta)) extended_study_base_root(meta) else NULL
    for (rel in data_paths) {
      data_path <- resolve_declared_path(rel, study_root)
      if (!file.exists(data_path) && !is.null(base_root) &&
          !is_absolute_declared_path(rel)) {
        data_path <- resolve_declared_path(rel, base_root)
      }
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("data_", rid, "_", gsub("[^a-zA-Z0-9._-]", "_", rel)),
          file.exists(data_path),
          if (file.exists(data_path)) {
            data_path
          } else {
            paste0(
              "Missing ", rel,
              ". Default location: data/. Yaml field: data: or inputs:."
            )
          }
        )
      )
    }
  }

  checks <- bind_check_results(checks, check_code_links(study_root, meta))
  checks <- bind_check_results(
    checks,
    check_replication_script_entries(study_root, meta)
  )
  checks <- bind_check_results(checks, check_printed_code(study_root, meta))

  artifact_dir <- file.path(study_root, "outputs")
  if (!dir.exists(artifact_dir) && length(display_reps)) {
    yaml_dirs <- unique(vapply(display_reps, function(rep) {
      rel <- study_artifact_rel_path(rep)
      if (!nzchar(rel)) {
        return("")
      }
      dirname(rel)
    }, character(1)))
    yaml_dirs <- yaml_dirs[nzchar(yaml_dirs) & yaml_dirs != "."]
    if (length(yaml_dirs) == 1L && dir.exists(file.path(study_root, yaml_dirs[[1]]))) {
      artifact_dir <- file.path(study_root, yaml_dirs[[1]])
    }
  }
  if (!dir.exists(artifact_dir)) {
    checks <- bind_check_results(
      checks,
      check_result(
        "artifact_directory",
        FALSE,
        "Missing outputs/. Default location: outputs/. Yaml field: outputs:. Run build_study_outputs()."
      )
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("artifact_directory", TRUE, artifact_dir)
    )
  }

  for (rep in display_reps) {
    rid <- as.character(rep$id[[1]])
    rtype <- as.character(rep$type[[1]])
    rel <- study_artifact_rel_path(rep)
    art_path <- file.path(study_root, rel)
    if (!file.exists(art_path)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("artifact_", rid),
          FALSE,
          paste0(
            "Missing ", rel,
            ". Default location: outputs/. Yaml field: outputs:. Run build_study_outputs()."
          )
        )
      )
      next
    }
    if (identical(rtype, "figure")) {
      ok_png <- grepl("\\.png$", art_path, ignore.case = TRUE) && file.size(art_path) > 100
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("artifact_", rid),
          ok_png,
          if (ok_png) art_path else "Figure artifact must be a non-empty PNG"
        )
      )
    } else {
      engine <- replication_engine(rep, meta$paper)
      ok_table <- table_artifact_file_ok(art_path, engine = engine)
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("artifact_", rid),
          ok_table,
          if (ok_table) {
            art_path
          } else {
            "Table artifact must be HTML with <table>, Excel (.xlsx), Stata <pre> output, or .rds"
          }
        )
      )
    }
  }

  checks <- bind_check_results(checks, check_display_sink_rows(meta, study_root))

  manifest_path <- file.path(artifact_dir, "manifest.json")
  checks <- bind_check_results(
    checks,
    check_result(
      "manifest_json",
      file.exists(manifest_path),
      if (file.exists(manifest_path)) {
        manifest_path
      } else {
        "Missing outputs/manifest.json. Default location: outputs/manifest.json. Yaml field: outputs: (directory)."
      }
    )
  )

  test_dir <- file.path(study_root, "tests", "testthat")
  checks <- bind_check_results(
    checks,
    check_result(
      "testthat_directory",
      TRUE,
      if (dir.exists(test_dir)) {
        test_dir
      } else {
        "Recommended: tests/testthat/ with run_replication checks"
      }
    )
  )

  live_objects <- list()
  if (isTRUE(full_replication)) {
    if (is.null(registry_root) || !nzchar(registry_root)) {
      registry_root <- getOption("replicateEverything.registry_root", NULL)
    }
    run_opts <- folder_study_run_options(study_root, meta, registry_root = registry_root)
    lookup <- study_lookup_from_paper(paper)

    old_opts <- options(run_opts)
    on.exit(options(old_opts), add = TRUE)

    for (rep in display_reps) {
      rid <- as.character(rep$id[[1]])
      live_ok <- tryCatch(
        {
          use_format <- format_specified(rep, meta = meta)
          obj <- run_replication(
            lookup,
            rid,
            install_deps = TRUE,
            format = FALSE
          )
          live_objects[[rid]] <- obj
          if (identical(rep$type, "figure")) {
            inherits(obj, "ggplot") || inherits(obj, "gg") || inherits(obj, "gtable")
          } else if (use_format) {
            formatted <- run_replication(
              lookup,
              rid,
              install_deps = FALSE,
              format = TRUE
            )
            is.character(formatted) || inherits(formatted, "knitr_kable") ||
              grepl("<table", as.character(formatted)[1], ignore.case = TRUE)
          } else {
            !is.null(obj)
          }
        },
        error = function(e) e
      )
      if (inherits(live_ok, "error")) {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("live_", rid),
            FALSE,
            conditionMessage(live_ok)
          )
        )
      } else {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("live_", rid),
            isTRUE(live_ok),
            if (isTRUE(live_ok)) "run_replication() OK" else "Unexpected output type"
          )
        )
      }
    }
  }

  checks <- append_substantive_check_rows(
    checks,
    study_root = study_root,
    display_reps = display_reps,
    objects = if (length(live_objects) > 0L) live_objects else NULL,
    doi = if (doi_ok || handle_ok) study_lookup_from_paper(paper) else NULL
  )

  list(
    ok = all(checks$passed),
    checks = checks,
    study_path = study_root,
    meta = meta
  ) |> structure(class = c("folder_replication_check", "replication_check", "list"))
}
