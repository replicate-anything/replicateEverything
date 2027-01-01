#' Compare replicated GLM tables to published benchmarks
#'
#' Checks coefficient estimates, standard errors, and sample sizes for a
#' vector of models against values taken from the published table. Available
#' as \code{check_glm_table_benchmark()} when substantive check scripts are
#' sourced via [load_substantive_check_fn()].
#'
#' @param models A list of fitted \code{glm} objects (one per table column).
#' @param spec Benchmark specification with character vector \code{terms} and
#'   numeric vectors \code{coef}, \code{se}, and \code{nobs} (same length).
#' @param tolerance Maximum absolute difference allowed for coefficients and
#'   standard errors (default \code{0.001}, matching three decimal places).
#' @return Invisibly \code{TRUE} on success.
#' @keywords internal
check_glm_table_benchmark <- function(models, spec, tolerance = 0.001) {
  if (!is.list(models) || length(models) == 0L) {
    stop("models must be a non-empty list of glm objects.", call. = FALSE)
  }
  required <- c("terms", "coef", "se", "nobs")
  missing <- setdiff(required, names(spec))
  if (length(missing) > 0L) {
    stop(
      "spec must include: ",
      paste(required, collapse = ", "),
      call. = FALSE
    )
  }
  n <- length(spec$coef)
  if (!all(vapply(spec[c("terms", "se", "nobs")], length, integer(1)) == n)) {
    stop("spec$terms, spec$coef, spec$se, and spec$nobs must have equal length.", call. = FALSE)
  }
  if (length(models) != n) {
    stop(
      "Expected ", n, " models but got ", length(models), ".",
      call. = FALSE
    )
  }

  tolerance <- as.numeric(tolerance)
  failures <- character(0)

  for (i in seq_len(n)) {
    model <- models[[i]]
    term <- as.character(spec$terms[[i]])
    col <- paste0("model ", i)

    if (!inherits(model, "glm")) {
      failures <- c(failures, paste0(col, ": not a glm object"))
      next
    }
    if (!term %in% names(coef(model))) {
      failures <- c(
        failures,
        paste0(col, ": term ", shQuote(term), " not in model coefficients")
      )
      next
    }

    actual_coef <- unname(coef(model)[term])
    actual_se <- sqrt(unname(vcov(model)[term, term]))
    actual_n <- stats::nobs(model)

    if (abs(actual_coef - spec$coef[[i]]) > tolerance) {
      failures <- c(
        failures,
        sprintf(
          "%s %s coef: expected %.3f, got %.3f",
          col, term, spec$coef[[i]], actual_coef
        )
      )
    }
    if (abs(actual_se - spec$se[[i]]) > tolerance) {
      failures <- c(
        failures,
        sprintf(
          "%s %s se: expected %.3f, got %.3f",
          col, term, spec$se[[i]], actual_se
        )
      )
    }
    if (actual_n != spec$nobs[[i]]) {
      failures <- c(
        failures,
        sprintf(
          "%s N: expected %d, got %d",
          col, spec$nobs[[i]], actual_n
        )
      )
    }
  }

  if (length(failures) > 0L) {
    stop(
      "Published benchmark check failed:\n",
      paste0(" - ", failures, collapse = "\n"),
      call. = FALSE
    )
  }

  invisible(TRUE)
}

