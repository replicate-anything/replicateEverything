#' Basename for the Shiny Studies precomputed cache
#' @noRd
SHINY_STUDIES_CACHE_BASENAME <- "shiny_studies.json"

#' Session memo for [load_shiny_studies_cache()]
#' @noRd
.shiny_studies_cache_memo <- new.env(parent = emptyenv())

#' Path to `shiny_studies.json` under a registry root
#'
#' @param registry_root Path to the registry repository.
#' @return Character path.
#' @noRd
shiny_studies_cache_path <- function(registry_root) {
  file.path(registry_root, SHINY_STUDIES_CACHE_BASENAME)
}

#' Remote URL for the Shiny Studies cache on GitHub
#' @noRd
shiny_studies_cache_url <- function() {
  paste0(
    "https://raw.githubusercontent.com/",
    DEFAULT_REGISTRY_REPO,
    "/main/",
    SHINY_STUDIES_CACHE_BASENAME
  )
}

#' Parse languages cell / list into engine flags for the Studies table
#' @noRd
shiny_studies_engine_flags <- function(languages) {
  parts <- shiny_studies_languages_vec(languages)
  list(
    r = "r" %in% parts,
    stata = "stata" %in% parts,
    python = "python" %in% parts || "py" %in% parts,
    mathematica = any(parts %in% c("mathematica", "wolfram", "wolframscript"))
  )
}

#' Normalize languages to a character vector for the cache
#' @noRd
shiny_studies_languages_vec <- function(languages) {
  if (is.null(languages) || length(languages) == 0L) {
    return(character(0))
  }
  if (is.list(languages) || (is.character(languages) && length(languages) > 1L)) {
    parts <- trimws(as.character(unlist(languages, use.names = FALSE)))
  } else {
    raw <- as.character(languages[[1]] %|na|% languages %|na|% "")
    if (!length(raw) || is.na(raw[[1]]) || !nzchar(raw[[1]])) {
      return(character(0))
    }
    parts <- trimws(strsplit(raw[[1]], "[|;]", perl = TRUE)[[1]])
  }
  unique(parts[nzchar(parts) & !is.na(parts)])
}

#' Normalize collections to a character vector for the cache
#' @noRd
shiny_studies_collections_vec <- function(collections) {
  if (is.null(collections) || length(collections) == 0L) {
    return(character(0))
  }
  if (is.list(collections) || (is.character(collections) && length(collections) > 1L)) {
    parts <- trimws(as.character(unlist(collections, use.names = FALSE)))
  } else {
    raw <- as.character(collections[[1]] %|na|% collections %|na|% "")
    if (!length(raw) || is.na(raw[[1]]) || !nzchar(raw[[1]])) {
      return(character(0))
    }
    parts <- trimws(strsplit(raw[[1]], "[|;]", perl = TRUE)[[1]])
  }
  unique(parts[nzchar(parts) & !is.na(parts)])
}

#' Citation label used in the Studies table Study column (line 1)
#' @noRd
shiny_studies_citation_label <- function(authors, year, title) {
  author <- format_author_label(authors)
  year_chr <- trimws(as.character(year %|na|% ""))
  if (!nzchar(year_chr) || identical(year_chr, "NA")) {
    year_chr <- ""
  }
  title_chr <- trimws(as.character(title %|na|% ""))
  if (nzchar(year_chr)) {
    sprintf('%s (%s) "%s"', author, year_chr, title_chr)
  } else {
    sprintf('%s "%s"', author, title_chr)
  }
}

#' Short title clip for Replicate dropdown labels (matches Shiny truncate_label)
#' @noRd
shiny_studies_truncate_label <- function(text, max_chars = 16L) {
  text <- trimws(as.character(text %|na|% ""))
  max_chars <- as.integer(max_chars[[1]] %|na|% 16L)
  if (!nzchar(text) || !is.finite(max_chars) || max_chars < 1L) {
    return(text)
  }
  if (nchar(text) <= max_chars) {
    return(text)
  }
  cut <- substr(text, 1L, max_chars)
  if (grepl(" ", cut, fixed = TRUE)) {
    cut2 <- sub(" +[^ ]*$", "", cut)
    if (nzchar(cut2)) {
      cut <- cut2
    }
  }
  paste0(cut, "...")
}

#' Replicate-tab dropdown label (author / year / short title)
#' @noRd
shiny_studies_select_label <- function(authors, year, title) {
  author <- format_author_label(authors)
  year_chr <- trimws(as.character(year %|na|% ""))
  if (!nzchar(year_chr) || identical(year_chr, "NA")) {
    year_chr <- ""
  }
  title_snip <- shiny_studies_truncate_label(title, 16L)
  paste0(
    author,
    if (nzchar(year_chr)) paste0(" (", year_chr, ")") else "",
    if (nzchar(title_snip)) paste0(" ", title_snip) else ""
  )
}

#' Sentinel value for the Shiny "All studies" collection filter
#' @noRd
SHINY_STUDIES_ALL_COLLECTION <- "__all_studies__"

#' Sentinel value for the Shiny "Local" collection filter
#' @noRd
SHINY_STUDIES_LOCAL_COLLECTION <- "__local__"

#' Empty / never-audited Studies audit status payload
#' @noRd
shiny_study_audit_status_empty <- function() {
  list(
    audited = FALSE,
    passed = NA,
    ground_truth = NA,
    seconds = NA_real_,
    timed_out = FALSE,
    runtime_label = ""
  )
}

