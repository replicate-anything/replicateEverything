#' Coefficient-level audit reports and display highlighting
#'
#' After a study audit, write a capped per-study coefficient report under
#' `registry/audit_coef/`. Display reads that report (or truth vs displayed
#' cells). Cell colors follow the display grades: exact, within tolerance,
#' past tolerance, or a significance change. A table takes the most severe
#' grade among its audited numbers.
#'
#' Size cap (documented): at most `AUDIT_COEF_MAX_ROWS` rows and
#' `AUDIT_COEF_MAX_BYTES` bytes per study CSV. Failures and known deviations
#' are kept first; the JSON sidecar always stores complete summary counts and
#' a `truncated` flag.
#'
#' @name audit_coef_report
#' @keywords internal
NULL

AUDIT_COEF_MAX_ROWS <- 400L
AUDIT_COEF_MAX_BYTES <- 65536L

AUDIT_COEF_COLUMNS <- c(
  "doi",
  "folder",
  "exhibit",
  "claim_id",
  "term",
  "statistic",
  "published",
  "corrected",
  "replicated",
  "abs_diff",
  "pass",
  "known",
  "status",
  "note",
  "html_row",
  "html_col",
  "html_part",
  "digits",
  "tolerance",
  "printed_match",
  "within_tolerance",
  "model",
  "variable",
  "sample",
  "column",
  "treat",
  "outcome",
  "method",
  "html_outcome",
  "html_method"
)

#' Empty coefficient-audit data frame
#' @keywords internal
empty_coef_audit_df <- function() {
  data.frame(
    doi = character(0),
    folder = character(0),
    exhibit = character(0),
    claim_id = character(0),
    term = character(0),
    statistic = character(0),
    published = numeric(0),
    corrected = numeric(0),
    replicated = numeric(0),
    abs_diff = numeric(0),
    pass = logical(0),
    known = logical(0),
    status = character(0),
    note = character(0),
    html_row = character(0),
    html_col = character(0),
    html_part = character(0),
    digits = integer(0),
    tolerance = numeric(0),
    printed_match = logical(0),
    within_tolerance = logical(0),
    model = character(0),
    variable = character(0),
    sample = character(0),
    column = character(0),
    treat = character(0),
    outcome = character(0),
    method = character(0),
    html_outcome = character(0),
    html_method = character(0),
    stringsAsFactors = FALSE
  )
}

#' Directory for per-study coefficient audit reports
#' @keywords internal
registry_audit_coef_dir <- function(registry_root = NULL) {
  root <- registry_root %|na|% getOption("replicateEverything.registry_root", NULL)
  if (is.null(root) || !nzchar(root)) {
    root <- auto_detect_registry_root()
  }
  if (is.null(root) || !nzchar(root)) {
    return("")
  }
  file.path(root, "audit_coef")
}

#' Paths for one study's coefficient audit CSV and JSON sidecar
#' @keywords internal
registry_audit_coef_paths <- function(folder, registry_root = NULL) {
  dir <- registry_audit_coef_dir(registry_root)
  if (!nzchar(dir) || is.null(folder) || !nzchar(as.character(folder[[1]] %|na|% ""))) {
    return(list(csv = "", json = ""))
  }
  stem <- as.character(folder[[1]])
  list(
    csv = file.path(dir, paste0(stem, ".csv")),
    json = file.path(dir, paste0(stem, ".json"))
  )
}

#' Truth-table flag: known / accepted deviation
#' @keywords internal
truth_known_flag <- function(x) {
  if (is.null(x) || length(x) < 1L) {
    return(FALSE)
  }
  val <- tolower(trimws(as.character(x[[1]])))
  val %in% c("true", "t", "1", "yes", "y", "known")
}

#' Classify one claim against the published value
#'
#' `match` when printed digits agree or the gap is within the effective
#' tolerance. Otherwise `fail`. Known deviations and corrected values stay
#' in the deviation memo; they do not change this pass rule. Display colors
#' are assigned separately by [grade_display_claims()].
#'
#' @keywords internal
classify_coef_claim <- function(
  replicated,
  published,
  corrected = NA,
  known_flag = FALSE,
  digits = NA,
  tolerance = NA
) {
  if (isTRUE(claim_matches(replicated, published, digits = digits, tolerance = tolerance))) {
    return("match")
  }
  "fail"
}