#' Path to a study substantive-check script
#' @keywords internal
substantive_check_path <- function(study_root, what) {
  if (is.null(study_root) || !nzchar(study_root)) {
    return("")
  }
  path <- file.path(study_root, "tests", "substantive", paste0(what, ".R"))
  if (file.exists(path)) {
    return(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  ""
}

#' Resolve a step's machine-readable truth table path
#'
#' Lookup:
#' \enumerate{
#'   \item If the step yaml sets \code{truth:}, that path only
#'   \item Otherwise the default \code{truth/<what>.csv}
#' }
#' If the CSV is not at the default, yaml must name it. The runner does not
#' search the tree and does not fall back to \code{ground_truth/} unless yaml
#' names that file.
#'
#' @param study_root Study repository root.
#' @param what Replication step id.
#' @param meta Optional parsed \code{replication.yml} list (avoids a re-read).
#' @return Normalized path, or \code{""} when none found.
#' @keywords internal
resolve_step_truth_path <- function(study_root, what, meta = NULL) {
  if (is.null(study_root) || !nzchar(study_root) || is.null(what) || !nzchar(what)) {
    return("")
  }
  root <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  if (!dir.exists(root)) {
    return("")
  }

  if (is.null(meta)) {
    yml <- file.path(root, "replication.yml")
    if (file.exists(yml)) {
      meta <- tryCatch(yaml::read_yaml(yml), error = function(e) NULL)
    }
  }
  step_truth <- ""
  if (is.list(meta) && !is.null(meta$steps)) {
    for (st in meta$steps) {
      sid <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
      if (!identical(sid, as.character(what))) {
        next
      }
      cand <- st$truth %|na|% ""
      step_truth <- as.character(cand[[1]] %|na|% cand %|na|% "")
      break
    }
  }
  if (nzchar(trimws(step_truth))) {
    path <- step_truth
    if (!grepl("^(https?:|/|[A-Za-z]:)", path)) {
      path <- file.path(root, path)
    }
    if (file.exists(path)) {
      return(normalizePath(path, winslash = "/", mustWork = FALSE))
    }
    return("")
  }
  path <- file.path(root, "truth", paste0(what, ".csv"))
  if (file.exists(path)) {
    return(normalizePath(path, winslash = "/", mustWork = FALSE))
  }
  ""
}

#' Load a step truth table (CSV) when present
#'
#' @param study_root Study repository root.
#' @param what Replication step id.
#' @param meta Optional parsed yaml.
#' @return Data frame, or \code{NULL} when no truth file exists.
#' @keywords internal
load_step_truth <- function(study_root, what, meta = NULL) {
  path <- resolve_step_truth_path(study_root, what, meta = meta)
  if (!nzchar(path)) {
    return(NULL)
  }
  utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE, comment.char = "")
}

#' Choose the expected-value column for dual or single truth tables
#'
#' Canonical tables use \code{value_published}. Add \code{value_corrected} only
#' when an erratum exists. Default mode is \code{published}. A legacy
#' \code{value} column is accepted when \code{value_published} is absent.
#'
#' @param truth_df Truth table data frame.
#' @param truth \code{"published"} (default) or \code{"corrected"}.
#' @return Column name (character scalar).
#' @keywords internal
truth_expected_column <- function(truth_df, truth = c("published", "corrected")) {
  truth <- match.arg(truth)
  if (is.null(truth_df) || !is.data.frame(truth_df)) {
    stop("truth_df must be a data frame.", call. = FALSE)
  }
  dual <- paste0("value_", truth)
  if (dual %in% names(truth_df)) {
    return(dual)
  }
  if (identical(truth, "corrected") && "value_published" %in% names(truth_df) &&
      !"value_corrected" %in% names(truth_df)) {
    return("value_published")
  }
  if ("value_published" %in% names(truth_df)) {
    return("value_published")
  }
  if ("value" %in% names(truth_df)) {
    return("value")
  }
  stop(
    "Truth table needs a value_published column (value_corrected only when an erratum exists).",
    call. = FALSE
  )
}

#' Whether two numbers agree at the printed digit count
#'
#' When \code{digits} is missing, uses tight numeric equality.
#'
#' @keywords internal
claim_printed_match <- function(got, expected, digits = NA) {
  got_num <- suppressWarnings(as.numeric(got))
  exp_num <- suppressWarnings(as.numeric(expected))
  if (!is.finite(got_num) || !is.finite(exp_num)) {
    return(FALSE)
  }
  dig <- suppressWarnings(as.integer(digits))
  if (length(dig) == 1L && is.finite(dig) && dig >= 0L) {
    fmt <- paste0("%.", dig, "f")
    return(identical(sprintf(fmt, got_num), sprintf(fmt, exp_num)))
  }
  isTRUE(all.equal(got_num, exp_num, tolerance = 1e-8))
}

#' Whether two numbers lie within a recorded absolute tolerance
#'
#' Returns \code{NA} when no finite tolerance is recorded.
#'
#' @keywords internal
claim_within_tolerance <- function(got, expected, tolerance = NA) {
  got_num <- suppressWarnings(as.numeric(got))
  exp_num <- suppressWarnings(as.numeric(expected))
  tol <- suppressWarnings(as.numeric(tolerance))
  if (!is.finite(got_num) || !is.finite(exp_num)) {
    return(FALSE)
  }
  if (length(tol) != 1L || !is.finite(tol) || tol < 0) {
    return(NA)
  }
  gap <- abs(got_num - exp_num)
  gap <= tol + sqrt(.Machine$double.eps)
}

#' One unit in the last printed place
#'
#' Digits 3 give 0.001, digits 2 give 0.01, digits 1 give 0.1. Counts
#' (\code{digits = 0}) give 0. Missing digits give \code{NA}.
#'
#' @keywords internal
claim_last_place_tolerance <- function(digits = NA) {
  dig <- suppressWarnings(as.integer(digits))
  if (length(dig) != 1L || !is.finite(dig) || dig < 0L) {
    return(NA_real_)
  }
  if (dig == 0L) {
    return(0)
  }
  10^(-dig)
}

#' Slack used for a within-tolerance comparison
#'
#' Counts stay exact. Otherwise the slack is the larger of the recorded
#' tolerance and one unit in the last printed place. Universal zero
#' tolerance sets the slack to 0.
#'
#' @keywords internal
claim_effective_tolerance <- function(digits = NA, tolerance = NA) {
  if (isTRUE(claim_zero_tolerance_enabled())) {
    return(0)
  }
  floor_tol <- claim_last_place_tolerance(digits)
  tol <- suppressWarnings(as.numeric(tolerance))
  recorded <- if (length(tol) == 1L && is.finite(tol) && tol >= 0) tol else NA_real_
  dig <- suppressWarnings(as.integer(digits))
  if (length(dig) == 1L && is.finite(dig) && dig == 0L) {
    return(0)
  }
  if (is.finite(floor_tol) && is.finite(recorded)) {
    return(max(floor_tol, recorded))
  }
  if (is.finite(floor_tol)) {
    return(floor_tol)
  }
  if (is.finite(recorded)) {
    return(recorded)
  }
  NA_real_
}

#' Whether optional universal zero tolerance is on
#'
#' Set \code{options(replicateEverything.zero_tolerance = TRUE)} to require
#' printed-digit agreement for every claim, ignoring recorded slack.
#'
#' @keywords internal
claim_zero_tolerance_enabled <- function() {
  isTRUE(getOption("replicateEverything.zero_tolerance", FALSE))
}

#' Whether a replicated number matches a published claim
#'
#' Default rule: printed \code{digits} agreement, or a gap within the
#' effective tolerance. That slack is one unit in the last printed place,
#' or a larger recorded tolerance. Counts stay exact. When
#' \code{options(replicateEverything.zero_tolerance = TRUE)}, only the
#' printed-digit (or exact) check is used.
#'
#' @param got Replicated value.
#' @param expected Published (or corrected) value.
#' @param digits Optional printed decimal places.
#' @param tolerance Optional absolute tolerance.
#' @return Logical scalar.
#' @keywords internal
claim_matches <- function(got, expected, digits = NA, tolerance = NA) {
  printed <- claim_printed_match(got, expected, digits = digits)
  if (isTRUE(claim_zero_tolerance_enabled())) {
    return(isTRUE(printed))
  }
  within <- claim_within_tolerance(
    got,
    expected,
    tolerance = claim_effective_tolerance(digits, tolerance)
  )
  if (isTRUE(within)) {
    return(TRUE)
  }
  isTRUE(printed)
}

#' Compare extracted estimates to a truth table
#'
#' Stops with claim ids on mismatch. Partial tables are allowed: only the
#' rows in \code{truth_df} are checked.
#'
#' @param truth_df Truth table from [load_step_truth()].
#' @param extracted Numeric vector aligned with rows of \code{truth_df}.
#' @param truth \code{"published"} (default) or \code{"corrected"}.
#' @param label Short label used in the error message.
#' @return Invisibly \code{TRUE} on success.
#' @keywords internal
compare_truth_claims <- function(
  truth_df,
  extracted,
  truth = c("published", "corrected"),
  label = "Published benchmark"
) {
  truth <- match.arg(truth)
  if (is.null(truth_df) || !is.data.frame(truth_df)) {
    stop("truth_df must be a data frame.", call. = FALSE)
  }
  if (!nrow(truth_df)) {
    stop("Truth table has no claims to check.", call. = FALSE)
  }
  extracted <- suppressWarnings(as.numeric(extracted))
  if (length(extracted) != nrow(truth_df)) {
    stop(
      "extracted must have one value per truth-table row (",
      nrow(truth_df),
      ").",
      call. = FALSE
    )
  }
  col <- truth_expected_column(truth_df, truth)
  ids <- if ("claim_id" %in% names(truth_df)) {
    as.character(truth_df$claim_id)
  } else {
    as.character(seq_len(nrow(truth_df)))
  }
  digits <- if ("digits" %in% names(truth_df)) truth_df$digits else rep(NA, nrow(truth_df))
  tolerance <- if ("tolerance" %in% names(truth_df)) {
    truth_df$tolerance
  } else {
    rep(NA, nrow(truth_df))
  }
  bad <- which(!vapply(seq_len(nrow(truth_df)), function(i) {
    claim_matches(
      extracted[[i]],
      truth_df[[col]][[i]],
      digits = digits[[i]],
      tolerance = tolerance[[i]]
    )
  }, logical(1)))
  if (!length(bad)) {
    return(invisible(TRUE))
  }
  lines <- vapply(bad, function(i) {
    sprintf(
      " - %s: expected %s, got %s",
      ids[[i]],
      as.character(truth_df[[col]][[i]]),
      format(extracted[[i]], digits = 6, scientific = FALSE)
    )
  }, character(1))
  stop(label, " check failed:\n", paste(lines, collapse = "\n"), call. = FALSE)
}

#' Extract a coefficient, SE, or N from a fitted model
#'
#' @param model Fitted model object.
#' @param term Coefficient name.
#' @param statistic One of \code{coef}, \code{se}, or \code{nobs}.
#' @return Numeric scalar.
#' @keywords internal
model_term_stat <- function(model, term, statistic) {
  if (identical(as.character(statistic), "nobs")) {
    return(as.numeric(stats::nobs(model)))
  }
  if (!term %in% names(stats::coef(model))) {
    stop("Term ", shQuote(term), " not in model coefficients.", call. = FALSE)
  }
  if (identical(as.character(statistic), "coef")) {
    return(unname(stats::coef(model)[[term]]))
  }
  if (identical(as.character(statistic), "se")) {
    return(unname(sqrt(diag(stats::vcov(model)))[[term]]))
  }
  stop("Unknown model statistic: ", statistic, call. = FALSE)
}

#' Optional yaml \code{truth_mode:} for a step (\code{published} / \code{corrected})
#' @keywords internal
resolve_step_truth_mode <- function(study_root, what, meta = NULL) {
  if (is.null(study_root) || !nzchar(study_root)) {
    return(NULL)
  }
  if (is.null(meta)) {
    yml <- file.path(study_root, "replication.yml")
    if (!file.exists(yml)) {
      return(NULL)
    }
    meta <- tryCatch(yaml::read_yaml(yml), error = function(e) NULL)
  }
  if (!is.list(meta) || is.null(meta$steps)) {
    return(NULL)
  }
  for (st in meta$steps) {
    sid <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
    if (!identical(sid, as.character(what))) {
      next
    }
    mode <- st$truth_mode %|na|% st$truth_mode_default %|na|% NULL
    if (is.null(mode)) {
      return(NULL)
    }
    mode <- tolower(trimws(as.character(mode[[1]] %|na|% mode)))
    if (mode %in% c("published", "corrected")) {
      return(mode)
    }
    return(NULL)
  }
  NULL
}

#' Source study helpers into a substantive-check environment
#'
#' Analysis helpers: yaml \code{helpers:} when set, otherwise
#' \code{code/helpers.R} if that file exists. Shared check helpers:
#' \code{tests/substantive/helpers.R} when present. Missing yaml paths
#' error. The loader does not search the tree.
#'
#' @keywords internal
source_substantive_check_helpers <- function(study_root, env, meta = NULL) {
  root <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  if (is.null(meta)) {
    yml <- file.path(root, "replication.yml")
    if (file.exists(yml)) {
      meta <- tryCatch(yaml::read_yaml(yml), error = function(e) NULL)
    }
  }
  ctx <- list(local_root = root)
  source_study_helpers(meta, ctx, env, install_deps = FALSE)

  default_check_helpers <- file.path(root, "tests", "substantive", "helpers.R")
  if (file.exists(default_check_helpers)) {
    source_replication_functions(default_check_helpers, env, install_deps = FALSE)
  }
  invisible(env)
}

#' Load a study substantive-check function, if defined
#'
#' Looks for \code{tests/substantive/<what>.R} defining
#' \code{substantive_check_<what>()} or \code{substantive_check()}.
#' Injects helpers: \code{check_glm_table_benchmark()},
#' \code{load_step_truth()}, \code{resolve_step_truth_path()},
#' \code{truth_expected_column()}, \code{claim_matches()},
#' \code{compare_truth_claims()}, \code{model_term_stat()}, plus
#' \code{study_root} / \code{step_id}. Also sources study helpers from
#' yaml \code{helpers:} or \code{code/helpers.R}, and
#' \code{tests/substantive/helpers.R} when that default file exists.
#'
#' @keywords internal
load_substantive_check_fn <- function(study_root, what) {
  path <- substantive_check_path(study_root, what)
  if (!nzchar(path)) {
    return(NULL)
  }

  env <- new.env(parent = globalenv())
  env$check_glm_table_benchmark <- check_glm_table_benchmark
  env$study_root <- study_root
  env$step_id <- what
  env$resolve_step_truth_path <- function(what = env$step_id, meta = NULL) {
    resolve_step_truth_path(env$study_root, what, meta = meta)
  }
  env$load_step_truth <- function(what = env$step_id, meta = NULL) {
    load_step_truth(env$study_root, what, meta = meta)
  }
  env$truth_expected_column <- truth_expected_column
  env$claim_matches <- claim_matches
  env$compare_truth_claims <- compare_truth_claims
  env$model_term_stat <- model_term_stat
  # Studies often resolve shared helpers via REPLICATE_STUDY_ROOT / getwd().
  root_norm <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  old_root <- Sys.getenv("REPLICATE_STUDY_ROOT", unset = NA)
  Sys.setenv(REPLICATE_STUDY_ROOT = root_norm)
  on.exit(
    {
      if (is.na(old_root)) {
        Sys.unsetenv("REPLICATE_STUDY_ROOT")
      } else {
        Sys.setenv(REPLICATE_STUDY_ROOT = old_root)
      }
    },
    add = TRUE
  )
  tryCatch(
    source_substantive_check_helpers(study_root, env),
    error = function(e) {
      stop(
        "Could not source substantive helpers for ",
        study_root,
        ": ",
        conditionMessage(e),
        call. = FALSE
      )
    }
  )
  tryCatch(
    sys.source(path, envir = env, keep.source = FALSE),
    error = function(e) {
      stop(
        "Could not source substantive check ",
        path,
        ": ",
        conditionMessage(e),
        call. = FALSE
      )
    }
  )

  fn_name <- paste0("substantive_check_", gsub("[^a-zA-Z0-9_]", "_", what))
  if (exists(fn_name, envir = env, inherits = FALSE)) {
    return(get(fn_name, envir = env, inherits = FALSE))
  }
  if (exists("substantive_check", envir = env, inherits = FALSE)) {
    return(get("substantive_check", envir = env, inherits = FALSE))
  }

  stop(
    "Substantive check script ",
    path,
    " must define ",
    fn_name,
    "() or substantive_check().",
    call. = FALSE
  )
}

#' Whether a study defines a substantive check for a replication step
#' @keywords internal
has_substantive_check <- function(study_root, what) {
  nzchar(substantive_check_path(study_root, what))
}

#' Coppock-style studies ship tests/substantive/ground_truth.R
#'
#' Missing per-exhibit checks stay unchecked for that layout so we do not
#' edit those repos. Other studies fail closed unless yaml skips the check.
#' @keywords internal
coppock_substantive_layout <- function(study_root) {
  if (is.null(study_root) || !nzchar(study_root)) {
    return(FALSE)
  }
  file.exists(file.path(study_root, "tests", "substantive", "ground_truth.R"))
}

#' Read study yaml from a local root when meta is omitted
#' @keywords internal
substantive_study_meta <- function(study_root, meta = NULL) {
  if (!is.null(meta)) {
    return(meta)
  }
  if (is.null(study_root) || !nzchar(study_root)) {
    return(NULL)
  }
  yml <- file.path(study_root, "replication.yml")
  if (!file.exists(yml)) {
    return(NULL)
  }
  tryCatch(yaml::read_yaml(yml), error = function(e) NULL)
}

#' Whether yaml explicitly skips the substantive check for a step
#' @keywords internal
step_skips_substantive_check <- function(meta, what) {
  if (is.null(meta)) {
    return(FALSE)
  }
  steps <- meta$steps %|na|% meta$replications %|na|% list()
  what <- as.character(what[[1]] %|na|% what)
  for (st in steps) {
    sid <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
    grp <- as.character(st$group[[1]] %|na|% st$group %|na|% "")
    if (!identical(sid, what) && !identical(grp, what)) {
      next
    }
    raw <- st$substantive_check %|na|% st$substantive %|na|% NULL
    if (is.null(raw)) {
      return(FALSE)
    }
    val <- tolower(trimws(as.character(raw[[1]] %|na|% raw)))
    return(val %in% c("false", "skip", "no", "0", "off"))
  }
  FALSE
}

#' Whether a missing check should fail closed for this display step
#' @keywords internal
substantive_check_required <- function(study_root, what, meta = NULL) {
  meta <- substantive_study_meta(study_root, meta)
  if (isTRUE(step_skips_substantive_check(meta, what))) {
    return(FALSE)
  }
  if (isTRUE(coppock_substantive_layout(study_root))) {
    return(FALSE)
  }
  if (is.null(meta)) {
    return(FALSE)
  }
  steps <- meta$steps %|na|% meta$replications %|na|% list()
  what <- as.character(what[[1]] %|na|% what)
  for (st in steps) {
    sid <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
    grp <- as.character(st$group[[1]] %|na|% st$group %|na|% "")
    if (!identical(sid, what) && !identical(grp, what)) {
      next
    }
    type <- tolower(as.character(st$type[[1]] %|na|% st$type %|na|% ""))
    return(type %in% c("table", "figure"))
  }
  FALSE
}

#' Add substantive-check rows to a replication checklist
#'
#' Submitters should add \code{tests/substantive/<step_id>.R} when published
#' benchmarks are available. Maintainers see coverage here and in
#' [audit_everything()] (\code{substantive = TRUE}).
#'
#' @param checks Existing checklist data frame from [bind_check_results()].
#' @param study_root Study repository root.
#' @param display_reps Display replication entries (tables and figures).
#' @param objects Optional named list of analysis objects from live runs
#'   (step id -> object). When provided, defined checks are executed.
#' @param doi Study DOI for [run_substantive_check()].
#' @keywords internal
append_substantive_check_rows <- function(
  checks,
  study_root,
  display_reps,
  objects = NULL,
  doi = NULL
) {
  for (rep in display_reps) {
    rid <- as.character(rep$id[[1]])
    path <- substantive_check_path(study_root, rid)
    if (!nzchar(path)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("substantive_", rid),
          TRUE,
          paste0(
            "Recommended: tests/substantive/", rid,
            ".R defining substantive_check_", rid,
            "() -- compare replicated estimates to published values ",
            "(see vignette folder-replication-checklist)"
          )
        )
      )
      next
    }

    obj <- objects[[rid]] %|na|% NULL
    if (is.null(obj)) {
      checks <- bind_check_results(
        checks,
        check_result(
          paste0("substantive_", rid),
          TRUE,
          paste0(
            "Found tests/substantive/", rid,
            ".R (use full_replication = TRUE to run published-value check)"
          )
        )
      )
      next
    }

    sub <- run_substantive_check(
      obj,
      doi = doi %|na|% "",
      what = rid,
      study_root = study_root
    )
    checks <- bind_check_results(
      checks,
      check_result(
        paste0("substantive_", rid),
        isTRUE(sub$ok),
        if (isTRUE(sub$ok)) {
          "Published benchmark check passed"
        } else {
          sub$message %|na|% "Published benchmark check failed"
        }
      )
    )
  }
  checks
}