#' Format elapsed audit seconds for the Studies table
#'
#' @param seconds Numeric elapsed seconds (possibly NA).
#' @param timed_out Logical; when TRUE, prefer a timeout / max-out label.
#' @param timeout_seconds Optional audit cap used when timed out.
#' @return Character label (`""`, `"12s"`, `"timeout"`, `"timeout (60s)"`).
#' @keywords internal
shiny_study_audit_runtime_label <- function(
  seconds = NA_real_,
  timed_out = FALSE,
  timeout_seconds = NA_real_
) {
  if (isTRUE(timed_out)) {
    cap <- suppressWarnings(as.numeric(timeout_seconds[[1]] %|na|% NA_real_))
    if (is.finite(cap) && cap > 0) {
      return(sprintf("timeout (%ss)", format(round(cap), scientific = FALSE)))
    }
    return("timeout")
  }
  secs <- suppressWarnings(as.numeric(seconds[[1]] %|na|% NA_real_))
  if (!is.finite(secs) || secs < 0) {
    return("")
  }
  if (secs < 10) {
    sprintf("%.1fs", secs)
  } else {
    sprintf("%ss", format(round(secs), scientific = FALSE))
  }
}

#' Summarize one study's audit job rows for the Studies panel
#'
#' Pure helper: no disk I/O. Intended for baking into `shiny_studies.json` and
#' for unit tests. Missing / empty jobs yield a muted never-audited payload.
#'
#' @param jobs_subset Data frame of `audit_jobs.csv` rows for one study.
#' @return List with \code{audited}, \code{passed}, \code{ground_truth},
#'   \code{seconds}, \code{timed_out}, \code{runtime_label}.
#' @keywords internal
shiny_study_audit_status <- function(jobs_subset) {
  empty <- shiny_study_audit_status_empty()
  if (is.null(jobs_subset) || !is.data.frame(jobs_subset) || nrow(jobs_subset) < 1L) {
    return(empty)
  }

  skipped <- if ("skipped" %in% names(jobs_subset)) {
    isTRUE_vec(jobs_subset$skipped %|na|% FALSE)
  } else {
    rep(FALSE, nrow(jobs_subset))
  }
  timed_out <- if ("timed_out" %in% names(jobs_subset)) {
    isTRUE_vec(jobs_subset$timed_out %|na|% FALSE)
  } else {
    rep(FALSE, nrow(jobs_subset))
  }
  success <- if ("success" %in% names(jobs_subset)) {
    as.logical(jobs_subset$success)
  } else {
    rep(NA, nrow(jobs_subset))
  }
  active <- !skipped
  if (!any(active)) {
    # Only skipped rows: treated as audited-but-neutral for pass/fail.
    return(list(
      audited = TRUE,
      passed = NA,
      ground_truth = NA,
      seconds = NA_real_,
      timed_out = FALSE,
      runtime_label = ""
    ))
  }

  active_ok <- success[active]
  active_to <- timed_out[active]
  passed <- all(!is.na(active_ok) & active_ok & !active_to)

  ground_truth <- NA
  if ("substantive_ok" %in% names(jobs_subset)) {
    so <- as.logical(jobs_subset$substantive_ok)
    tested <- !is.na(so)
    if (any(tested)) {
      ground_truth <- all(so[tested])
    }
  }

  seconds_vec <- if ("seconds" %in% names(jobs_subset)) {
    as.numeric(jobs_subset$seconds)
  } else {
    rep(NA_real_, nrow(jobs_subset))
  }
  seconds_vec <- seconds_vec[is.finite(seconds_vec)]
  seconds <- if (length(seconds_vec)) max(seconds_vec) else NA_real_

  any_timeout <- any(timed_out)
  timeout_cap <- NA_real_
  if (any_timeout && "timeout_seconds" %in% names(jobs_subset)) {
    caps <- as.numeric(jobs_subset$timeout_seconds[timed_out])
    caps <- caps[is.finite(caps) & caps > 0]
    if (length(caps)) {
      timeout_cap <- max(caps)
    }
  }

  list(
    audited = TRUE,
    passed = passed,
    ground_truth = ground_truth,
    seconds = seconds,
    timed_out = any_timeout,
    runtime_label = shiny_study_audit_runtime_label(
      seconds = seconds,
      timed_out = any_timeout,
      timeout_seconds = timeout_cap
    )
  )
}

#' Build a DOI/handle-keyed audit status map from registry audit jobs
#'
#' @param jobs Data frame from [read_registry_audit_jobs()] (or equivalent).
#' @return Named list of [shiny_study_audit_status()] payloads.
#' @keywords internal
shiny_studies_audit_status_map <- function(jobs) {
  out <- list()
  if (is.null(jobs) || !is.data.frame(jobs) || nrow(jobs) < 1L) {
    return(out)
  }
  doi <- as.character(jobs$doi %|na|% "")
  folder <- if ("folder" %in% names(jobs)) {
    as.character(jobs$folder %|na|% "")
  } else {
    rep("", nrow(jobs))
  }
  keys <- ifelse(nzchar(trimws(doi)), trimws(doi), trimws(folder))
  doi_like <- grepl("/", keys, fixed = TRUE) | grepl("^10\\.", keys)
  if (any(doi_like)) {
    keys[doi_like] <- vapply(
      keys[doi_like],
      function(k) tryCatch(normalize_doi(k), error = function(e) k),
      character(1)
    )
  }
  keep <- nzchar(keys)
  if (!any(keep)) {
    return(out)
  }
  split_idx <- split(seq_len(nrow(jobs))[keep], keys[keep])
  for (nm in names(split_idx)) {
    status <- shiny_study_audit_status(jobs[split_idx[[nm]], , drop = FALSE])
    out[[nm]] <- status
    # Alias bare DOI folder forms when present.
    folders <- unique(trimws(folder[split_idx[[nm]]]))
    folders <- folders[nzchar(folders) & !identical(folders, nm)]
    for (f in folders) {
      if (is.null(out[[f]])) {
        out[[f]] <- status
      }
    }
  }
  out
}