#' Optional truth-table character field
#' @keywords internal
truth_chr_field <- function(truth_df, name, i, default = "") {
  if (!name %in% names(truth_df)) {
    return(default)
  }
  val <- truth_df[[name]][[i]]
  if (is.null(val) || (length(val) == 1L && is.na(val))) {
    return(default)
  }
  as.character(val)
}

#' Optional truth-table numeric field
#' @keywords internal
truth_num_field <- function(truth_df, name, i, default = NA_real_) {
  if (!name %in% names(truth_df)) {
    return(default)
  }
  suppressWarnings(as.numeric(truth_df[[name]][[i]]))
}

#' Default HTML part from a truth statistic
#' @keywords internal
truth_html_part <- function(truth_df, i) {
  part <- truth_chr_field(truth_df, "html_part", i, "")
  if (nzchar(part)) {
    return(part)
  }
  stat <- tolower(truth_chr_field(truth_df, "statistic", i, "coef"))
  if (stat %in% c("z", "zval", "zstat")) {
    return("z")
  }
  if (stat %in% c("t", "tstat", "t.stat", "t_stat")) {
    return("t")
  }
  if (stat %in% c("se", "std.error", "stderr", "std_err")) {
    return("se")
  }
  if (stat %in% c("p", "pval", "pvalue", "p.value", "p_value")) {
    return("p")
  }
  if (stat %in% c("nobs", "n", "obs", "observations")) {
    return("nobs")
  }
  if (stat %in% c("r2", "r.squared", "rsquared", "r_squared")) {
    return("r2")
  }
  if (stat %in% c("mean", "min", "max", "sd", "corr", "att", "alpha", "diff")) {
    return(stat)
  }
  if (stat %in% c("me", "mean_cdf", "mean_ruf")) {
    return("coef")
  }
  "coef"
}

#' Load a study extract function for coefficient audit, if defined
#' @keywords internal
load_substantive_extract_fn <- function(study_root, what) {
  path <- substantive_check_path(study_root, what)
  if (!nzchar(path)) {
    return(NULL)
  }
  env <- new.env(parent = globalenv())
  env$study_root <- study_root
  env$step_id <- what
  env$load_step_truth <- function(what = env$step_id, meta = NULL) {
    load_step_truth(env$study_root, what, meta = meta)
  }
  env$claim_matches <- claim_matches
  env$model_term_stat <- model_term_stat
  tryCatch(
    source_substantive_check_helpers(study_root, env),
    error = function(e) NULL
  )
  tryCatch(
    sys.source(path, envir = env, keep.source = FALSE),
    error = function(e) NULL
  )
  fn_name <- paste0("substantive_extract_", gsub("[^a-zA-Z0-9_]", "_", what))
  if (exists(fn_name, envir = env, inherits = FALSE)) {
    return(get(fn_name, envir = env, inherits = FALSE))
  }
  NULL
}

