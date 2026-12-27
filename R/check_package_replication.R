#' Validate a package-backed replication study
#'
#' @describeIn check_replication Package-backed implementation.
#'
#' Runs a transparent checklist: package layout, `replication.yml`,
#' study `make_*` / `format_*` helpers, baked artifacts, substantive
#' (published-value) checks under `tests/substantive/`, and (optionally)
#' live execution of every table and figure via replicateEverything.
#'
#' @param location Local package path or GitHub address (`org/repo` or URL).
#' @param full_replication If `TRUE`, also run every table and figure via
#'   `run_replication()` and require success.
#' @return A list with `ok` (logical), `checks` (data frame), and `package_path`.
#' @keywords internal
check_package_replication <- function(location, full_replication = FALSE) {
  checks <- bind_check_results()
  pkg_root <- tryCatch(
    resolve_package_location(location),
    error = function(e) {
      checks <<- bind_check_results(
        checks,
        check_result("resolve_location", FALSE, conditionMessage(e))
      )
      NULL
    }
  )

  if (is.null(pkg_root)) {
    return(structure(
      list(ok = FALSE, checks = checks, package_path = NA_character_),
      class = c("package_replication_check", "list")
    ))
  }
  checks <- bind_check_results(
    checks,
    check_result("resolve_location", TRUE, pkg_root)
  )

  desc_path <- file.path(pkg_root, "DESCRIPTION")
  if (!file.exists(desc_path)) {
    checks <- bind_check_results(
      checks,
      check_result("description_file", FALSE, "Missing DESCRIPTION")
    )
    return(structure(
      list(ok = FALSE, checks = checks, package_path = pkg_root),
      class = c("package_replication_check", "list")
    ))
  }
  desc <- read.dcf(desc_path)
  pkg_name <- as.character(desc[1, "Package"])
  checks <- bind_check_results(
    checks,
    check_result("description_file", TRUE, pkg_name)
  )

  meta <- read_package_replication_yaml(pkg_root)
  if (is.null(meta)) {
    checks <- bind_check_results(
      checks,
      check_result("replication_yml", FALSE, "Missing replication.yml (root or inst/)")
    )
    return(structure(
      list(ok = FALSE, checks = checks, package_path = pkg_root),
      class = c("package_replication_check", "list")
    ))
  }
  checks <- bind_check_results(
    checks,
    check_result("replication_yml", TRUE, "Found replication.yml")
  )

  paper <- meta$paper %|na|% list()
  if (is.null(paper$doi) || !nzchar(as.character(paper$doi[[1]]))) {
    checks <- bind_check_results(
      checks,
      check_result("paper_doi", FALSE, "paper.doi is required")
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("paper_doi", TRUE, normalize_doi(paper$doi))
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

  checks <- bind_check_results(checks, check_paper_source_repository(paper))

  yml_pkg <- paper$package %|na|% NULL
  if (is.null(yml_pkg) || !nzchar(as.character(yml_pkg[[1]]))) {
    checks <- bind_check_results(
      checks,
      check_result("paper_package", FALSE, "paper.package is required")
    )
  } else if (!identical(as.character(yml_pkg[[1]]), pkg_name)) {
    checks <- bind_check_results(
      checks,
      check_result(
        "paper_package",
        FALSE,
        paste0("paper.package (", yml_pkg, ") must match DESCRIPTION Package (", pkg_name, ")")
      )
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("paper_package", TRUE, pkg_name)
    )
  }

  pkg_repo <- meta$repo %|na|% paper$package_repo %|na|% NULL
  if (is.null(pkg_repo) || !nzchar(as.character(pkg_repo[[1]]))) {
    checks <- bind_check_results(
      checks,
      check_result("package_repo", FALSE, "Set repo or paper.package_repo to the GitHub slug")
    )
  } else {
    checks <- bind_check_results(
      checks,
      check_result("package_repo", TRUE, as.character(pkg_repo[[1]]))
    )
  }

  paper <- meta$paper %|na|% list()
  doi_ok <- !is.null(paper$doi) && nzchar(as.character(paper$doi[[1]]))

  display_reps <- tryCatch(
    folder_display_replications(meta),
    error = function(e) {
      checks <<- bind_check_results(
        checks,
        check_result("steps", FALSE, conditionMessage(e))
      )
      list()
    }
  )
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
    code_val <- as.character(rep$code[[1]] %|na|% rep$code %|na|% "")
    fmt_child <- format_child_step(meta, rid)
    format_val <- as.character(
      rep$format[[1]] %|na|% rep$format %|na|%
        fmt_child$format[[1]] %|na|% fmt_child$code[[1]] %|na|% ""
    )
    missing <- character(0)
    if (!nzchar(as.character(rid %|na|% ""))) missing <- c(missing, "id")
    if (!nzchar(as.character(rep$type %|na|% ""))) missing <- c(missing, "type")
    if (!nzchar(code_val)) missing <- c(missing, "code")
    if (!nzchar(format_val)) missing <- c(missing, "format")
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
      check_result(paste0("replication_", rid, "_meta"), TRUE, code_val)
    )
  }

  load_ok <- tryCatch(
    load_replication_package_path(pkg_root, pkg_name),
    error = function(e) e
  )
  if (inherits(load_ok, "error")) {
    checks <- bind_check_results(
      checks,
      check_result("load_package", FALSE, conditionMessage(load_ok))
    )
    return(structure(
      list(ok = all(checks$passed), checks = checks, package_path = pkg_root),
      class = c("package_replication_check", "list")
    ))
  }
  checks <- bind_check_results(
    checks,
    check_result("load_package", TRUE, "Package loaded")
  )

  if (!requireNamespace(pkg_name, quietly = TRUE)) {
    checks <- bind_check_results(
      checks,
      check_result("namespace", FALSE, "Package not available after load")
    )
    return(structure(
      list(ok = FALSE, checks = checks, package_path = pkg_root),
      class = c("package_replication_check", "list")
    ))
  }
  ns <- asNamespace(pkg_name)

  for (fn in PACKAGE_REPLICATION_LEGACY_API) {
    exists_fn <- exists(fn, envir = ns, inherits = FALSE)
    if (exists_fn) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("legacy_api_", fn),
          FALSE,
          paste0(
            fn, "() should not live in the study package -- ",
            "use replicateEverything::", fn, "() against this study instead"
          )
        )
      )
    }
  }

  for (rep in display_reps) {
    rid <- as.character(rep$id[[1]] %|na|% rep$id)
    code_val <- as.character(rep$code[[1]] %|na|% rep$code %|na|% "")
    fmt_child <- format_child_step(meta, rid)
    format_val <- as.character(
      rep$format[[1]] %|na|% rep$format %|na|%
        fmt_child$format[[1]] %|na|% fmt_child$code[[1]] %|na|% ""
    )
    for (fn_name in unique(c(code_val, format_val))) {
      if (!nzchar(fn_name) || grepl("[/\\\\]|\\.R$", fn_name, ignore.case = TRUE)) {
        next
      }
      has_fn <- exists(fn_name, envir = ns, inherits = FALSE, mode = "function")
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("fn_", fn_name),
          has_fn,
          if (has_fn) "found" else "function not found in package namespace"
        )
      )
    }
  }

  artifact_dir <- file.path(pkg_root, "inst", "report", "artifacts")
  if (!dir.exists(artifact_dir)) {
    checks <- bind_check_results(
      checks,
      check_result(
        "artifact_directory",
        FALSE,
        "Missing inst/report/artifacts/ (run build_study_outputs())"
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
    ext <- if (identical(rtype, "figure")) "png" else "html"
    art_path <- NULL
    if (exists("artifact_file", envir = ns, inherits = FALSE)) {
      art_path <- tryCatch(
        call_replication_package(pkg_name, "artifact_file", rid),
        error = function(e) NULL
      )
    }
    if (is.null(art_path) || !nzchar(art_path) || !file.exists(art_path)) {
      fallback <- file.path(artifact_dir, paste0(rid, ".", ext))
      art_path <- if (file.exists(fallback)) fallback else NULL
    }
    if (is.null(art_path)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("artifact_", rid),
          FALSE,
          paste0("Missing inst/report/artifacts/", rid, ".", ext)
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
      html <- tryCatch(
        {
          if (exists("load_artifact", envir = ns, inherits = FALSE)) {
            call_replication_package(pkg_name, "load_artifact", rid)
          } else {
            paste(readLines(art_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
          }
        },
        error = function(e) NULL
      )
      ok_html <- is.character(html) &&
        length(html) == 1L &&
        nzchar(html) &&
        grepl("<table", html, ignore.case = TRUE)
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("artifact_", rid),
          ok_html,
          if (ok_html) "HTML table artifact" else "Table artifact must be HTML containing a <table>"
        )
      )
    }
  }

  checks <- bind_check_results(checks, check_display_sink_rows(meta, pkg_root))

  if (isTRUE(full_replication)) {
    live_objects <- list()
    pkg_meta <- tryCatch(
      read_package_replication_meta(pkg_name),
      error = function(e) meta
    )
    for (rep in display_reps) {
      rid <- as.character(rep$id[[1]])
      live_ok <- tryCatch(
        {
          obj <- run_package_replication(pkg_name, rid, meta = pkg_meta)
          live_objects[[rid]] <- obj
          if (identical(rep$type, "figure")) {
            inherits(obj, "ggplot") || inherits(obj, "gg") || inherits(obj, "gtable")
          } else {
            is.character(obj) || inherits(obj, "knitr_kable") ||
              grepl("<table", as.character(obj)[1], ignore.case = TRUE)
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
            if (isTRUE(live_ok)) "run_package_replication() OK" else "Unexpected output type"
          )
        )
      }
    }
    checks <- append_substantive_check_rows(
      checks,
      study_root = pkg_root,
      display_reps = display_reps,
      objects = live_objects,
      doi = if (doi_ok) normalize_doi(paper$doi) else NULL
    )
  } else {
    checks <- append_substantive_check_rows(
      checks,
      study_root = pkg_root,
      display_reps = display_reps,
      objects = NULL,
      doi = if (doi_ok) normalize_doi(paper$doi) else NULL
    )
  }

  list(
    ok = all(checks$passed),
    checks = checks,
    package_path = pkg_root,
    package = pkg_name,
    meta = meta
  ) |> structure(class = c("package_replication_check", "replication_check", "list"))
}