#' Load a per-study audit status map from registry artifacts (read-only)
#'
#' Prefer `audit_jobs.csv`; falls back to `audit_latest.rds`$results. Never
#' re-runs audits.
#'
#' @param registry_root Optional registry checkout.
#' @return Named list from [shiny_studies_audit_status_map()].
#' @keywords internal
shiny_studies_audit_status_map_from_registry <- function(registry_root = NULL) {
  jobs <- tryCatch(
    read_registry_audit_jobs(registry_root),
    error = function(e) NULL
  )
  if (!is.null(jobs) && is.data.frame(jobs) && nrow(jobs) > 0L) {
    return(shiny_studies_audit_status_map(jobs))
  }
  snap <- tryCatch(
    load_registry_audit_snapshot(registry_root),
    error = function(e) NULL
  )
  if (!is.null(snap) && is.data.frame(snap$results) && nrow(snap$results) > 0L) {
    return(shiny_studies_audit_status_map(snap$results))
  }
  list()
}

#' Look up a baked / mapped audit status for one Studies cache record
#' @noRd
shiny_studies_lookup_audit_status <- function(rec, audit_map = NULL) {
  baked <- rec$audit %|na|% NULL
  if (is.list(baked) && isTRUE(baked$audited)) {
    return(baked)
  }
  if (!is.list(audit_map) || !length(audit_map)) {
    return(if (is.list(baked)) baked else shiny_study_audit_status_empty())
  }
  candidates <- unique(c(
    as.character(rec$key %|na|% ""),
    as.character(rec$doi %|na|% ""),
    as.character(rec$handle %|na|% ""),
    as.character(rec$folder %|na|% "")
  ))
  candidates <- candidates[nzchar(candidates)]
  for (k in candidates) {
    hit <- audit_map[[k]]
    if (is.list(hit)) {
      return(hit)
    }
    if (grepl("/", k, fixed = TRUE) || grepl("^10\\.", k)) {
      kn <- tryCatch(normalize_doi(k), error = function(e) k)
      hit <- audit_map[[kn]]
      if (is.list(hit)) {
        return(hit)
      }
    }
  }
  if (is.list(baked)) baked else shiny_study_audit_status_empty()
}

#' Registry keys that identify the local study folder (for Local collection)
#'
#' @param local_root Optional study root. Defaults to [find_local_study_root()].
#' @return Character vector of DOI / handle / folder keys (possibly empty).
#' @keywords internal
shiny_studies_local_filter_keys <- function(local_root = NULL) {
  root <- local_root
  if (is.null(root) || !nzchar(as.character(root %|na|% ""))) {
    root <- tryCatch(find_local_study_root(), error = function(e) NULL)
  }
  if (is.null(root) || !dir.exists(root)) {
    return(character(0))
  }
  meta <- tryCatch(
    read_study_replication_yaml(root),
    error = function(e) NULL
  )
  keys <- character(0)
  if (is.list(meta) && is.list(meta$paper)) {
    paper <- meta$paper
    doi <- trimws(as.character(paper$doi %|na|% ""))
    if (nzchar(doi)) {
      keys <- c(keys, tryCatch(normalize_doi(doi), error = function(e) doi))
    }
    handle <- trimws(as.character(
      paper$study_handle %|na|% paper$handle %|na|% paper$study_folder %|na|% ""
    ))
    if (nzchar(handle)) {
      keys <- c(keys, handle)
    }
    folder <- tryCatch(
      registry_folder_from_paper(paper),
      error = function(e) ""
    )
    if (nzchar(as.character(folder %|na|% ""))) {
      keys <- c(keys, as.character(folder))
    }
  }
  keys <- c(keys, basename(normalizePath(root, winslash = "/", mustWork = FALSE)))
  unique(keys[nzchar(trimws(keys))])
}

#' Whether a Local collection option should appear in the Studies filter
#'
#' True when a local study folder with `replication.yml` is discoverable.
#'
#' @param local_root Optional study root override.
#' @return Logical scalar.
#' @keywords internal
shiny_studies_local_collection_available <- function(local_root = NULL) {
  length(shiny_studies_local_filter_keys(local_root)) > 0L
}

#' Prepend a Local choice onto baked / named collection choices
#'
#' @param choices Named character vector (`names` = labels) or list of
#'   \code{value}/\code{label} pairs.
#' @param available Logical; when FALSE, choices are returned unchanged.
#' @return Same shape as \code{choices}, with Local inserted after All studies
#'   when available.
#' @keywords internal
shiny_studies_add_local_collection_choice <- function(choices, available = FALSE) {
  if (!isTRUE(available)) {
    return(choices)
  }
  if (is.character(choices)) {
    if (SHINY_STUDIES_LOCAL_COLLECTION %in% unname(choices)) {
      return(choices)
    }
    local_named <- c("Local" = SHINY_STUDIES_LOCAL_COLLECTION)
    all_idx <- which(unname(choices) == SHINY_STUDIES_ALL_COLLECTION)
    if (length(all_idx)) {
      i <- all_idx[[1]]
      return(c(choices[seq_len(i)], local_named, choices[-seq_len(i)]))
    }
    return(c(local_named, choices))
  }
  if (is.list(choices)) {
    vals <- vapply(choices, function(x) {
      as.character(x$value[[1]] %|na|% x$value %|na|% "")
    }, character(1))
    if (SHINY_STUDIES_LOCAL_COLLECTION %in% vals) {
      return(choices)
    }
    local_pair <- list(list(value = SHINY_STUDIES_LOCAL_COLLECTION, label = "Local"))
    all_idx <- which(vals == SHINY_STUDIES_ALL_COLLECTION)
    if (length(all_idx)) {
      i <- all_idx[[1]]
      return(c(choices[seq_len(i)], local_pair, choices[-seq_len(i)]))
    }
    return(c(local_pair, choices))
  }
  choices
}