#' Generic extract of truth-table statistics from a replication object
#' @keywords internal
generic_extract_truth_values <- function(object, truth_df) {
  n <- nrow(truth_df)
  vapply(seq_len(n), function(i) {
    stat <- truth_chr_field(truth_df, "statistic", i, "coef")
    term <- truth_chr_field(truth_df, "term", i, "")
    variable <- truth_chr_field(truth_df, "variable", i, "")
    model_id <- truth_chr_field(truth_df, "model", i, "")
    channel <- truth_chr_field(truth_df, "channel", i, "")
    target <- object
    if (nzchar(model_id) && is.list(object) && !is.data.frame(object) &&
        model_id %in% names(object)) {
      target <- object[[model_id]]
    }
    tryCatch(
      {
        if (is.data.frame(object) && nzchar(variable) && "id" %in% names(object)) {
          row <- object[object$id == variable, , drop = FALSE]
          if (!nrow(row)) {
            return(NA_real_)
          }
          col <- switch(
            tolower(stat),
            mean = "Mean",
            min = "Min",
            max = "Max",
            n = "N",
            nobs = "N",
            stat
          )
          if (!col %in% names(row) && stat %in% names(row)) {
            col <- stat
          }
          return(as.numeric(row[[col]][[1]]))
        }
        if (identical(tolower(stat), "nobs") || identical(tolower(stat), "n")) {
          if (!is.null(target$nobs)) {
            return(as.numeric(target$nobs))
          }
          return(as.numeric(stats::nobs(target)))
        }
        if (nzchar(channel) && !is.null(target$coefficients) && is.matrix(target$coefficients)) {
          b <- unname(target$coefficients[channel, term])
          se <- if (!is.null(target$se)) unname(target$se[channel, term]) else NA_real_
          if (identical(tolower(stat), "coef")) {
            return(as.numeric(b))
          }
          if (identical(tolower(stat), "se")) {
            return(as.numeric(se))
          }
          if (identical(tolower(stat), "z")) {
            return(abs(as.numeric(b) / as.numeric(se)))
          }
        }
        if (!is.null(target$coefficients) && !is.matrix(target$coefficients) &&
            term %in% names(target$coefficients)) {
          b <- unname(target$coefficients[[term]])
          se <- if (!is.null(target$se) && term %in% names(target$se)) {
            unname(target$se[[term]])
          } else {
            NA_real_
          }
          if (identical(tolower(stat), "coef")) {
            return(as.numeric(b))
          }
          if (identical(tolower(stat), "se")) {
            return(as.numeric(se))
          }
          if (identical(tolower(stat), "z")) {
            return(abs(as.numeric(b) / as.numeric(se)))
          }
        }
        as.numeric(model_term_stat(target, term, stat))
      },
      error = function(e) NA_real_
    )
  }, numeric(1))
}

#' Extract replicated values aligned with a truth table
#' @keywords internal
extract_truth_values <- function(object, truth_df, study_root, what) {
  extract_fn <- load_substantive_extract_fn(study_root, what)
  if (is.function(extract_fn)) {
    got <- tryCatch(extract_fn(object), error = function(e) NULL)
    if (!is.null(got) && length(got) == nrow(truth_df)) {
      return(suppressWarnings(as.numeric(got)))
    }
  }
  generic_extract_truth_values(object, truth_df)
}

