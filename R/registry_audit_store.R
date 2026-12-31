#' Incremental registry audit job store (`audit_jobs.csv`)
#'
#' Flat CSV of per-job audit rows. [write_registry_audit_record()] upserts
#' audited jobs and rebuilds derived \code{audit_summary.json} from the
#' **full** CSV so a one-DOI audit never wipes the portfolio health bar.
#'
#' @name registry_audit_store
#' @keywords internal
NULL

#' Canonical column order for \code{audit_jobs.csv}
#' @keywords internal
AUDIT_JOBS_COLUMNS <- c(
  "doi",
  "folder",
  "title",
  "object",
  "object_label",
  "type",
  "engine",
  "success",
  "run_ok",
  "substantive_ok",
  "seconds",
  "runtime_category",
  "timed_out",
  "skipped",
  "timeout_seconds",
  "error_snippet",
  "progress_category",
  "last_checked_at",
  "last_success_at",
  "source"
)

#' Path to the registry audit jobs CSV
#'
#' @param registry_root Optional registry repository root.
#' @return Character path, or \code{""} if the registry root is unknown.
#' @keywords internal
registry_audit_jobs_path <- function(registry_root = NULL) {
  root <- registry_root %|na|% getOption("replicateEverything.registry_root", NULL)
  if (is.null(root) || !nzchar(root)) {
    root <- auto_detect_registry_root()
  }
  if (is.null(root) || !nzchar(root)) {
    return("")
  }
  file.path(root, "audit_jobs.csv")
}

#' Empty audit-jobs data frame with the canonical schema
#' @keywords internal
empty_audit_jobs_df <- function() {
  data.frame(
    doi = character(0),
    folder = character(0),
    title = character(0),
    object = character(0),
    object_label = character(0),
    type = character(0),
    engine = character(0),
    success = logical(0),
    run_ok = logical(0),
    substantive_ok = logical(0),
    seconds = numeric(0),
    runtime_category = character(0),
    timed_out = logical(0),
    skipped = logical(0),
    timeout_seconds = numeric(0),
    error_snippet = character(0),
    progress_category = character(0),
    last_checked_at = character(0),
    last_success_at = character(0),
    source = character(0),
    stringsAsFactors = FALSE
  )
}