#' Bake selectInput / collection filter payloads for Shiny startup
#'
#' Studies must already be sorted in display order. Returns list columns of
#' \code{value}/\code{label} pairs so Shiny can call \code{updateSelectInput}
#' without re-sorting or rebuilding labels at session start.
#'
#' @param studies List of study records from [build_shiny_studies_cache()].
#' @return List with \code{select_choices} and \code{collection_choices}.
#' @keywords internal
shiny_studies_bake_ui <- function(studies) {
  if (!length(studies)) {
    return(list(
      select_choices = list(),
      collection_choices = list(
        list(value = SHINY_STUDIES_ALL_COLLECTION, label = "All studies")
      )
    ))
  }

  select_choices <- lapply(studies, function(s) {
    value <- as.character(s$key %|na|% s$doi %|na|% s$handle %|na|% s$folder %|na|% "")
    if (!nzchar(value)) {
      return(NULL)
    }
    list(
      value = value,
      label = shiny_studies_select_label(
        s$authors %|na|% "",
        s$year %|na|% "",
        s$title %|na|% ""
      )
    )
  })
  select_choices <- Filter(Negate(is.null), select_choices)

  cols <- unique(unlist(lapply(studies, function(s) {
    shiny_studies_collections_vec(s$collections %|na|% character(0))
  })))
  cols <- sort(cols[nzchar(cols) & !is.na(cols)])
  collection_choices <- c(
    list(list(value = SHINY_STUDIES_ALL_COLLECTION, label = "All studies")),
    lapply(cols, function(c) list(value = c, label = shiny_studies_collection_label(c)))
  )

  list(
    select_choices = select_choices,
    collection_choices = collection_choices
  )
}

#' Display label for a Studies collection filter value
#' @param collection Collection tag stored on the study.
#' @return Character label for the dropdown.
#' @keywords internal
shiny_studies_collection_label <- function(collection) {
  collection <- trimws(as.character(collection[[1]] %|na|% collection %|na|% ""))
  switch(
    collection,
    "M" = "Macartan Humphreys papers",
    "Macartan Humphreys" = "Macartan Humphreys papers",
    collection
  )
}

#' Named character vector for \code{selectInput(choices=)} from baked UI pairs
#' @param pairs List of lists with \code{value} and \code{label}.
#' @return Named character vector (\code{names} = labels, values = values).
#' @keywords internal
shiny_studies_named_choices <- function(pairs) {
  if (!length(pairs)) {
    return(character(0))
  }
  vals <- vapply(pairs, function(x) {
    as.character(x$value[[1]] %|na|% x$value %|na|% "")
  }, character(1))
  labs <- vapply(pairs, function(x) {
    lab <- as.character(x$label[[1]] %|na|% x$label %|na|% "")
    if (!nzchar(lab)) {
      lab <- as.character(x$value[[1]] %|na|% x$value %|na|% "")
    }
    lab
  }, character(1))
  keep <- nzchar(vals)
  stats::setNames(vals[keep], labs[keep])
}

#' SelectInput choices from a Shiny Studies cache (baked UI, with fallback)
#' @param cache Result of [load_shiny_studies_cache()].
#' @return Named character vector.
#' @keywords internal
shiny_studies_select_choices <- function(cache) {
  ui <- cache$ui %|na|% NULL
  baked <- shiny_studies_named_choices(ui$select_choices %|na|% list())
  if (length(baked)) {
    return(baked)
  }
  studies <- studies_table_data(cache)
  shiny_studies_named_choices(shiny_studies_bake_ui(studies)$select_choices)
}

#' Collection filter choices from a Shiny Studies cache (baked UI, with fallback)
#' @param cache Result of [load_shiny_studies_cache()].
#' @return Named character vector.
#' @keywords internal
shiny_studies_collection_choices <- function(cache) {
  ui <- cache$ui %|na|% NULL
  baked <- shiny_studies_named_choices(ui$collection_choices %|na|% list())
  if (!length(baked)) {
    studies <- studies_table_data(cache)
    baked <- shiny_studies_named_choices(shiny_studies_bake_ui(studies)$collection_choices)
  }
  if (!length(baked)) {
    return(baked)
  }
  vals <- unname(baked)
  labs <- vapply(vals, shiny_studies_collection_label, character(1))
  keep_original <- vals %in% c(SHINY_STUDIES_ALL_COLLECTION, "__local__")
  labs[keep_original] <- names(baked)[keep_original]
  stats::setNames(vals, labs)
}

#' Gap notes from stub summary fields (if present)
#' @noRd
shiny_studies_notes_from_meta <- function(meta) {
  notes <- list(data_unavailable = FALSE, missing_engine = FALSE)
  if (is.null(meta) || !is.list(meta)) {
    return(notes)
  }
  stub_notes <- meta$notes %|na|% NULL
  if (is.list(stub_notes)) {
    notes$data_unavailable <- isTRUE(stub_notes$data_unavailable)
    notes$missing_engine <- isTRUE(stub_notes$missing_engine)
  }
  # Full study yaml (or stub that still carries steps) -- derive from entries
  if (is.list(meta$steps) && length(meta$steps) > 0L) {
    from_steps <- study_gap_flags_from_entries(meta)
    notes$data_unavailable <- isTRUE(notes$data_unavailable) ||
      isTRUE(from_steps$data_unavailable)
    notes$missing_engine <- isTRUE(notes$missing_engine) ||
      isTRUE(from_steps$missing_engine)
  }
  notes
}