#' Build coefficient-level rows for one exhibit
#' @keywords internal
build_exhibit_coef_audit <- function(
  object,
  study_root,
  what,
  doi = "",
  folder = "",
  exhibit_label = NULL
) {
  truth <- load_step_truth(study_root, what)
  if (is.null(truth) || !nrow(truth)) {
    return(empty_coef_audit_df())
  }
  extracted <- extract_truth_values(object, truth, study_root, what)
  published_col <- tryCatch(
    truth_expected_column(truth, "published"),
    error = function(e) NA_character_
  )
  exhibit <- exhibit_label %|na|% what
  rows <- lapply(seq_len(nrow(truth)), function(i) {
    published <- if (!is.na(published_col)) {
      suppressWarnings(as.numeric(truth[[published_col]][[i]]))
    } else {
      NA_real_
    }
    replicated <- extracted[[i]]
    corrected <- truth_num_field(truth, "value_corrected", i)
    digits <- truth_num_field(truth, "digits", i)
    tolerance <- truth_num_field(truth, "tolerance", i)
    status <- classify_coef_claim(
      replicated,
      published,
      corrected = corrected,
      known_flag = truth_known_flag(truth_chr_field(truth, "known_deviation", i, "")),
      digits = digits,
      tolerance = tolerance
    )
    note <- truth_chr_field(truth, "note", i, "")
    if (!nzchar(note) && identical(status, "known") && is.finite(corrected)) {
      note <- paste0("Matches corrected/accepted value ", corrected)
    }
    abs_diff <- if (is.finite(replicated) && is.finite(published)) {
      abs(replicated - published)
    } else {
      NA_real_
    }
    printed_match <- claim_printed_match(replicated, published, digits = digits)
    within_tolerance <- claim_within_tolerance(
      replicated,
      published,
      tolerance = claim_effective_tolerance(digits, tolerance)
    )
    data.frame(
      doi = as.character(doi %|na|% ""),
      folder = as.character(folder %|na|% ""),
      exhibit = as.character(exhibit),
      claim_id = truth_chr_field(truth, "claim_id", i, as.character(i)),
      term = truth_chr_field(
        truth,
        "term",
        i,
        truth_chr_field(truth, "variable", i, "")
      ),
      statistic = truth_chr_field(truth, "statistic", i, ""),
      published = published,
      corrected = corrected,
      replicated = replicated,
      abs_diff = abs_diff,
      pass = identical(status, "match"),
      known = identical(status, "known"),
      status = status,
      note = note,
      html_row = truth_chr_field(truth, "html_row", i, ""),
      html_col = truth_chr_field(truth, "html_col", i, ""),
      html_part = truth_html_part(truth, i),
      digits = suppressWarnings(as.integer(digits)),
      tolerance = tolerance,
      printed_match = printed_match,
      within_tolerance = within_tolerance,
      model = truth_chr_field(truth, "model", i, ""),
      variable = truth_chr_field(truth, "variable", i, ""),
      sample = truth_chr_field(truth, "sample", i, ""),
      column = truth_chr_field(truth, "column", i, truth_chr_field(truth, "col", i, "")),
      treat = truth_chr_field(truth, "treat", i, ""),
      outcome = truth_chr_field(truth, "outcome", i, ""),
      method = truth_chr_field(truth, "method", i, ""),
      html_outcome = truth_chr_field(truth, "html_outcome", i, ""),
      html_method = truth_chr_field(truth, "html_method", i, ""),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

#' Cap a coefficient audit table: failures and known deviations first
#'
#' @keywords internal
cap_coef_audit_report <- function(
  df,
  max_rows = AUDIT_COEF_MAX_ROWS,
  max_bytes = AUDIT_COEF_MAX_BYTES
) {
  if (is.null(df) || !nrow(df)) {
    return(list(report = empty_coef_audit_df(), truncated = FALSE, n_claims = 0L))
  }
  status <- as.character(df$status %|na|% ifelse(df$pass %in% TRUE, "match", "fail"))
  rank <- ifelse(status == "fail", 1L, ifelse(status == "known", 2L, 3L))
  df <- df[order(rank, df$exhibit, df$claim_id), , drop = FALSE]
  rownames(df) <- NULL
  n_claims <- nrow(df)
  truncated <- FALSE
  if (nrow(df) > max_rows) {
    df <- df[seq_len(max_rows), , drop = FALSE]
    truncated <- TRUE
  }
  csv_bytes <- function(x) {
    tmp <- tempfile(fileext = ".csv")
    on.exit(unlink(tmp), add = TRUE)
    utils::write.csv(x, tmp, row.names = FALSE, na = "")
    as.numeric(file.info(tmp)$size)
  }
  while (nrow(df) > 1L && csv_bytes(df) > max_bytes) {
    df <- df[seq_len(nrow(df) - 1L), , drop = FALSE]
    truncated <- TRUE
  }
  list(report = df, truncated = truncated, n_claims = n_claims)
}

#' Summary counts for a coefficient audit
#' @keywords internal
coef_audit_summary_counts <- function(df) {
  if (is.null(df) || !nrow(df)) {
    return(list(n_claims = 0L, n_match = 0L, n_fail = 0L, n_known = 0L))
  }
  status <- as.character(df$status)
  printed <- if ("printed_match" %in% names(df)) df$printed_match else rep(NA, nrow(df))
  within <- if ("within_tolerance" %in% names(df)) df$within_tolerance else rep(NA, nrow(df))
  list(
    n_claims = nrow(df),
    n_match = sum(status == "match", na.rm = TRUE),
    n_fail = sum(status == "fail", na.rm = TRUE),
    n_known = sum(status == "known", na.rm = TRUE),
    n_printed_fail = sum(!printed %in% TRUE, na.rm = TRUE),
    n_past_tolerance = sum(!within %in% TRUE & !is.na(within), na.rm = TRUE)
  )
}

#' Write a capped coefficient audit report into the registry
#' @keywords internal
write_study_coef_audit <- function(
  df,
  folder,
  doi = "",
  registry_root = NULL,
  max_rows = AUDIT_COEF_MAX_ROWS,
  max_bytes = AUDIT_COEF_MAX_BYTES
) {
  paths <- registry_audit_coef_paths(folder, registry_root)
  if (!nzchar(paths$csv)) {
    return(invisible(NULL))
  }
  dir.create(dirname(paths$csv), recursive = TRUE, showWarnings = FALSE)
  counts <- coef_audit_summary_counts(df)
  capped <- cap_coef_audit_report(df, max_rows = max_rows, max_bytes = max_bytes)
  utils::write.csv(capped$report, paths$csv, row.names = FALSE, na = "")
  summary <- c(
    list(
      schema = "audit_coef",
      doi = as.character(doi %|na|% ""),
      folder = as.character(folder),
      generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
      truncated = isTRUE(capped$truncated),
      n_written = nrow(capped$report),
      max_rows = as.integer(max_rows),
      max_bytes = as.integer(max_bytes),
      csv_bytes = as.numeric(file.info(paths$csv)$size)
    ),
    counts
  )
  jsonlite::write_json(summary, paths$json, auto_unbox = TRUE, pretty = TRUE)
  invisible(list(paths = paths, summary = summary, report = capped$report))
}

#' Whether a saved coefficient audit dropped claims to fit the size cap
#' @keywords internal
study_coef_audit_truncated <- function(folder, registry_root = NULL) {
  paths <- registry_audit_coef_paths(folder, registry_root)
  if (!nzchar(paths$json) || !file.exists(paths$json)) {
    return(FALSE)
  }
  meta <- tryCatch(jsonlite::fromJSON(paths$json), error = function(e) NULL)
  isTRUE(meta$truncated)
}

#' Read a study coefficient audit CSV when present
#' @keywords internal
read_study_coef_audit <- function(folder, registry_root = NULL) {
  paths <- registry_audit_coef_paths(folder, registry_root)
  if (!nzchar(paths$csv) || !file.exists(paths$csv)) {
    return(NULL)
  }
  utils::read.csv(paths$csv, stringsAsFactors = FALSE, check.names = FALSE)
}

#' Bind every saved coefficient audit in the registry
#' @keywords internal
read_registry_coef_audits <- function(registry_root = NULL) {
  dir <- registry_audit_coef_dir(registry_root)
  if (!nzchar(dir) || !dir.exists(dir)) {
    return(empty_coef_audit_df())
  }
  files <- list.files(dir, pattern = "\\.csv$", full.names = TRUE)
  if (!length(files)) {
    return(empty_coef_audit_df())
  }
  parts <- lapply(files, function(path) {
    tryCatch(
      utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE),
      error = function(e) NULL
    )
  })
  parts <- Filter(function(x) is.data.frame(x) && nrow(x) > 0L, parts)
  if (!length(parts)) {
    return(empty_coef_audit_df())
  }
  out <- do.call(rbind, parts)
  rownames(out) <- NULL
  out
}

#' Normalize display claims into a coefficient-audit table
#' @keywords internal
coef_audit_from_display_claims <- function(claims, doi = "", folder = "") {
  if (is.null(claims) || !is.data.frame(claims) || !nrow(claims)) {
    return(empty_coef_audit_df())
  }
  n <- nrow(claims)
  chr <- function(name, default = "") {
    if (name %in% names(claims)) {
      as.character(claims[[name]] %|na|% default)
    } else {
      rep(default, n)
    }
  }
  num <- function(name) {
    if (name %in% names(claims)) {
      suppressWarnings(as.numeric(claims[[name]]))
    } else {
      rep(NA_real_, n)
    }
  }
  published <- num("published")
  replicated <- num("replicated")
  abs_diff <- if ("abs_diff" %in% names(claims)) {
    num("abs_diff")
  } else {
    ifelse(is.finite(replicated) & is.finite(published), abs(replicated - published), NA_real_)
  }
  data.frame(
    doi = if ("doi" %in% names(claims) && any(nzchar(chr("doi")))) chr("doi") else rep(as.character(doi %|na|% ""), n),
    folder = if ("folder" %in% names(claims) && any(nzchar(chr("folder")))) chr("folder") else rep(as.character(folder %|na|% ""), n),
    exhibit = chr("exhibit"),
    claim_id = chr("claim_id"),
    term = chr("term", chr("variable")),
    statistic = chr("statistic"),
    published = published,
    corrected = num("corrected"),
    replicated = replicated,
    abs_diff = abs_diff,
    pass = if ("pass" %in% names(claims)) as.logical(claims$pass) else chr("status") == "match",
    known = if ("known" %in% names(claims)) as.logical(claims$known) else chr("status") == "known",
    status = chr("status"),
    note = chr("note"),
    html_row = chr("html_row"),
    html_col = chr("html_col"),
    html_part = chr("html_part"),
    digits = suppressWarnings(as.integer(num("digits"))),
    tolerance = num("tolerance"),
    printed_match = if ("printed_match" %in% names(claims)) as.logical(claims$printed_match) else rep(NA, n),
    within_tolerance = if ("within_tolerance" %in% names(claims)) as.logical(claims$within_tolerance) else rep(NA, n),
    model = chr("model"),
    variable = chr("variable"),
    sample = chr("sample"),
    column = chr("column"),
    treat = chr("treat"),
    outcome = chr("outcome"),
    method = chr("method"),
    html_outcome = chr("html_outcome"),
    html_method = chr("html_method"),
    stringsAsFactors = FALSE
  )
}

#' Build and write coefficient audits for one study from live objects
#' @keywords internal
write_study_coef_audit_from_objects <- function(
  objects,
  study_root,
  doi = "",
  folder = "",
  registry_root = NULL,
  labels = NULL
) {
  if (is.null(objects) || !length(objects) || is.null(study_root) || !dir.exists(study_root)) {
    return(invisible(NULL))
  }
  parts <- lapply(names(objects), function(what) {
    obj <- objects[[what]]
    if (is.null(obj)) {
      return(NULL)
    }
    tryCatch(
      build_exhibit_coef_audit(
        obj,
        study_root,
        what,
        doi = doi,
        folder = folder,
        exhibit_label = what
      ),
      error = function(e) NULL
    )
  })
  parts <- Filter(function(x) !is.null(x) && nrow(x) > 0L, parts)
  df <- if (length(parts)) do.call(rbind, parts) else empty_coef_audit_df()
  write_study_coef_audit(df, folder = folder, doi = doi, registry_root = registry_root)
}

#' Resolve local study root and registry folder for display highlighting
#' @keywords internal
coef_audit_display_context <- function(doi, repo = NULL, folder = NULL) {
  ctx <- tryCatch(paper_context(doi, repo = repo, folder = folder), error = function(e) NULL)
  study_root <- NULL
  if (!is.null(ctx$local_root) && dir.exists(ctx$local_root)) {
    study_root <- ctx$local_root
  }
  folder_chr <- as.character(folder %|na|% "")
  if (!nzchar(folder_chr) && !is.null(doi) && nzchar(as.character(doi[[1]] %|na|% ""))) {
    folder_chr <- tryCatch(doi_to_registry_folder(doi), error = function(e) "")
  }
  list(study_root = study_root, folder = folder_chr, ctx = ctx)
}

#' Claims used to highlight a displayed table
#'
#' Prefers the registry coefficient audit report for this exhibit. Falls back
#' to truth-table locators plus numbers parsed from the displayed HTML.
#'
#' @keywords internal
display_coef_claims <- function(
  html,
  doi,
  what,
  repo = NULL,
  folder = NULL,
  study_root = NULL,
  prefer_report = TRUE
) {
  info <- coef_audit_display_context(doi, repo = repo, folder = folder)
  if ((is.null(info$study_root) || !dir.exists(info$study_root)) &&
      !is.null(study_root) && dir.exists(study_root)) {
    info$study_root <- study_root
  }
  if (isTRUE(prefer_report)) {
    report <- read_study_coef_audit(info$folder)
    if (!is.null(report) && nrow(report) && "exhibit" %in% names(report)) {
      sub <- report[as.character(report$exhibit) == as.character(what), , drop = FALSE]
      if (nrow(sub)) {
        use_report <- !study_coef_audit_truncated(info$folder)
        if (!use_report && !is.null(info$study_root)) {
          truth <- load_step_truth(info$study_root, what)
          use_report <- is.null(truth) || !nrow(truth) ||
            all(as.character(truth$claim_id) %in% as.character(sub$claim_id))
        } else if (!use_report) {
          use_report <- TRUE
        }
        if (isTRUE(use_report)) {
          return(sub)
        }
      }
    }
  }
  if (is.null(info$study_root)) {
    return(NULL)
  }
  truth <- load_step_truth(info$study_root, what)
  if (is.null(truth) || !nrow(truth)) {
    return(NULL)
  }
  blocks <- extract_html_table_contexts(html)
  published_col <- tryCatch(truth_expected_column(truth, "published"), error = function(e) NA_character_)
  rows <- lapply(seq_len(nrow(truth)), function(i) {
    html_part <- truth_html_part(truth, i)
    claim_stub <- truth[i, , drop = FALSE]
    claim_stub$html_part <- html_part
    displayed <- NA_real_
    html_row <- truth_chr_field(truth, "html_row", i, "")
    html_col <- truth_chr_field(truth, "html_col", i, "")
    located <- FALSE
    hit <- locate_claim_block(blocks, claim_stub)
    if (!is.null(hit)) {
      parsed <- hit$parsed
      loc <- hit$loc
      if (loc$row <= length(parsed$rows) &&
          loc$col <= length(parsed$rows[[loc$row]]$cells)) {
        displayed <- extract_html_part_number(
          parsed$rows[[loc$row]]$cells[[loc$col]],
          html_part
        )
      }
      located_label <- parsed$rows[[loc$row]]$label
      if (nzchar(located_label)) {
        html_row <- located_label
      } else if (loc$row > 1L && nzchar(parsed$rows[[loc$row - 1L]]$label)) {
        html_row <- parsed$rows[[loc$row - 1L]]$label
      }
      html_col <- parsed$headers[[loc$col]]
      located <- TRUE
    }
    published <- if (!is.na(published_col)) {
      suppressWarnings(as.numeric(truth[[published_col]][[i]]))
    } else {
      NA_real_
    }
    corrected <- truth_num_field(truth, "value_corrected", i)
    digits <- truth_num_field(truth, "digits", i)
    tolerance <- truth_num_field(truth, "tolerance", i)
    status <- if (!isTRUE(located)) {
      ""
    } else {
      classify_coef_claim(
        displayed,
        published,
        corrected = corrected,
        known_flag = truth_known_flag(truth_chr_field(truth, "known_deviation", i, "")),
        digits = digits,
        tolerance = tolerance
      )
    }
    out <- data.frame(
      exhibit = what,
      claim_id = truth_chr_field(truth, "claim_id", i, as.character(i)),
      published = published,
      corrected = corrected,
      replicated = displayed,
      status = status,
      pass = identical(status, "match"),
      known = identical(status, "known"),
      note = truth_chr_field(truth, "note", i, ""),
      html_row = html_row,
      html_col = html_col,
      html_part = html_part,
      statistic = truth_chr_field(truth, "statistic", i, ""),
      term = truth_chr_field(truth, "term", i, truth_chr_field(truth, "variable", i, "")),
      model = truth_chr_field(truth, "model", i, ""),
      variable = truth_chr_field(truth, "variable", i, ""),
      unit = truth_chr_field(truth, "unit", i, ""),
      row = truth_chr_field(truth, "row", i, ""),
      column = truth_chr_field(truth, "column", i, truth_chr_field(truth, "col", i, "")),
      sample = truth_chr_field(truth, "sample", i, ""),
      treat = truth_chr_field(truth, "treat", i, ""),
      outcome = truth_chr_field(truth, "outcome", i, ""),
      method = truth_chr_field(truth, "method", i, ""),
      html_outcome = truth_chr_field(truth, "html_outcome", i, ""),
      html_method = truth_chr_field(truth, "html_method", i, ""),
      digits = suppressWarnings(as.integer(digits)),
      tolerance = tolerance,
      printed_match = if (isTRUE(located)) claim_printed_match(displayed, published, digits) else NA,
      within_tolerance = if (isTRUE(located)) {
        claim_within_tolerance(
          displayed,
          published,
          tolerance = claim_effective_tolerance(digits, tolerance)
        )
      } else {
        NA
      },
      stringsAsFactors = FALSE
    )
    out
  })
  do.call(rbind, rows)
}
