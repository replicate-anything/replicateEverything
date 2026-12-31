#' Whether a step should be skipped by the printed-code check
#' @keywords internal
printed_code_skip_reason <- function(rep, meta = NULL) {
  if (isTRUE(rep$incomplete %|na|% FALSE)) {
    return("incomplete")
  }
  engine <- replication_engine(rep, meta$paper %|na|% NULL)
  if (identical(engine, "dataverse") ||
      is_dataverse_replication(rep, meta$paper %|na|% NULL) ||
      is_dataverse_access_prep_step(rep, meta)) {
    return("dataverse")
  }
  rid <- as.character(rep$id[[1]] %|na|% "")
  if (grepl("^access_", rid)) {
    return("access")
  }
  NULL
}

#' Load the package copy that the current session is using
#'
#' Match the live-worker rule: `pkgload::load_all()` only on a real source
#' tree (`DESCRIPTION` + `R/*.R`). Installed packages also have an `R/`
#' directory, but only compiled lazy-load data.
#'
#' @param pkg_root Optional package root. Defaults to the loaded namespace path.
#' @keywords internal
printed_code_loader_expr <- function(pkg_root = NULL) {
  if (is.null(pkg_root) || !length(pkg_root) || is.na(pkg_root[[1]])) {
    pkg_root <- tryCatch(
      getNamespaceInfo(asNamespace("replicateEverything"), "path"),
      error = function(e) ""
    )
  } else {
    pkg_root <- as.character(pkg_root[[1]])
  }
  r_sources <- if (nzchar(pkg_root)) {
    list.files(file.path(pkg_root, "R"), pattern = "[.]R$", ignore.case = TRUE)
  } else {
    character(0)
  }
  is_source_pkg <- nzchar(pkg_root) &&
    file.exists(file.path(pkg_root, "DESCRIPTION")) &&
    length(r_sources) > 0L
  if (is_source_pkg && requireNamespace("pkgload", quietly = TRUE)) {
    return(paste0(
      "pkgload::load_all(",
      encodeString(normalizePath(pkg_root, winslash = "/", mustWork = FALSE), quote = "\""),
      ", quiet = TRUE, export_all = TRUE)"
    ))
  }
  "library(replicateEverything)"
}

#' Evaluate printed R code for one step in a fresh R session
#'
#' A fresh session matches a reader who opens the study and runs one script.
#' It also keeps packages loaded by an earlier step from masking the next one.
#' The printed run section comes from [r_step_plan()] via [get_code()]
#' `mode = "run"`. This function does not feed that text into
#' [run_replication()].
#' @keywords internal
eval_printed_r_step <- function(study_root, step_id, rep = NULL, meta = NULL) {
  study_root <- normalizePath(study_root, winslash = "/", mustWork = TRUE)
  if (!is.null(rep)) {
    code_rel <- as.character(rep$code[[1]] %|na|% rep$code %|na|% "")
    lines <- NULL
    if (nzchar(code_rel)) {
      code_path <- file.path(study_root, code_rel)
      if (file.exists(code_path)) {
        lines <- readLines(code_path, warn = FALSE)
      }
    }
    plan_rep <- rewrite_rep_paths_for_print(rep, study_root, meta)
    plan <- r_step_plan(plan_rep, lines, meta = meta, study_root = study_root)
    if (!length(plan$recipe_lines)) {
      stop("Printed R plan is empty for step ", step_id, call. = FALSE)
    }
  }
  script <- tempfile(fileext = ".R")
  on.exit(unlink(script), add = TRUE)
  writeLines(
    c(
      printed_code_loader_expr(),
      "options(replicateEverything.quiet_get_code = TRUE)",
      paste0("setwd(", encodeString(study_root, quote = "\""), ")"),
      paste0(
        "code <- get_code(\"local\", ",
        encodeString(step_id, quote = "\""),
        ", mode = \"run\")"
      ),
      "eval(parse(text = paste(code, collapse = \"\\n\")), envir = new.env(parent = globalenv()))",
      "cat(\"PRINTED_OK\\n\")"
    ),
    script
  )
  rscript <- file.path(R.home("bin"), "Rscript")
  out <- system2(rscript, script, stdout = TRUE, stderr = TRUE)
  status <- attr(out, "status")
  if (!is.null(status) && !identical(as.integer(status), 0L)) {
    msg <- paste(out, collapse = "\n")
    msg <- gsub("[\r\n]+", " ", msg)
    stop(msg, call. = FALSE)
  }
  invisible(TRUE)
}