#' Whether an audit skip / error snippet is a data-unavailable reason
#' @noRd
audit_reason_is_data_unavailable <- function(reason) {
  txt <- as.character(reason[[1]] %|na|% reason %|na|% "")
  if (!nzchar(txt)) {
    return(FALSE)
  }
  grepl(
    "because of .+ data|proprietary|unavailable data|data_unavailable|data unavailable",
    txt,
    ignore.case = TRUE,
    perl = TRUE
  )
}

#' Per-study gap flags from the latest registry audit snapshot
#'
#' @param registry_root Optional registry checkout with \code{audit_latest.rds}.
#' @return Named list keyed by normalized DOI / handle; each value is
#'   \code{list(data_unavailable, missing_engine)}.
#' @noRd
shiny_studies_gap_map_from_audit <- function(registry_root = NULL) {
  snap <- tryCatch(
    load_registry_audit_snapshot(registry_root),
    error = function(e) NULL
  )
  out <- list()
  if (is.null(snap) || is.null(snap$results) || !nrow(snap$results)) {
    return(out)
  }
  results <- snap$results
  if (!("skipped" %in% names(results))) {
    return(out)
  }
  skipped <- results[as.logical(results$skipped) %in% TRUE, , drop = FALSE]
  if (!nrow(skipped)) {
    return(out)
  }
  for (i in seq_len(nrow(skipped))) {
    row <- skipped[i, , drop = FALSE]
    key <- trimws(as.character(row$doi[[1]] %|na|% ""))
    if (!nzchar(key)) {
      key <- trimws(as.character(row$folder[[1]] %|na|% row$handle[[1]] %|na|% ""))
    }
    if (!nzchar(key)) {
      next
    }
    if (grepl("/", key, fixed = TRUE) || grepl("^10\\.", key)) {
      key <- normalize_doi(key)
    }
    reason <- ""
    if ("error_snippet" %in% names(row)) {
      reason <- as.character(row$error_snippet[[1]] %|na|% "")
    }
    if (!nzchar(reason) && "skip_reason" %in% names(row)) {
      reason <- as.character(row$skip_reason[[1]] %|na|% "")
    }
    cur <- out[[key]] %|na|% list(data_unavailable = FALSE, missing_engine = FALSE)
    if (audit_reason_is_data_unavailable(reason)) {
      cur$data_unavailable <- TRUE
    }
    if (
      audit_reason_is_missing_engine(reason) ||
        grepl("mathematica|wolfram|matlab|julia", reason, ignore.case = TRUE)
    ) {
      cur$missing_engine <- TRUE
    }
    out[[key]] <- cur
  }
  out
}

#' Merge stub / language / audit signals into final notes flags
#' @noRd
shiny_studies_merge_notes <- function(from_meta, engines, audit_notes = NULL) {
  notes <- list(
    data_unavailable = isTRUE(from_meta$data_unavailable),
    missing_engine = isTRUE(from_meta$missing_engine) || isTRUE(engines$mathematica)
  )
  if (!is.null(audit_notes)) {
    notes$data_unavailable <- isTRUE(notes$data_unavailable) ||
      isTRUE(audit_notes$data_unavailable)
    notes$missing_engine <- isTRUE(notes$missing_engine) ||
      isTRUE(audit_notes$missing_engine)
  }
  notes
}

#' Compact related-study records for the cache (title / url / key)
#' @noRd
shiny_studies_related_records <- function(keys, direction, index) {
  items <- resolve_related_studies(keys, direction = direction, index = index)
  lapply(items, function(item) {
    list(
      key = as.character(item$key %|na|% ""),
      title = as.character(item$title %|na|% item$label %|na|% ""),
      doi = as.character(item$doi %|na|% ""),
      repo = as.character(item$repo %|na|% ""),
      href = {
        h <- item$href %|na|% NA_character_
        if (length(h) != 1L || is.na(h)) "" else as.character(h)
      },
      in_registry = isTRUE(item$in_registry),
      label = as.character(item$label %|na|% item$title %|na|% item$key %|na|% "")
    )
  })
}