#' Resolve local study root for substantive checks
#' @keywords internal
substantive_check_study_root <- function(doi, repo = NULL, folder = NULL) {
  ctx <- tryCatch(
    paper_context(doi, repo = repo, folder = folder),
    error = function(e) NULL
  )
  if (!is.null(ctx$local_root) && dir.exists(ctx$local_root)) {
    return(normalizePath(ctx$local_root, winslash = "/", mustWork = FALSE))
  }
  if (!is.null(repo) && nzchar(as.character(repo))) {
    root <- resolve_study_repo_local_root(as.character(repo))
    if (!is.null(root) && dir.exists(root)) {
      return(normalizePath(root, winslash = "/", mustWork = FALSE))
    }
  }
  NULL
}

#' Run a study substantive check on a replication result
#'
#' Calls \code{substantive_check_<what>(object)} (or \code{substantive_check()}).
#' When the study function declares a \code{truth=} formal, the package passes
#' \code{truth} if supplied or if the step yaml sets \code{truth_mode:}.
#' Otherwise the one-argument call uses the study default. Dual-truth mode is
#' for errata; the package default is published.
#'
#' @param object Analysis object returned by [render_replication()].
#' @param doi Study DOI or registry handle.
#' @param what Replication step id.
#' @param study_root Optional study repository root. Resolved from \code{doi}
#'   when omitted.
#' @param repo Optional registry repo slug.
#' @param folder Optional registry folder name.
#' @param truth Optional \code{"corrected"} or \code{"published"} for checks
#'   that accept a dual-truth argument.
#' @return List with \code{checked} (logical), \code{ok} (logical or \code{NA}),
#'   and \code{message} (character).
#' @keywords internal
run_substantive_check <- function(
  object,
  doi,
  what,
  study_root = NULL,
  repo = NULL,
  folder = NULL,
  truth = NULL
) {
  study_root <- study_root %|na|% substantive_check_study_root(doi, repo = repo, folder = folder)
  if (is.null(study_root) || !has_substantive_check(study_root, what)) {
    if (!is.null(study_root) && isTRUE(substantive_check_required(study_root, what))) {
      return(list(
        checked = TRUE,
        ok = FALSE,
        message = paste0(
          "Missing substantive check for display step '", what,
          "'. Add tests/substantive/", what,
          ".R, or set substantive_check: skip in replication.yml."
        )
      ))
    }
    return(list(checked = FALSE, ok = NA, message = ""))
  }

  root_norm <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  old_root <- Sys.getenv("REPLICATE_STUDY_ROOT", unset = NA)
  Sys.setenv(REPLICATE_STUDY_ROOT = root_norm)
  on.exit(
    {
      if (is.na(old_root)) {
        Sys.unsetenv("REPLICATE_STUDY_ROOT")
      } else {
        Sys.setenv(REPLICATE_STUDY_ROOT = old_root)
      }
    },
    add = TRUE
  )

  fn <- load_substantive_check_fn(study_root, what)
  truth_arg <- truth
  if (is.null(truth_arg)) {
    truth_arg <- resolve_step_truth_mode(study_root, what)
  }
  out <- tryCatch(
    {
      invoke_substantive_check_fn(fn, object, truth = truth_arg)
      list(checked = TRUE, ok = TRUE, message = "")
    },
    error = function(e) {
      list(
        checked = TRUE,
        ok = FALSE,
        message = conditionMessage(e)
      )
    }
  )
  out
}

#' Call a substantive check, honoring optional Coppock-style \code{truth=}
#' @keywords internal
invoke_substantive_check_fn <- function(fn, object, truth = NULL) {
  if (!is.function(fn)) {
    stop("substantive check is not a function.", call. = FALSE)
  }
  fmls <- names(formals(fn))
  if (!is.null(truth) && "truth" %in% fmls) {
    return(fn(object, truth = truth))
  }
  # One-arg call: study default (dual-truth scripts may default internally)
  fn(object)
}