#' Check that printed step code runs from the study root
#'
#' R steps are evaluated from `get_code(mode = "run")` with the study root as
#' the working directory. Stata and Python steps check the printed path and,
#' when the engine is installed, run that file from the study root.
#' Dataverse fetches, access downloads, and incomplete steps are skipped.
#' @keywords internal
check_printed_code <- function(study_root, meta) {
  checks <- bind_check_results()
  steps <- tryCatch(collect_study_step_entries(meta), error = function(e) list())
  if (!length(steps)) {
    return(checks)
  }

  old_wd <- getwd()
  on.exit(setwd(old_wd), add = TRUE)

  for (rep in steps) {
    rid <- as.character(rep$id[[1]] %|na|% "")
    if (!nzchar(rid)) {
      next
    }
    skip <- printed_code_skip_reason(rep, meta)
    if (!is.null(skip)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("printed_", rid),
          TRUE,
          paste0("Skipped printed-code run (", skip, ")")
        )
      )
      next
    }

    engine <- replication_engine(rep, meta$paper %|na|% NULL)
    code_rel <- as.character(rep$code[[1]] %|na|% "")
    code_path <- if (nzchar(code_rel)) file.path(study_root, code_rel) else ""

    if (identical(engine, "stata")) {
      path_ok <- nzchar(code_path) && file.exists(code_path)
      if (!path_ok) {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("printed_", rid),
            FALSE,
            paste0('Printed Stata path missing: do "', code_rel, '"')
          )
        )
        next
      }
      stata <- find_stata_executable()
      if (is.null(stata)) {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("printed_", rid),
            TRUE,
            paste0('Path OK: do "', code_rel, '"; Stata not installed')
          )
        )
        next
      }
      ran <- tryCatch(
        {
          run_stata_do(code_path, workdir = study_root)
          TRUE
        },
        error = function(e) e
      )
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("printed_", rid),
          isTRUE(ran),
          if (isTRUE(ran)) {
            paste0('do "', code_rel, '"')
          } else {
            conditionMessage(ran)
          }
        )
      )
      next
    }

    if (identical(engine, "python")) {
      path_ok <- nzchar(code_path) && file.exists(code_path)
      if (!path_ok) {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("printed_", rid),
            FALSE,
            paste0('Printed Python path missing: python "', code_rel, '"')
          )
        )
        next
      }
      python <- tryCatch(find_python_executable(), error = function(e) NULL)
      if (is.null(python)) {
        checks <- bind_check_results(
          checks,
          check_result(
            paste0("printed_", rid),
            TRUE,
            paste0('Path OK: python "', code_rel, '"; Python not installed')
          )
        )
        next
      }
      log_path <- tempfile(fileext = ".log")
      notebook <- identical(tolower(tools::file_ext(code_path)), "ipynb")
      ran <- tryCatch(
        {
          status <- if (notebook) {
            run_python_notebook(python, code_path, study_root, log_path)
          } else {
            run_python_script(python, code_path, study_root, log_path)
          }
          identical(as.integer(status), 0L)
        },
        error = function(e) e
      )
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("printed_", rid),
          isTRUE(ran),
          if (isTRUE(ran)) {
            if (notebook) {
              paste0('notebook "', code_rel, '"')
            } else {
              paste0('python "', code_rel, '"')
            }
          } else if (inherits(ran, "error")) {
            conditionMessage(ran)
          } else if (notebook) {
            paste0('notebook "', code_rel, '" failed')
          } else {
            paste0('python "', code_rel, '" failed')
          }
        )
      )
      next
    }

    if (!identical(engine, "r") && !identical(engine, "")) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("printed_", rid),
          TRUE,
          paste0("Skipped printed-code run (", engine, ")")
        )
      )
      next
    }

    ran <- tryCatch(
      {
        eval_printed_r_step(study_root, rid, rep = rep, meta = meta)
        TRUE
      },
      error = function(e) e
    )
    checks <- bind_check_results(
      checks,
      check_result(
        paste0("printed_", rid),
        isTRUE(ran),
        if (isTRUE(ran)) {
          'eval(parse(text = get_code(mode = "run")))'
        } else {
          conditionMessage(ran)
        }
      )
    )
  }

  checks
}