#' Build one Shiny Studies cache record from an index row + stub meta
#' @noRd
shiny_studies_record_from_row <- function(
  row,
  meta = NULL,
  index = NULL,
  audit_gap_map = NULL,
  audit_status_map = NULL
) {
  folder <- index_row_field(row, "folder", "")
  handle <- index_row_field(row, "handle", folder)
  doi <- index_row_field(row, "doi", "")
  if (nzchar(doi)) {
    doi <- normalize_doi(doi)
  }
  key <- if (nzchar(doi)) doi else handle
  if (!nzchar(key)) {
    key <- folder
  }
  title <- index_row_field(row, "title", "")
  authors <- index_row_field(row, "authors", "")
  if (!nzchar(authors) && is.list(meta) && is.list(meta$paper)) {
    authors <- paper_bibtex_author(meta$paper)
  }
  year <- index_row_field(row, "year", "")
  journal <- index_row_field(row, "journal", "")
  repo <- index_row_field(row, "repo", "")
  article_url <- index_row_field(row, "article_url", "")
  if (nzchar(article_url) && grepl("github\\.com", article_url, ignore.case = TRUE)) {
    article_url <- ""
  }

  languages <- shiny_studies_languages_vec(index_row_field(row, "languages", ""))
  if (length(languages) == 0L && is.list(meta)) {
    languages <- shiny_studies_languages_vec(meta$languages %|na|% character(0))
  }
  engines <- shiny_studies_engine_flags(languages)
  if (!any(unlist(engines))) {
    engines <- list(r = TRUE, stata = FALSE, python = FALSE, mathematica = FALSE)
    if (!length(languages)) {
      languages <- "r"
    }
  }

  collections <- shiny_studies_collections_vec(
    index_row_field(row, "collections", "")
  )
  if (length(collections) == 0L && is.list(meta)) {
    collections <- shiny_studies_collections_vec(
      meta$collections %|na|% meta$paper$collections %|na|% character(0)
    )
  }

  from_meta <- shiny_studies_notes_from_meta(meta)
  audit_notes <- NULL
  if (is.list(audit_gap_map) && length(audit_gap_map) > 0L) {
    audit_notes <- audit_gap_map[[key]]
    if (is.null(audit_notes) && nzchar(doi)) {
      audit_notes <- audit_gap_map[[doi]]
    }
    if (is.null(audit_notes) && nzchar(handle)) {
      audit_notes <- audit_gap_map[[handle]]
    }
    if (is.null(audit_notes) && nzchar(folder)) {
      audit_notes <- audit_gap_map[[folder]]
    }
  }
  notes <- shiny_studies_merge_notes(from_meta, engines, audit_notes)

  related_up <- shiny_studies_related_records(
    index_row_field(row, "related_upstream", ""),
    "upstream",
    index
  )
  related_down <- shiny_studies_related_records(
    index_row_field(row, "related_downstream", ""),
    "downstream",
    index
  )

  study_url <- if (nzchar(repo)) {
    paste0("https://github.com/", normalize_repo_slug(repo))
  } else {
    ""
  }
  paper_study_url <- ""
  source_repositories <- character(0)
  if (is.list(meta) && is.list(meta$paper)) {
    paper_study_url <- trimws(as.character(meta$paper$study_url %|na|% ""))
    source_repositories <- paper_source_repositories(paper = meta$paper)
  }
  if (!nzchar(study_url) && nzchar(paper_study_url)) {
    study_url <- paper_study_url
  }
  # Prefer index column when present (future-proof); stubs remain the source of truth.
  if (!length(source_repositories) && "source_repository" %in% names(row)) {
    source_repositories <- normalize_source_repository_values(
      index_row_field(row, "source_repository", "")
    )
  }
  source_repository <- if (length(source_repositories)) {
    source_repositories[[1L]]
  } else {
    ""
  }
  source_kind <- if (nzchar(source_repository)) {
    source_repository_kind(source_repository)
  } else {
    ""
  }
  source_kinds <- if (length(source_repositories)) {
    vapply(source_repositories, source_repository_kind, character(1))
  } else {
    character(0)
  }

  audit_status <- shiny_studies_lookup_audit_status(
    list(key = key, doi = doi, handle = handle, folder = folder),
    audit_map = audit_status_map
  )

  list(
    folder = folder,
    handle = handle,
    doi = doi,
    key = key,
    title = title,
    authors = authors,
    year = year,
    journal = journal,
    citation_label = shiny_studies_citation_label(authors, year, title),
    collections = as.list(collections),
    languages = as.list(languages),
    engines = engines,
    notes = notes,
    audit = audit_status,
    related_upstream = related_up,
    related_downstream = related_down,
    article_url = article_url,
    repo = repo,
    study_url = study_url,
    source_repository = source_repository,
    source_repository_kind = source_kind,
    source_repositories = as.list(source_repositories),
    source_repository_kinds = as.list(source_kinds),
    maintainer_name = index_row_field(row, "maintainer_name", ""),
    maintainer_email = index_row_field(row, "maintainer_email", "")
  )
}

#' Build and write the Shiny Studies cache artifact
#'
#' Writes \code{registry/shiny_studies.json} with one record per study: citation
#' fields, collections, languages/engines, notes flags (data unavailable /
#' missing engine), compact audit status (pass / ground truth / runtime from
#' registry audit artifacts), related upstream/downstream (dois, titles, urls),
#' article and study/repo urls, plus a baked \code{ui} block (select /
#' collection choices) so Shiny startup does not reassemble dropdowns.
#' Intended for the Shiny Studies tab -- no live yaml fetch at list time.
#'
#' Called from [build_registry_index()]. Gap flags come from stub
#' \code{notes:} (written by [sync_study_to_registry()]), declared languages
#' (mathematica -> missing engine), and the latest audit snapshot when present.
#'
#' @param registry_root Path to the registry repository.
#' @param index Optional index data frame (defaults to compiling from stubs).
#' @param metas Optional list of stub metas aligned with \code{index} rows.
#' @return Invisibly, a list with \code{path}, \code{n}, and \code{cache}.
#'
#' @keywords internal
build_shiny_studies_cache <- function(
  registry_root,
  index = NULL,
  metas = NULL
) {
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    stop("registry_root not found for shiny studies cache.", call. = FALSE)
  }
  registry_root <- normalizePath(registry_root, winslash = "/", mustWork = FALSE)

  if (is.null(index)) {
    index <- compile_registry_index_from_stubs(registry_root)
  }
  if (is.null(index) || !is.data.frame(index) || nrow(index) == 0L) {
    stop("No studies available to build shiny_studies.json.", call. = FALSE)
  }
  index <- ensure_index_handles(index)

  if (is.null(metas)) {
    studies_dir <- registry_studies_dir(registry_root)
    yml_files <- file.path(studies_dir, paste0(index$folder, ".yml"))
    metas <- lapply(yml_files, function(path) {
      if (!file.exists(path)) {
        return(NULL)
      }
      tryCatch(yaml::read_yaml(path), error = function(e) NULL)
    })
  }

  audit_gap_map <- shiny_studies_gap_map_from_audit(registry_root)
  audit_status_map <- shiny_studies_audit_status_map_from_registry(registry_root)

  studies <- lapply(seq_len(nrow(index)), function(i) {
    shiny_studies_record_from_row(
      index[i, , drop = FALSE],
      meta = if (length(metas) >= i) metas[[i]] else NULL,
      index = index,
      audit_gap_map = audit_gap_map,
      audit_status_map = audit_status_map
    )
  })

  # Alphabetical by citation surname / year / title (Studies table order)
  ord <- order(
    vapply(studies, function(s) {
      first_author_family(s$authors %|na|% "")
    }, character(1)),
    vapply(studies, function(s) as.character(s$year %|na|% ""), character(1)),
    vapply(studies, function(s) as.character(s$title %|na|% ""), character(1))
  )
  studies <- studies[ord]

  cache <- list(
    generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    schema_version = 3L,
    n = length(studies),
    studies = studies,
    # Pre-assembled Shiny widgets -- session start should not rebuild labels.
    ui = shiny_studies_bake_ui(studies)
  )

  path <- shiny_studies_cache_path(registry_root)
  jsonlite::write_json(
    cache,
    path,
    auto_unbox = TRUE,
    pretty = TRUE,
    null = "null"
  )

  # Invalidate session memo so the next load sees the new file
  rm(list = ls(envir = .shiny_studies_cache_memo), envir = .shiny_studies_cache_memo)

  invisible(list(path = path, n = length(studies), cache = cache))
}