#' Normalize a UTC timestamp string for CSV storage
#' @keywords internal
audit_jobs_format_time <- function(x) {
  if (inherits(x, "POSIXt")) {
    return(format(x, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
  }
  x <- trimws(as.character(x[[1]] %|na|% x %|na|% ""))
  if (!nzchar(x) || identical(x, "NA")) {
    return(NA_character_)
  }
  x
}

#' Stable upsert key for a job row (doi x object x engine)
#' @keywords internal
audit_jobs_row_key <- function(doi, object, engine) {
  doi_n <- vapply(
    as.character(doi %|na|% ""),
    function(d) {
      d <- trimws(d)
      if (!nzchar(d)) {
        return("")
      }
      tryCatch(normalize_doi(d), error = function(e) d)
    },
    character(1)
  )
  obj <- trimws(as.character(object %|na|% ""))
  obj[is.na(obj)] <- ""
  eng <- tolower(trimws(as.character(engine %|na|% "")))
  eng[is.na(eng)] <- ""
  paste(doi_n, obj, eng, sep = "\t")
}

#' Coerce CSV / R logical-ish values to logical (preserving NA)
#' @keywords internal
audit_jobs_as_logical <- function(x) {
  if (is.logical(x)) {
    return(x)
  }
  x_chr <- trimws(tolower(as.character(x)))
  out <- rep(NA, length(x_chr))
  out[x_chr %in% c("true", "t", "1", "yes")] <- TRUE
  out[x_chr %in% c("false", "f", "0", "no")] <- FALSE
  out
}

#' Ensure a data frame has the audit-jobs schema (fill missing cols)
#' @keywords internal
normalize_audit_jobs_df <- function(df) {
  if (is.null(df) || !is.data.frame(df) || nrow(df) == 0L) {
    return(empty_audit_jobs_df())
  }
  n <- nrow(df)
  defaults <- list(
    doi = "",
    folder = "",
    title = "",
    object = "",
    object_label = "",
    type = "",
    engine = "",
    success = NA,
    run_ok = NA,
    substantive_ok = NA,
    seconds = NA_real_,
    runtime_category = "",
    timed_out = FALSE,
    skipped = FALSE,
    timeout_seconds = NA_real_,
    error_snippet = "",
    progress_category = "",
    last_checked_at = NA_character_,
    last_success_at = NA_character_,
    source = ""
  )
  for (nm in names(defaults)) {
    if (!nm %in% names(df)) {
      df[[nm]] <- rep(defaults[[nm]], n)
    }
  }
  df$doi <- as.character(df$doi %|na|% "")
  df$folder <- as.character(df$folder %|na|% "")
  df$title <- as.character(df$title %|na|% "")
  df$object <- as.character(df$object %|na|% "")
  df$object_label <- as.character(df$object_label %|na|% "")
  df$type <- as.character(df$type %|na|% "")
  df$engine <- as.character(df$engine %|na|% "")
  df$success <- audit_jobs_as_logical(df$success)
  df$run_ok <- audit_jobs_as_logical(df$run_ok)
  df$substantive_ok <- audit_jobs_as_logical(df$substantive_ok)
  df$seconds <- as.numeric(df$seconds)
  df$runtime_category <- as.character(df$runtime_category %|na|% "")
  df$timed_out <- audit_jobs_as_logical(df$timed_out)
  df$timed_out[is.na(df$timed_out)] <- FALSE
  df$skipped <- audit_jobs_as_logical(df$skipped)
  df$skipped[is.na(df$skipped)] <- FALSE
  df$timeout_seconds <- as.numeric(df$timeout_seconds)
  df$error_snippet <- as.character(df$error_snippet %|na|% "")
  df$error_snippet[is.na(df$error_snippet)] <- ""
  df$progress_category <- as.character(df$progress_category %|na|% "")
  df$last_checked_at <- as.character(df$last_checked_at %|na|% "")
  df$last_success_at <- as.character(df$last_success_at %|na|% "")
  df$source <- as.character(df$source %|na|% "")

  # Recompute progress_category when blank.
  blank_cat <- !nzchar(trimws(df$progress_category)) |
    is.na(df$progress_category)
  if (any(blank_cat)) {
    df$progress_category[blank_cat] <- vapply(
      which(blank_cat),
      function(i) {
        audit_progress_category(
          success = df$success[[i]],
          timed_out = df$timed_out[[i]],
          skipped = df$skipped[[i]],
          substantive_ok = df$substantive_ok[[i]],
          error_snippet = df$error_snippet[[i]]
        )
      },
      character(1)
    )
  }

  df[, AUDIT_JOBS_COLUMNS, drop = FALSE]
}

#' Read \code{audit_jobs.csv} from the registry
#'
#' @param registry_root Optional registry root.
#' @return Data frame (possibly empty) with canonical columns.
#' @keywords internal
read_registry_audit_jobs <- function(registry_root = NULL) {
  path <- registry_audit_jobs_path(registry_root)
  if (!nzchar(path) || !file.exists(path)) {
    return(empty_audit_jobs_df())
  }
  raw <- tryCatch(
    utils::read.csv(path, stringsAsFactors = FALSE, na.strings = c("NA", "")),
    error = function(e) NULL
  )
  if (is.null(raw)) {
    # Mid-write / truncated CSV: retry once, then fail soft.
    Sys.sleep(0.15)
    raw <- tryCatch(
      utils::read.csv(path, stringsAsFactors = FALSE, na.strings = c("NA", "")),
      error = function(e) NULL
    )
  }
  if (is.null(raw)) {
    return(empty_audit_jobs_df())
  }
  tryCatch(
    normalize_audit_jobs_df(raw),
    error = function(e) empty_audit_jobs_df()
  )
}

#' Write audit jobs CSV atomically
#' @keywords internal
write_registry_audit_jobs <- function(jobs, registry_root = NULL) {
  path <- registry_audit_jobs_path(registry_root)
  if (!nzchar(path)) {
    stop("Could not resolve registry root for audit jobs CSV.", call. = FALSE)
  }
  jobs <- normalize_audit_jobs_df(jobs)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".tmp")
  utils::write.csv(jobs, tmp, row.names = FALSE, na = "")
  if (file.exists(path)) {
    unlink(path)
  }
  ok <- file.rename(tmp, path)
  if (!isTRUE(ok)) {
    file.copy(tmp, path, overwrite = TRUE)
    unlink(tmp)
  }
  invisible(path)
}

#' Look up bake / artifact fallback for last_success_at
#'
#' Prefers \code{recorded_at} from study bake timings; else artifact mtime.
#'
#' @keywords internal
audit_job_bake_success_at <- function(
  doi,
  object,
  engine = NULL,
  repo = NULL,
  folder = NULL,
  study_root = NULL
) {
  object <- as.character(object[[1]] %|na|% "")
  if (!nzchar(object)) {
    return(NA_character_)
  }

  root <- study_root
  if (is.null(root) || !nzchar(as.character(root[[1]] %|na|% ""))) {
    root <- tryCatch(
      resolve_local_study_folder(doi),
      error = function(e) NULL
    )
  }
  if (is.null(root) && !is.null(folder) && nzchar(as.character(folder[[1]] %|na|% ""))) {
    folders_root <- getOption("replicateEverything.study_folders_root", NULL)
    if (!is.null(folders_root) && nzchar(folders_root)) {
      cand <- file.path(folders_root, as.character(folder[[1]]))
      if (dir.exists(cand)) {
        root <- cand
      }
    }
  }

  if (!is.null(root) && nzchar(as.character(root[[1]] %|na|% ""))) {
    timings <- tryCatch(
      read_study_replication_timings(root),
      error = function(e) list(steps = list())
    )
    rec <- timings$steps[[object]]
    if (is.list(rec)) {
      at <- audit_jobs_format_time(rec$recorded_at %|na|% "")
      if (!is.na(at) && nzchar(at)) {
        return(at)
      }
    }
  }

  art <- tryCatch(
    local_artifact_path(
      doi,
      object,
      repo = repo,
      folder = folder,
      language = engine
    ),
    error = function(e) NULL
  )
  if (!is.null(art) && nzchar(art) && file.exists(art)) {
    info <- file.info(art)
    mtime <- info$mtime[[1]]
    if (inherits(mtime, "POSIXt") && !is.na(mtime)) {
      return(audit_jobs_format_time(mtime))
    }
  }
  NA_character_
}

#' Convert audit results data frame rows into CSV job rows
#'
#' @param results Audit results data frame.
#' @param checked_at POSIXct or character UTC timestamp for this write.
#' @param source Provenance label (\code{"audit"}, \code{"bake"}, \ldots).
#' @param prior_jobs Optional existing jobs (to preserve \code{last_success_at}).
#' @return Normalized jobs data frame.
#' @keywords internal
audit_results_to_jobs_rows <- function(
  results,
  checked_at,
  source = "audit",
  prior_jobs = NULL
) {
  if (is.null(results) || !is.data.frame(results) || nrow(results) == 0L) {
    return(empty_audit_jobs_df())
  }
  checked <- audit_jobs_format_time(checked_at)
  prior <- normalize_audit_jobs_df(prior_jobs)
  prior_keys <- if (nrow(prior)) {
    audit_jobs_row_key(prior$doi, prior$object, prior$engine)
  } else {
    character(0)
  }

  n <- nrow(results)
  folder <- if ("folder" %in% names(results)) {
    as.character(results$folder)
  } else {
    rep("", n)
  }
  success <- audit_jobs_as_logical(results$success)
  timed_out <- audit_jobs_as_logical(results$timed_out)
  timed_out[is.na(timed_out)] <- FALSE
  skipped <- if ("skipped" %in% names(results)) {
    audit_jobs_as_logical(results$skipped)
  } else {
    rep(FALSE, n)
  }
  skipped[is.na(skipped)] <- FALSE
  substantive_ok <- if ("substantive_ok" %in% names(results)) {
    audit_jobs_as_logical(results$substantive_ok)
  } else {
    rep(NA, n)
  }
  run_ok <- if ("run_ok" %in% names(results)) {
    audit_jobs_as_logical(results$run_ok)
  } else {
    success
  }
  err <- if ("error_snippet" %in% names(results)) {
    as.character(results$error_snippet)
  } else {
    rep("", n)
  }
  err[is.na(err)] <- ""

  progress <- vapply(
    seq_len(n),
    function(i) {
      audit_progress_category(
        success = success[[i]],
        timed_out = timed_out[[i]],
        skipped = skipped[[i]],
        substantive_ok = substantive_ok[[i]],
        error_snippet = err[[i]]
      )
    },
    character(1)
  )

  keys <- audit_jobs_row_key(results$doi, results$object, results$engine)
  last_success <- rep(NA_character_, n)
  for (i in seq_len(n)) {
    if (isTRUE(success[[i]])) {
      last_success[[i]] <- checked
      next
    }
    # Preserve prior successful audit time when this pass failed/timed out.
    hit <- match(keys[[i]], prior_keys)
    if (!is.na(hit)) {
      prev <- audit_jobs_format_time(prior$last_success_at[[hit]])
      if (!is.na(prev) && nzchar(prev)) {
        last_success[[i]] <- prev
        next
      }
    }
    # Bake / artifact mtime fallback.
    last_success[[i]] <- audit_job_bake_success_at(
      results$doi[[i]],
      results$object[[i]],
      engine = results$engine[[i]],
      folder = folder[[i]]
    )
  }

  out <- data.frame(
    doi = as.character(results$doi),
    folder = folder,
    title = as.character(results$title %|na|% ""),
    object = as.character(results$object %|na|% ""),
    object_label = as.character(results$object_label %|na|% ""),
    type = as.character(results$type %|na|% ""),
    engine = as.character(results$engine %|na|% ""),
    success = success,
    run_ok = run_ok,
    substantive_ok = substantive_ok,
    seconds = as.numeric(results$seconds),
    runtime_category = as.character(results$runtime_category %|na|% ""),
    timed_out = timed_out,
    skipped = skipped,
    timeout_seconds = as.numeric(results$timeout_seconds %|na|% NA_real_),
    error_snippet = err,
    progress_category = progress,
    last_checked_at = rep(checked, n),
    last_success_at = last_success,
    source = rep(as.character(source[[1]] %|na|% "audit"), n),
    stringsAsFactors = FALSE
  )
  normalize_audit_jobs_df(out)
}

#' Upsert job rows into the registry CSV (by doi x object x engine)
#'
#' @param new_rows Jobs data frame to merge in.
#' @param registry_root Registry root.
#' @return Invisibly, the merged jobs data frame.
#' @keywords internal
upsert_registry_audit_jobs <- function(new_rows, registry_root = NULL) {
  existing <- read_registry_audit_jobs(registry_root)
  incoming <- normalize_audit_jobs_df(new_rows)
  if (nrow(incoming) == 0L) {
    return(invisible(existing))
  }

  # Preserve prior last_success_at when this pass is not a success.
  if (nrow(existing) > 0L) {
    exist_keys <- audit_jobs_row_key(existing$doi, existing$object, existing$engine)
    new_keys <- audit_jobs_row_key(incoming$doi, incoming$object, incoming$engine)
    for (i in seq_len(nrow(incoming))) {
      if (isTRUE(incoming$success[[i]])) {
        next
      }
      cur <- audit_jobs_format_time(incoming$last_success_at[[i]])
      if (!is.na(cur) && nzchar(cur)) {
        next
      }
      hit <- match(new_keys[[i]], exist_keys)
      if (!is.na(hit)) {
        prev <- audit_jobs_format_time(existing$last_success_at[[hit]])
        if (!is.na(prev) && nzchar(prev)) {
          incoming$last_success_at[[i]] <- prev
        }
      }
    }
  }

  if (nrow(existing) == 0L) {
    write_registry_audit_jobs(incoming, registry_root)
    return(invisible(incoming))
  }

  exist_keys <- audit_jobs_row_key(existing$doi, existing$object, existing$engine)
  new_keys <- audit_jobs_row_key(incoming$doi, incoming$object, incoming$engine)
  keep <- existing[!exist_keys %in% new_keys, , drop = FALSE]
  merged <- rbind(keep, incoming)
  rownames(merged) <- NULL
  ord <- order(
    as.character(merged$doi),
    as.character(merged$object),
    as.character(merged$engine)
  )
  merged <- merged[ord, , drop = FALSE]
  write_registry_audit_jobs(merged, registry_root)
  invisible(merged)
}

#' Convert jobs CSV rows back to an audit results-like data frame
#' @keywords internal
audit_jobs_to_results <- function(jobs) {
  jobs <- normalize_audit_jobs_df(jobs)
  if (nrow(jobs) == 0L) {
    return(data.frame(
      doi = character(0),
      title = character(0),
      object = character(0),
      object_label = character(0),
      type = character(0),
      engine = character(0),
      success = logical(0),
      run_ok = logical(0),
      substantive_ok = logical(0),
      seconds = numeric(0),
      runtime_category = character(0),
      timed_out = logical(0),
      skipped = logical(0),
      timeout_seconds = numeric(0),
      error_snippet = character(0),
      stringsAsFactors = FALSE
    ))
  }
  data.frame(
    doi = jobs$doi,
    title = jobs$title,
    object = jobs$object,
    object_label = jobs$object_label,
    type = jobs$type,
    engine = jobs$engine,
    success = jobs$success,
    run_ok = jobs$run_ok,
    substantive_ok = jobs$substantive_ok,
    seconds = jobs$seconds,
    runtime_category = jobs$runtime_category,
    timed_out = jobs$timed_out,
    skipped = jobs$skipped,
    timeout_seconds = jobs$timeout_seconds,
    error_snippet = jobs$error_snippet,
    stringsAsFactors = FALSE
  )
}

#' Build summary list + progress counts from full jobs CSV
#' @keywords internal
summary_from_audit_jobs <- function(jobs, meta = list()) {
  jobs <- normalize_audit_jobs_df(jobs)
  results <- audit_jobs_to_results(jobs)
  progress <- audit_progress_counts(results = results)

  n_ok <- sum(jobs$success %in% TRUE, na.rm = TRUE)
  n_skip <- sum(jobs$skipped %in% TRUE, na.rm = TRUE)
  n_fail <- sum(jobs$success %in% FALSE, na.rm = TRUE)
  n_timeout <- sum(jobs$timed_out %in% TRUE, na.rm = TRUE)
  n_substantive_fail <- sum(
    !is.na(jobs$substantive_ok) & !jobs$substantive_ok,
    na.rm = TRUE
  )
  n_studies <- length(unique(jobs$doi[nzchar(trimws(jobs$doi))]))

  list(
    studies = as.integer(meta$studies %|na|% n_studies),
    runs = nrow(jobs),
    success = n_ok,
    failed = n_fail,
    timed_out = n_timeout,
    skipped = n_skip,
    substantive_failed = n_substantive_fail,
    missing_engine = as.integer(progress[["missing_engine"]] %|na|% 0L),
    progress = as.list(progress),
    missing_source_repository = meta$missing_source_repository %|na|% list()
  )
}

#' Write derived \code{audit_summary.json} (+ RDS) from jobs CSV / audit meta
#'
#' @param jobs Full jobs data frame.
#' @param audit Optional latest \code{audit_everything} object (for patience /
#'   timestamps / missing_source on this write).
#' @param registry_root Registry root.
#' @return Invisibly, list of paths.
#' @keywords internal
write_derived_registry_audit_summary <- function(
  jobs,
  audit = NULL,
  registry_root = NULL
) {
  summary_path <- registry_audit_summary_path(registry_root)
  rds_path <- registry_audit_rds_path(registry_root)
  if (!nzchar(summary_path)) {
    stop("Could not resolve registry root for audit summary.", call. = FALSE)
  }

  meta <- list()
  if (!is.null(audit) && is.list(audit$summary)) {
    meta$missing_source_repository <- as.list(
      audit$summary$missing_source_repository %|na|% character(0)
    )
    # Prefer portfolio study count from index when present on this audit.
    if (!is.null(audit$summary$studies)) {
      # studies on a filtered audit is only the audited subset -- use CSV unique.
      meta$studies <- NULL
    }
  }
  sm <- summary_from_audit_jobs(jobs, meta = meta)

  finished_at <- if (!is.null(audit$finished_at)) {
    audit$finished_at
  } else {
    Sys.time()
  }
  started_at <- if (!is.null(audit$started_at)) {
    audit$started_at
  } else {
    finished_at
  }
  patience <- if (!is.null(audit$patience)) {
    audit$patience
  } else {
    NA_real_
  }

  payload <- list(
    patience = patience,
    started_at = audit_jobs_format_time(started_at),
    finished_at = audit_jobs_format_time(finished_at),
    studies = sm$studies,
    runs = sm$runs,
    success = sm$success,
    failed = sm$failed,
    timed_out = sm$timed_out,
    skipped = sm$skipped %|na|% 0L,
    substantive_failed = sm$substantive_failed %|na|% 0L,
    missing_engine = sm$missing_engine %|na|% 0L,
    progress = sm$progress,
    missing_source_repository = sm$missing_source_repository %|na|% list()
  )
  jsonlite::write_json(
    payload,
    summary_path,
    pretty = TRUE,
    auto_unbox = TRUE,
    null = "null"
  )

  # Rebuild RDS snapshot from full CSV so lookups see the portfolio.
  results <- audit_jobs_to_results(jobs)
  snap <- structure(
    list(
      patience = patience,
      substantive = audit$substantive %|na|% TRUE,
      collections = audit$collections %|na|% NULL,
      started_at = started_at,
      finished_at = finished_at,
      results = results,
      summary = sm
    ),
    class = "audit_everything"
  )
  saveRDS(snap, rds_path)

  # Invalidate session cache used by Shiny / runtime lookups.
  if (exists(".registry_audit_cache", inherits = TRUE)) {
    cache <- get(".registry_audit_cache", inherits = TRUE)
    if (is.environment(cache)) {
      rm(list = ls(cache, all.names = TRUE), envir = cache)
    }
  }

  # User-facing HTML is generated, not hand-edited. Recompile after every
  # successful store write (full or partial). refresh:false -- no second live audit.
  tryCatch(
    render_registry_audit_report(registry_root = registry_root, verbose = FALSE),
    error = function(e) {
      warning(
        "Could not recompile registry audit report after store write: ",
        conditionMessage(e),
        call. = FALSE
      )
    }
  )

  invisible(list(
    summary = summary_path,
    rds = rds_path,
    jobs = registry_audit_jobs_path(registry_root)
  ))
}

#' Rebuild \code{audit_summary.json} from the full audit jobs CSV
#'
#' Does not re-run audits. Use after manual CSV edits or after
#' [seed_registry_audit_jobs()].
#'
#' @param registry_root Optional registry repository root.
#' @return Invisibly, a list with paths \code{summary}, \code{rds}, \code{jobs}.
#' @keywords internal
refresh_registry_audit_summary <- function(registry_root = NULL) {
  if (!is.null(registry_root) && nzchar(registry_root) && dir.exists(registry_root)) {
    options(
      replicateEverything.registry_root = normalizePath(
        registry_root,
        winslash = "/",
        mustWork = FALSE
      )
    )
  }
  jobs <- read_registry_audit_jobs(registry_root)
  write_derived_registry_audit_summary(jobs, audit = NULL, registry_root = registry_root)
}

#' Seed / refresh audit jobs CSV from bake timings, artifacts, and prior RDS
#'
#' Populates missing studyxstep rows so the health bar is not empty before the
#' first full portfolio audit. Existing \code{source = "audit"} rows are kept;
#' bake/artifact rows only fill gaps (or refresh provisional bake rows).
#'
#' @param registry_root Optional registry root.
#' @param index Optional registry index (default [load_index()]).
#' @param from_rds If \code{TRUE}, migrate rows from \code{audit_latest.rds}
#'   when present.
#' @param from_bake If \code{TRUE}, add provisional ok rows from bake timings /
#'   local artifacts for jobs not yet in the CSV.
#' @param verbose Print progress.
#' @return Invisibly, list with \code{jobs} path, row counts, and summary paths.
#' @keywords internal
seed_registry_audit_jobs <- function(
  registry_root = NULL,
  index = NULL,
  from_rds = TRUE,
  from_bake = TRUE,
  verbose = TRUE
) {
  if (!is.null(registry_root) && nzchar(registry_root) && dir.exists(registry_root)) {
    options(
      replicateEverything.registry_root = normalizePath(
        registry_root,
        winslash = "/",
        mustWork = FALSE
      )
    )
    monorepo <- normalizePath(
      file.path(registry_root, ".."),
      winslash = "/",
      mustWork = FALSE
    )
    if (file.exists(file.path(monorepo, "registry", "index.csv"))) {
      tryCatch(configure_local_monorepo(monorepo), error = function(e) NULL)
    }
  }

  existing <- read_registry_audit_jobs(registry_root)
  n_before <- nrow(existing)
  checked <- audit_jobs_format_time(Sys.time())

  # 1) Migrate prior RDS results (audit provenance).
  if (isTRUE(from_rds)) {
    rds_path <- registry_audit_rds_path(registry_root)
    if (nzchar(rds_path) && file.exists(rds_path)) {
      snap <- tryCatch(readRDS(rds_path), error = function(e) NULL)
      if (!is.null(snap) && is.data.frame(snap$results) && nrow(snap$results) > 0L) {
        if (isTRUE(verbose)) {
          message("Seeding audit_jobs.csv from audit_latest.rds (", nrow(snap$results), " rows)")
        }
        rds_rows <- audit_results_to_jobs_rows(
          snap$results,
          checked_at = snap$finished_at %|na|% checked,
          source = "audit",
          prior_jobs = existing
        )
        existing <- upsert_registry_audit_jobs(rds_rows, registry_root)
      }
    }
  }

  # 2) Bake / artifact provisional rows for gaps.
  if (isTRUE(from_bake)) {
    if (is.null(index)) {
      index <- tryCatch(load_index(), error = function(e) NULL)
    }
    if (!is.null(index) && nrow(index) > 0L) {
      if (isTRUE(verbose)) {
        message("Seeding missing jobs from bake timings / artifacts")
      }
      bake_rows <- list()
      exist_keys <- audit_jobs_row_key(
        existing$doi,
        existing$object,
        existing$engine
      )
      for (i in seq_len(nrow(index))) {
        row <- index[i, , drop = FALSE]
        doi_raw <- as.character(row$doi[[1]] %|na|% "")
        doi <- if (nzchar(trimws(doi_raw))) {
          tryCatch(normalize_doi(doi_raw), error = function(e) doi_raw)
        } else if ("handle" %in% names(row)) {
          as.character(row$handle[[1]] %|na|% "")
        } else {
          ""
        }
        title <- as.character(row$title[[1]] %|na|% doi)
        folder <- if ("folder" %in% names(row)) {
          as.character(row$folder[[1]] %|na|% "")
        } else {
          ""
        }
        repo <- if ("repo" %in% names(row)) row$repo[[1]] else NULL

        reps <- tryCatch(
          list_replications(doi, repo = repo, folder = folder, include = "all"),
          error = function(e) NULL
        )
        if (is.null(reps)) {
          next
        }
        jobs <- tryCatch(
          audit_jobs_from_replications(reps),
          error = function(e) NULL
        )
        if (is.null(jobs) || nrow(jobs) == 0L) {
          next
        }

        study_root <- tryCatch(
          resolve_local_study_folder(doi),
          error = function(e) NULL
        )
        if (is.null(study_root) && nzchar(folder)) {
          folders_root <- getOption("replicateEverything.study_folders_root", NULL)
          if (!is.null(folders_root)) {
            cand <- file.path(folders_root, folder)
            if (dir.exists(cand)) {
              study_root <- cand
            }
          }
        }

        for (j in seq_len(nrow(jobs))) {
          job <- jobs[j, , drop = FALSE]
          what <- as.character(job$what[[1]] %|na|% "")
          engine <- as.character(job$engine[[1]] %|na|% "")
          label <- as.character(job$label[[1]] %|na|% what)
          type <- as.character(job$type[[1]] %|na|% "")
          skip_reason <- if ("skip_reason" %in% names(job)) {
            as.character(job$skip_reason[[1]] %|na|% "")
          } else {
            ""
          }
          key <- audit_jobs_row_key(doi, what, engine)
          if (key %in% exist_keys) {
            next
          }

          if (nzchar(skip_reason)) {
            err <- audit_error_snippet(skip_reason)
            cat <- audit_progress_category(
              skipped = TRUE,
              error_snippet = err
            )
            bake_rows[[length(bake_rows) + 1L]] <- data.frame(
              doi = doi,
              folder = folder,
              title = title,
              object = what,
              object_label = label,
              type = type,
              engine = engine,
              success = NA,
              run_ok = NA,
              substantive_ok = NA,
              seconds = NA_real_,
              runtime_category = NA_character_,
              timed_out = FALSE,
              skipped = TRUE,
              timeout_seconds = NA_real_,
              error_snippet = err,
              progress_category = cat,
              last_checked_at = checked,
              last_success_at = NA_character_,
              source = "yaml_skip",
              stringsAsFactors = FALSE
            )
            exist_keys <- c(exist_keys, key)
            next
          }

          bake_at <- audit_job_bake_success_at(
            doi,
            what,
            engine = engine,
            repo = repo,
            folder = folder,
            study_root = study_root
          )
          bake_secs <- tryCatch(
            lookup_study_replication_timing(study_root, what),
            error = function(e) NA_real_
          )
          has_bake <- (!is.na(bake_at) && nzchar(bake_at)) ||
            (is.finite(bake_secs) && bake_secs >= 0)

          if (!isTRUE(has_bake)) {
            next
          }

          bake_rows[[length(bake_rows) + 1L]] <- data.frame(
            doi = doi,
            folder = folder,
            title = title,
            object = what,
            object_label = label,
            type = type,
            engine = engine,
            success = TRUE,
            run_ok = TRUE,
            substantive_ok = NA,
            seconds = if (is.finite(bake_secs)) bake_secs else NA_real_,
            runtime_category = audit_runtime_category(bake_secs),
            timed_out = FALSE,
            skipped = FALSE,
            timeout_seconds = NA_real_,
            error_snippet = "",
            progress_category = "replicating",
            last_checked_at = checked,
            last_success_at = if (!is.na(bake_at) && nzchar(bake_at)) {
              bake_at
            } else {
              checked
            },
            source = "bake",
            stringsAsFactors = FALSE
          )
          exist_keys <- c(exist_keys, key)
        }
      }

      if (length(bake_rows) > 0L) {
        bake_df <- normalize_audit_jobs_df(do.call(rbind, bake_rows))
        if (isTRUE(verbose)) {
          message("Adding ", nrow(bake_df), " bake/artifact provisional job rows")
        }
        # Direct merge without re-deriving via audit_results_to_jobs_rows
        # (would overwrite source / success semantics).
        exist_now <- read_registry_audit_jobs(registry_root)
        exist_keys_now <- audit_jobs_row_key(
          exist_now$doi,
          exist_now$object,
          exist_now$engine
        )
        new_keys <- audit_jobs_row_key(bake_df$doi, bake_df$object, bake_df$engine)
        keep <- exist_now[!exist_keys_now %in% new_keys, , drop = FALSE]
        merged <- rbind(keep, bake_df)
        rownames(merged) <- NULL
        ord <- order(
          as.character(merged$doi),
          as.character(merged$object),
          as.character(merged$engine)
        )
        existing <- merged[ord, , drop = FALSE]
        write_registry_audit_jobs(existing, registry_root)
      }
    }
  }

  fill_bake_substantive_ok_from_artifacts(
    registry_root = registry_root,
    verbose = verbose
  )
  tryCatch(
    write_bake_coef_audits_from_artifacts(
      registry_root = registry_root,
      verbose = verbose
    ),
    error = function(e) {
      if (isTRUE(verbose)) {
        warning(
          "Could not write bake coefficient audits: ",
          conditionMessage(e),
          call. = FALSE
        )
      }
    }
  )
  tryCatch(
    rewrite_registry_exhibit_tocs_from_jobs(
      registry_root = registry_root,
      verbose = verbose
    ),
    error = function(e) {
      if (isTRUE(verbose)) {
        warning(
          "Could not rewrite exhibit TOCs after bake seed: ",
          conditionMessage(e),
          call. = FALSE
        )
      }
    }
  )

  paths <- refresh_registry_audit_summary(registry_root)
  jobs_final <- read_registry_audit_jobs(registry_root)
  if (isTRUE(verbose)) {
    message(
      "audit_jobs.csv: ", n_before, " -> ", nrow(jobs_final), " rows; ",
      "summary: ", paths$summary
    )
  }
  invisible(list(
    jobs = paths$jobs,
    summary = paths$summary,
    rds = paths$rds,
    rows_before = n_before,
    rows_after = nrow(jobs_final)
  ))
}

#' Read a baked HTML exhibit from a local study root
#' @keywords internal
study_baked_display_html <- function(study_root, what) {
  study_root <- as.character(study_root[[1]] %|na|% "")
  what <- as.character(what[[1]] %|na|% "")
  if (!nzchar(study_root) || !nzchar(what) || !dir.exists(study_root)) {
    return(NULL)
  }
  candidates <- c(
    file.path(study_root, "outputs", paste0(what, ".html")),
    file.path(study_root, "outputs", paste0(what, ".htm"))
  )
  hit <- candidates[file.exists(candidates)]
  if (!length(hit)) {
    return(NULL)
  }
  paste(readLines(hit[[1]], warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

#' Ground-truth verdict from displayed claims
#'
#' All claims must locate. Matches and known corrections pass; any fail,
#' blank, or unlocated claim fails closed.
#' @keywords internal
substantive_ok_from_display_claims <- function(claims) {
  if (is.null(claims) || !is.data.frame(claims) || !nrow(claims)) {
    return(NA)
  }
  status <- tolower(trimws(as.character(claims$status %|na|% "")))
  status[is.na(status)] <- ""
  if (any(!nzchar(status) | status %in% c("unlocated"))) {
    return(FALSE)
  }
  if (any(status == "fail")) {
    return(FALSE)
  }
  all(status %in% c("match", "known"))
}

# Registry folder for an audit job row
audit_job_registry_folder <- function(folder, doi) {
  folder_chr <- as.character(folder %|na|% "")
  if (length(folder_chr) && nzchar(folder_chr[[1]])) {
    return(folder_chr[[1]])
  }
  doi_chr <- as.character(doi %|na|% "")
  if (!length(doi_chr) || !nzchar(doi_chr[[1]])) {
    return("")
  }
  tryCatch(doi_to_registry_folder(doi_chr[[1]]), error = function(e) "")
}

#' Fill empty `substantive_ok` from baked HTML vs published truth
#'
#' Rows that already recorded a live check stay as written. Empty checks,
#' including bake rows and live rows that never stored a verdict, can show
#' Shiny ground-truth ticks once the baked table locates every truth claim.
#' @keywords internal
fill_bake_substantive_ok_from_artifacts <- function(
  registry_root = NULL,
  verbose = FALSE
) {
  if (!is.null(registry_root) && nzchar(registry_root) && dir.exists(registry_root)) {
    monorepo <- normalizePath(
      file.path(registry_root, ".."),
      winslash = "/",
      mustWork = FALSE
    )
    if (file.exists(file.path(monorepo, "registry", "index.csv"))) {
      tryCatch(configure_local_monorepo(monorepo), error = function(e) NULL)
    }
  }
  jobs <- read_registry_audit_jobs(registry_root)
  if (is.null(jobs) || !nrow(jobs)) {
    return(invisible(jobs))
  }
  changed <- FALSE
  n_filled <- 0L
  for (i in seq_len(nrow(jobs))) {
    if (isTRUE(jobs$skipped[[i]])) {
      next
    }
    if (!is.na(jobs$substantive_ok[[i]])) {
      next
    }
    doi <- as.character(jobs$doi[[i]] %|na|% "")
    folder <- audit_job_registry_folder(jobs$folder[[i]], doi)
    what <- as.character(jobs$object[[i]] %|na|% "")
    if (!nzchar(what)) {
      next
    }
    study_root <- tryCatch(
      resolve_local_study_folder(doi),
      error = function(e) NULL
    )
    if (is.null(study_root)) {
      folders_root <- getOption("replicateEverything.study_folders_root", NULL)
      if (!is.null(folders_root)) {
        cands <- c(
          if (nzchar(folder)) file.path(folders_root, folder) else character(0),
          if (nzchar(doi)) file.path(folders_root, study_folder_from_doi(doi)) else character(0)
        )
        hit <- cands[dir.exists(cands)]
        if (length(hit)) {
          study_root <- hit[[1]]
        }
      }
    }
    if (is.null(study_root) || !dir.exists(study_root)) {
      next
    }
    truth <- tryCatch(
      load_step_truth(study_root, what),
      error = function(e) NULL
    )
    if (is.null(truth) || !nrow(truth)) {
      next
    }
    html <- study_baked_display_html(study_root, what)
    if (is.null(html) || !nzchar(html)) {
      next
    }
    claims <- tryCatch(
      display_coef_claims(
        html,
        doi,
        what,
        folder = folder,
        study_root = study_root,
        prefer_report = FALSE
      ),
      error = function(e) NULL
    )
    ok <- substantive_ok_from_display_claims(claims)
    if (is.na(ok)) {
      next
    }
    jobs$substantive_ok[[i]] <- isTRUE(ok)
    if (!nzchar(as.character(jobs$folder[[i]] %|na|% "")) && nzchar(folder)) {
      jobs$folder[[i]] <- folder
    }
    changed <- TRUE
    n_filled <- n_filled + 1L
  }
  if (isTRUE(changed)) {
    write_registry_audit_jobs(jobs, registry_root)
    if (isTRUE(verbose)) {
      message("Filled empty substantive_ok on ", n_filled, " job row(s) from baked HTML vs truth")
    }
  }
  invisible(jobs)
}

#' Write missing coefficient audits from baked HTML vs truth
#'
#' Live audit reports stay in place when the CSV already exists. Studies
#' whose jobs never wrote a coefficient report get the same printed-digit
#' and tolerance flags from the baked display tables.
#' @keywords internal
write_bake_coef_audits_from_artifacts <- function(
  registry_root = NULL,
  verbose = FALSE
) {
  jobs <- read_registry_audit_jobs(registry_root)
  if (is.null(jobs) || !nrow(jobs)) {
    return(invisible(character(0)))
  }
  dois <- unique(as.character(jobs$doi %|na|% ""))
  dois <- dois[nzchar(dois)]
  written <- character(0)
  for (doi in dois) {
    sub <- jobs[as.character(jobs$doi) == doi, , drop = FALSE]
    folder <- audit_job_registry_folder(sub$folder[[1]], doi)
    if (!nzchar(folder)) {
      next
    }
    existing <- registry_audit_coef_paths(folder, registry_root)
    if (nzchar(existing$csv) && file.exists(existing$csv)) {
      next
    }
    study_root <- tryCatch(
      resolve_local_study_folder(doi),
      error = function(e) NULL
    )
    if (is.null(study_root)) {
      folders_root <- getOption("replicateEverything.study_folders_root", NULL)
      if (!is.null(folders_root)) {
        cands <- c(
          if (nzchar(folder)) file.path(folders_root, folder) else character(0),
          if (nzchar(doi)) file.path(folders_root, study_folder_from_doi(doi)) else character(0)
        )
        hit <- cands[dir.exists(cands)]
        if (length(hit)) {
          study_root <- hit[[1]]
        }
      }
    }
    if (is.null(study_root) || !dir.exists(study_root)) {
      next
    }
    objects <- unique(as.character(sub$object %|na|% ""))
    objects <- objects[nzchar(objects)]
    parts <- lapply(objects, function(what) {
      truth <- tryCatch(load_step_truth(study_root, what), error = function(e) NULL)
      html <- study_baked_display_html(study_root, what)
      if (is.null(truth) || !nrow(truth) || is.null(html) || !nzchar(html)) {
        return(NULL)
      }
      claims <- tryCatch(
        display_coef_claims(
          html,
          doi,
          what,
          folder = folder,
          study_root = study_root,
          prefer_report = FALSE
        ),
        error = function(e) NULL
      )
      coef_audit_from_display_claims(claims, doi = doi, folder = folder)
    })
    parts <- Filter(function(x) is.data.frame(x) && nrow(x) > 0L, parts)
    if (!length(parts)) {
      next
    }
    df <- do.call(rbind, parts)
    wrote <- write_study_coef_audit(df, folder = folder, doi = doi, registry_root = registry_root)
    if (!is.null(wrote$paths$csv) && nzchar(wrote$paths$csv)) {
      written <- c(written, wrote$paths$csv)
      if (isTRUE(verbose)) {
        message("Wrote bake coefficient audit: ", wrote$paths$csv)
      }
    }
  }
  invisible(written)
}

#' Read-only portfolio view of registry audit health
#'
#' Loads derived `audit_summary.json` (and optionally `audit_jobs.csv`) and
#' returns health-bar bucket counts plus an optional per-study table. Does
#' **not** write files or run live replications. For live audits use
#' [audit_everything()] or [refresh_registry()] with `audit = TRUE`.
#'
#' @param registry_root Optional registry repository root.
#' @param by_study If `TRUE` (default), include a per-study summary table when
#'   job rows are available.
#' @return An object of class `audit_report` (a list) with components
#'   `summary`, `progress`, and optional `by_study`.
#' @export
#'
#' @examples
#' \dontrun{
#' audit_report("../registry")
#' audit_report(by_study = FALSE)
#' }
audit_report <- function(registry_root = NULL, by_study = TRUE) {
  if (!is.null(registry_root) && nzchar(registry_root) && dir.exists(registry_root)) {
    options(
      replicateEverything.registry_root = normalizePath(
        registry_root,
        winslash = "/",
        mustWork = FALSE
      )
    )
  }

  summary <- load_registry_audit_summary(registry_root)
  jobs <- tryCatch(
    read_registry_audit_jobs(registry_root),
    error = function(e) empty_audit_jobs_df()
  )
  if (is.null(jobs) || !is.data.frame(jobs)) {
    jobs <- empty_audit_jobs_df()
  }

  progress <- audit_progress_counts(summary = summary, results = NULL)
  if (
    identical(as.integer(progress[["total"]] %|na|% 0L), 0L) &&
      nrow(jobs) > 0L
  ) {
    # Prefer classifying from CSV when summary progress is empty.
    results_like <- jobs
    if (!"substantive_ok" %in% names(results_like)) {
      results_like$substantive_ok <- NA
    }
    progress <- audit_progress_counts(summary = summary, results = results_like)
  }

  by_study_df <- NULL
  if (isTRUE(by_study) && nrow(jobs) > 0L) {
    title <- as.character(jobs$title %|na|% jobs$doi %|na|% "")
    doi <- as.character(jobs$doi %|na|% "")
    success <- jobs$success %|na|% NA
    timed_out <- isTRUE_vec(jobs$timed_out %|na|% FALSE)
    skipped <- isTRUE_vec(jobs$skipped %|na|% FALSE)
    status <- audit_result_status(success, timed_out, skipped)
    key <- ifelse(nzchar(trimws(title)), title, doi)
    split_idx <- split(seq_along(key), key)
    rows <- lapply(names(split_idx), function(nm) {
      ix <- split_idx[[nm]]
      st <- status[ix]
      data.frame(
        study = nm,
        doi = doi[[ix[[1]]]] %|na|% "",
        jobs = length(ix),
        ok = sum(st == "OK", na.rm = TRUE),
        failed = sum(st == "Failed", na.rm = TRUE),
        timed_out = sum(st == "Timed out", na.rm = TRUE),
        skipped = sum(st == "Skipped", na.rm = TRUE),
        stringsAsFactors = FALSE
      )
    })
    by_study_df <- do.call(rbind, rows)
    rownames(by_study_df) <- NULL
    if (!is.null(by_study_df) && nrow(by_study_df) > 0L) {
      by_study_df <- by_study_df[order(by_study_df$study), , drop = FALSE]
    }
  }

  structure(
    list(
      summary = summary,
      progress = progress,
      by_study = by_study_df,
      registry_root = registry_root %|na|%
        getOption("replicateEverything.registry_root", NULL),
      n_jobs = nrow(jobs)
    ),
    class = "audit_report"
  )
}

#' @keywords internal
isTRUE_vec <- function(x) {
  x <- as.logical(x)
  !is.na(x) & x
}

#' @export
#' @exportS3Method print audit_report
print.audit_report <- function(x, ...) {
  prog <- x$progress %|na|% integer(0)
  sm <- x$summary %|na|% list()
  cat("Registry audit report (read-only)\n")
  if (!is.null(x$registry_root) && nzchar(as.character(x$registry_root %|na|% ""))) {
    cat("  registry: ", as.character(x$registry_root), "\n", sep = "")
  }
  if (length(sm)) {
    cat(
      "  studies: ", as.integer(sm$studies %|na|% NA_integer_),
      "  runs: ", as.integer(sm$runs %|na|% x$n_jobs %|na|% NA_integer_),
      "  success: ", as.integer(sm$success %|na|% NA_integer_),
      "  failed: ", as.integer(sm$failed %|na|% NA_integer_),
      "\n",
      sep = ""
    )
  }
  if (length(prog)) {
    cat("  health buckets:\n")
    for (nm in c(
      "replicating", "timed_out", "substantive_fail", "missing_engine", "other", "total"
    )) {
      if (nm %in% names(prog)) {
        cat(sprintf("    %-18s %s\n", nm, as.integer(prog[[nm]])))
      }
    }
  }
  if (!is.null(x$by_study) && is.data.frame(x$by_study) && nrow(x$by_study) > 0L) {
    cat("\nPer-study job counts:\n")
    print(x$by_study, row.names = FALSE)
  }
  invisible(x)
}