#' File mtime as a character token for memo keys
#' @noRd
shiny_studies_mtime_token <- function(path) {
  if (is.null(path) || !nzchar(path) || !file.exists(path)) {
    return("")
  }
  format(file.info(path)$mtime, "%Y-%m-%d %H:%M:%OS", tz = "UTC")
}

#' Load the Shiny Studies cache (session-memoized by file mtime)
#'
#' Prefers a local registry checkout's \code{shiny_studies.json}, then the
#' GitHub raw URL. Memoized in-process keyed by path + mtime so Shiny tab
#' switches do not rebuild.
#'
#' @param registry_root Optional registry root. Defaults to
#'   \code{getOption("replicateEverything.registry_root")} or
#'   [auto_detect_registry_root()].
#' @param force If \code{TRUE}, bypass the session memo.
#' @return List with \code{studies}, \code{n}, \code{generated_at},
#'   \code{schema_version}, and \code{source} / \code{mtime}.
#'
#' @keywords internal
load_shiny_studies_cache <- function(registry_root = NULL, force = FALSE) {
  if (is.null(registry_root) || !nzchar(as.character(registry_root))) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
  }
  if (is.null(registry_root) || !dir.exists(registry_root)) {
    registry_root <- auto_detect_registry_root()
  }

  local_path <- NULL
  if (!is.null(registry_root) && dir.exists(registry_root)) {
    candidate <- shiny_studies_cache_path(registry_root)
    if (file.exists(candidate)) {
      local_path <- normalizePath(candidate, winslash = "/", mustWork = FALSE)
    }
  }

  memo_key <- if (!is.null(local_path)) {
    paste0("file:", local_path, "@", shiny_studies_mtime_token(local_path))
  } else {
    "remote:github"
  }

  if (!isTRUE(force) && exists(memo_key, envir = .shiny_studies_cache_memo, inherits = FALSE)) {
    return(get(memo_key, envir = .shiny_studies_cache_memo))
  }

  cache <- NULL
  source <- NULL
  mtime <- NULL

  if (!is.null(local_path)) {
    cache <- tryCatch(
      jsonlite::fromJSON(local_path, simplifyVector = FALSE),
      error = function(e) NULL
    )
    if (!is.null(cache)) {
      source <- local_path
      mtime <- shiny_studies_mtime_token(local_path)
    }
  }

  if (is.null(cache)) {
    url <- shiny_studies_cache_url()
    cache <- tryCatch(
      {
        txt <- safe_download_text(url, timeout = 20)
        if (is.null(txt) || !nzchar(txt)) {
          NULL
        } else {
          jsonlite::fromJSON(txt, simplifyVector = FALSE)
        }
      },
      error = function(e) NULL
    )
    if (!is.null(cache)) {
      source <- url
      mtime <- as.character(cache$generated_at %|na|% "")
    }
  }

  if (is.null(cache) || !is.list(cache$studies)) {
    stop(
      "Could not load shiny_studies.json from the registry. ",
      "Run build_registry_index() / build_shiny_studies_cache() first.",
      call. = FALSE
    )
  }

  cache$source <- source
  cache$mtime <- mtime
  cache$n <- length(cache$studies)
  assign(memo_key, cache, envir = .shiny_studies_cache_memo)
  cache
}

#' Filter / sort studies from the precomputed Shiny cache
#'
#' Trivial collection filter only -- no yaml fetch. The Local sentinel
#' (\code{"__local__"} / \code{"Local"}) keeps rows whose DOI / handle /
#' folder matches \code{local_keys}.
#'
#' @param cache Result of [load_shiny_studies_cache()] or
#'   [build_shiny_studies_cache()].
#' @param collection Optional collection tag, or \code{NULL} / empty /
#'   \code{"__all_studies__"} for all.
#' @param local_keys Optional character vector of local-study keys used when
#'   \code{collection} is Local.
#' @return List of study records.
#'
#' @keywords internal
studies_table_data <- function(cache, collection = NULL, local_keys = NULL) {
  studies <- if (is.list(cache) && !is.null(cache$studies)) {
    cache$studies
  } else if (is.list(cache) && !is.null(cache$cache$studies)) {
    cache$cache$studies
  } else if (is.list(cache) && is.null(names(cache))) {
    cache
  } else {
    list()
  }
  if (!length(studies)) {
    return(list())
  }

  want <- trimws(as.character(collection %|na|% ""))
  if (
    !nzchar(want) ||
      identical(want, "__all_studies__") ||
      identical(tolower(want), "all studies")
  ) {
    return(studies)
  }

  if (
    identical(want, SHINY_STUDIES_LOCAL_COLLECTION) ||
      identical(tolower(want), "local")
  ) {
    keys <- unique(trimws(as.character(local_keys %|na|% character(0))))
    keys <- keys[nzchar(keys)]
    if (!length(keys)) {
      return(list())
    }
    keys_norm <- keys
    doi_like <- grepl("/", keys, fixed = TRUE) | grepl("^10\\.", keys)
    if (any(doi_like)) {
      keys_norm[doi_like] <- vapply(
        keys[doi_like],
        function(k) tryCatch(normalize_doi(k), error = function(e) k),
        character(1)
      )
    }
    keys_all <- unique(c(keys, keys_norm))
    return(Filter(function(s) {
      candidates <- unique(c(
        as.character(s$key %|na|% ""),
        as.character(s$doi %|na|% ""),
        as.character(s$handle %|na|% ""),
        as.character(s$folder %|na|% "")
      ))
      candidates <- candidates[nzchar(candidates)]
      any(candidates %in% keys_all)
    }, studies))
  }

  Filter(function(s) {
    cols <- shiny_studies_collections_vec(s$collections %|na|% character(0))
    want %in% cols
  }, studies)
}

#' Convert Shiny Studies cache records to an index-like data frame
#'
#' Used by Shiny helpers that still expect index.csv columns (Replicate
#' dropdown, registry_index_row_for, etc.).
#'
#' @param cache Result of [load_shiny_studies_cache()].
#' @return Data frame.
#' @noRd
shiny_studies_as_index_df <- function(cache) {
  studies <- studies_table_data(cache)
  if (!length(studies)) {
    return(ensure_index_handles(data.frame(
      folder = character(0),
      handle = character(0),
      doi = character(0),
      title = character(0),
      journal = character(0),
      year = character(0),
      authors = character(0),
      repo = character(0),
      collections = character(0),
      maintainer_name = character(0),
      maintainer_email = character(0),
      languages = character(0),
      article_url = character(0),
      related_upstream = character(0),
      related_downstream = character(0),
      stringsAsFactors = FALSE
    )))
  }
  rows <- lapply(studies, function(s) {
    engines <- s$engines %|na|% list()
    langs <- shiny_studies_languages_vec(s$languages %|na|% character(0))
    if (!length(langs)) {
      langs <- c(
        if (isTRUE(engines$r)) "r",
        if (isTRUE(engines$stata)) "stata",
        if (isTRUE(engines$python)) "python",
        if (isTRUE(engines$mathematica)) "mathematica"
      )
      langs <- unlist(langs)
    }
    data.frame(
      folder = as.character(s$folder %|na|% ""),
      handle = as.character(s$handle %|na|% s$folder %|na|% ""),
      doi = as.character(s$doi %|na|% ""),
      title = as.character(s$title %|na|% ""),
      journal = as.character(s$journal %|na|% ""),
      year = as.character(s$year %|na|% ""),
      authors = as.character(s$authors %|na|% ""),
      repo = as.character(s$repo %|na|% ""),
      collections = paste(
        shiny_studies_collections_vec(s$collections %|na|% character(0)),
        collapse = "|"
      ),
      maintainer_name = as.character(s$maintainer_name %|na|% ""),
      maintainer_email = as.character(s$maintainer_email %|na|% ""),
      languages = paste(langs, collapse = ";"),
      article_url = as.character(s$article_url %|na|% ""),
      related_upstream = encode_related_keys(
        vapply(s$related_upstream %|na|% list(), function(x) {
          as.character(x$key %|na|% "")
        }, character(1))
      ),
      related_downstream = encode_related_keys(
        vapply(s$related_downstream %|na|% list(), function(x) {
          as.character(x$key %|na|% "")
        }, character(1))
      ),
      data_unavailable = isTRUE(s$notes$data_unavailable),
      missing_engine = isTRUE(s$notes$missing_engine),
      stringsAsFactors = FALSE
    )
  })
  ensure_index_handles(do.call(rbind, rows))
}

#' Look up one study record in the Shiny Studies cache by DOI / handle / folder
#' @noRd
shiny_studies_find <- function(cache, key) {
  key <- trimws(as.character(key %|na|% ""))
  if (!nzchar(key)) {
    return(NULL)
  }
  key_norm <- if (grepl("/", key, fixed = TRUE) || grepl("^10\\.", key)) {
    normalize_doi(key)
  } else {
    key
  }
  studies <- studies_table_data(cache)
  for (s in studies) {
    candidates <- c(
      as.character(s$key %|na|% ""),
      as.character(s$doi %|na|% ""),
      as.character(s$handle %|na|% ""),
      as.character(s$folder %|na|% "")
    )
    candidates <- unique(candidates[nzchar(candidates)])
    if (key %in% candidates || key_norm %in% candidates) {
      return(s)
    }
    if (any(vapply(candidates, function(c) {
      grepl("/", c, fixed = TRUE) && identical(normalize_doi(c), key_norm)
    }, logical(1)))) {
      return(s)
    }
  }
  NULL
}
