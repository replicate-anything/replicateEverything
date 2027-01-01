#' Prebuilt study exhibit TOC (Shiny list load)
#'
#' Compact table-of-contents artifact for fast Shiny sidebar / list paint.
#' Distinct from [check_and_bake_toc()] (contributor checklist summary) --
#' this file lists display + prep steps the UI needs without parsing the
#' full study \code{replication.yml}.
#'
#' **Registry path:** \code{registry/exhibit_toc/<folder>.json}, where
#' \code{<folder>} matches the registry stub stem
#' (\code{doi_to_registry_folder(doi)}, same as \code{studies/<folder>.yml}).
#' Built from study yaml structure + \code{audit_jobs.csv} status; rewritten
#' by [audit_everything()]. Studies do **not** ship or commit this file under
#' \code{outputs/}. Schema v2 steps may include per-exhibit audit fields:
#' \code{build_ok}, \code{verified}, \code{runtime_seconds}, \code{timed_out},
#' \code{runtime_label}.
#'
#' @name study_exhibit_toc
#' @keywords internal
NULL

STUDY_EXHIBIT_TOC_SCHEMA <- "study_exhibit_toc"
STUDY_EXHIBIT_TOC_VERSION <- 2L
REGISTRY_EXHIBIT_TOC_SUBDIR <- "exhibit_toc"

#' Empty per-exhibit audit status (muted UI placeholders)
#' @keywords internal
exhibit_step_audit_status_empty <- function() {
  list(
    build_ok = NA,
    verified = NA,
    runtime_seconds = NA_real_,
    timed_out = FALSE,
    timeout_seconds = NA_real_,
    runtime_label = ""
  )
}

#' Coerce audit CSV / JSON values to tri-state logical (TRUE / FALSE / NA)
#' @noRd
exhibit_audit_as_tri_logical <- function(x) {
  if (is.null(x) || length(x) < 1L) {
    return(NA)
  }
  val <- x[[1]]
  if (is.logical(val) && length(val) == 1L) {
    return(val)
  }
  if (is.na(val)) {
    return(NA)
  }
  if (is.character(val)) {
    tok <- tolower(trimws(val))
    if (!nzchar(tok) || tok %in% c("na", "null", "none")) {
      return(NA)
    }
    if (tok %in% c("true", "t", "1", "yes", "y", "pass", "passed", "ok")) {
      return(TRUE)
    }
    if (tok %in% c("false", "f", "0", "no", "n", "fail", "failed")) {
      return(FALSE)
    }
    return(NA)
  }
  if (is.numeric(val)) {
    if (!is.finite(val)) {
      return(NA)
    }
    if (identical(as.numeric(val), 1)) {
      return(TRUE)
    }
    if (identical(as.numeric(val), 0)) {
      return(FALSE)
    }
  }
  NA
}

#' Summarize one step's audit_jobs row(s) for exhibit TOC / Shiny
#'
#' Pure helper (no disk I/O). \code{build_ok} is the structural / run audit
#' (green tick); \code{verified} is substantive / ground-truth
#' (\code{substantive_ok}, blue tick).
#'
#' @param jobs_subset Data frame rows for one step id (often a single row).
#' @return List with \code{build_ok}, \code{verified}, \code{runtime_seconds},
#'   \code{timed_out}, \code{timeout_seconds}, \code{runtime_label}.
#' @keywords internal
exhibit_step_audit_status <- function(jobs_subset) {
  empty <- exhibit_step_audit_status_empty()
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
  # build_ok is the run/audit tick. `success` is false when the run
  # succeeded and the ground-truth check failed, so prefer `run_ok`.
  success <- if ("run_ok" %in% names(jobs_subset)) {
    as.logical(jobs_subset$run_ok)
  } else if ("success" %in% names(jobs_subset)) {
    as.logical(jobs_subset$success)
  } else {
    rep(NA, nrow(jobs_subset))
  }

  active <- !skipped
  if (!any(active)) {
    return(empty)
  }

  active_ok <- success[active]
  active_to <- timed_out[active]
  build_ok <- all(!is.na(active_ok) & active_ok & !active_to)

  verified <- NA
  if ("substantive_ok" %in% names(jobs_subset)) {
    so <- as.logical(jobs_subset$substantive_ok)
    tested <- !is.na(so)
    if (any(tested)) {
      verified <- all(so[tested])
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
    build_ok = build_ok,
    verified = verified,
    runtime_seconds = seconds,
    timed_out = any_timeout,
    timeout_seconds = timeout_cap,
    runtime_label = shiny_study_audit_runtime_label(
      seconds = seconds,
      timed_out = any_timeout,
      timeout_seconds = timeout_cap
    )
  )
}

#' Read baked exhibit audit fields from a TOC / yaml step entry
#'
#' @param entry Step list (TOC compact step or replication entry).
#' @return Same shape as \code{exhibit_step_audit_status()}.
#' @keywords internal
exhibit_entry_audit_status <- function(entry) {
  empty <- exhibit_step_audit_status_empty()
  if (is.null(entry) || !is.list(entry)) {
    return(empty)
  }
  fields <- c(
    "build_ok", "verified", "runtime_seconds", "timed_out",
    "timeout_seconds", "runtime_label"
  )
  if (!any(fields %in% names(entry))) {
    return(empty)
  }
  timed_out <- isTRUE(exhibit_audit_as_tri_logical(entry$timed_out %|na|% FALSE))
  seconds <- suppressWarnings(as.numeric(entry$runtime_seconds[[1]] %|na|% entry$runtime_seconds %|na|% NA_real_))
  timeout_cap <- suppressWarnings(
    as.numeric(entry$timeout_seconds[[1]] %|na|% entry$timeout_seconds %|na|% NA_real_)
  )
  label <- trimws(as.character(entry$runtime_label[[1]] %|na|% entry$runtime_label %|na|% ""))
  if (!nzchar(label)) {
    label <- shiny_study_audit_runtime_label(
      seconds = seconds,
      timed_out = timed_out,
      timeout_seconds = timeout_cap
    )
  }
  list(
    build_ok = exhibit_audit_as_tri_logical(entry$build_ok),
    verified = exhibit_audit_as_tri_logical(entry$verified),
    runtime_seconds = if (is.finite(seconds)) seconds else NA_real_,
    timed_out = timed_out,
    timeout_seconds = if (is.finite(timeout_cap)) timeout_cap else NA_real_,
    runtime_label = label
  )
}

#' Attach per-step audit status fields onto exhibit TOC steps
#'
#' Matches \code{audit_jobs$object} (or \code{id}) to each TOC step \code{id}.
#'
#' @param toc A [build_study_exhibit_toc()] result.
#' @param jobs Optional audit jobs data frame for this study.
#' @return TOC with audit fields on each step.
#' @keywords internal
merge_study_exhibit_toc_audit <- function(toc, jobs = NULL) {
  if (!is.list(toc)) {
    return(toc)
  }
  steps <- toc$steps %|na|% list()
  if (!length(steps)) {
    return(toc)
  }
  if (is.null(jobs) || !is.data.frame(jobs) || nrow(jobs) < 1L) {
    toc$steps <- lapply(steps, function(st) {
      if (!is.list(st)) {
        return(st)
      }
      # Leave unknown: omit fields so Shiny shows muted placeholders.
      st
    })
    return(toc)
  }
  obj_col <- if ("object" %in% names(jobs)) {
    as.character(jobs$object)
  } else if ("id" %in% names(jobs)) {
    as.character(jobs$id)
  } else {
    character(nrow(jobs))
  }
  obj_col[is.na(obj_col)] <- ""
  toc$steps <- lapply(steps, function(st) {
    if (!is.list(st)) {
      return(st)
    }
    sid <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
    if (!nzchar(sid)) {
      return(st)
    }
    # Exact step id only: bilingual siblings (tab_1 vs tab_1_stata) keep
    # separate audit rows. Do not OR/AND sibling engines onto one step --
    # Shiny picks status by the selected engine's entry.
    hit <- jobs[nzchar(obj_col) & obj_col == sid, , drop = FALSE]
    if (!nrow(hit)) {
      return(st)
    }
    status <- exhibit_step_audit_status(hit)
    st$build_ok <- status$build_ok
    st$verified <- status$verified
    st$runtime_seconds <- status$runtime_seconds
    st$timed_out <- isTRUE(status$timed_out)
    if (is.finite(status$timeout_seconds %|na|% NA_real_)) {
      st$timeout_seconds <- status$timeout_seconds
    }
    if (nzchar(status$runtime_label %|na|% "")) {
      st$runtime_label <- status$runtime_label
    }
    st
  })
  toc
}

#' Load registry audit jobs for one study DOI / folder (best effort)
#' @noRd
load_study_audit_jobs_for_toc <- function(doi = NULL, folder = NULL, registry_root = NULL) {
  jobs <- tryCatch(
    read_registry_audit_jobs(registry_root),
    error = function(e) NULL
  )
  if (is.null(jobs) || !is.data.frame(jobs) || nrow(jobs) < 1L) {
    return(NULL)
  }
  doi_norm <- tryCatch(
    normalize_doi(doi %|na|% ""),
    error = function(e) trimws(as.character(doi %|na|% ""))
  )
  folder_tok <- trimws(as.character(folder %|na|% ""))
  keep <- rep(FALSE, nrow(jobs))
  if (nzchar(doi_norm) && "doi" %in% names(jobs)) {
    raw_dois <- trimws(as.character(jobs$doi %|na|% ""))
    raw_dois[is.na(raw_dois)] <- ""
    job_dois <- vapply(
      raw_dois,
      function(d) {
        if (!nzchar(d)) {
          return("")
        }
        tryCatch(normalize_doi(d), error = function(e) d)
      },
      character(1)
    )
    keep <- keep | (nzchar(job_dois) & identical_chr_vec(job_dois, doi_norm))
  }
  if (nzchar(folder_tok) && "folder" %in% names(jobs)) {
    folders <- trimws(as.character(jobs$folder %|na|% ""))
    folders[is.na(folders)] <- ""
    keep <- keep | (nzchar(folders) & identical_chr_vec(folders, folder_tok))
  }
  keep[is.na(keep)] <- FALSE
  if (!any(keep)) {
    return(NULL)
  }
  jobs[keep, , drop = FALSE]
}

#' Elementwise character equality without NA contamination
#' @noRd
identical_chr_vec <- function(x, target) {
  x <- as.character(x)
  target <- as.character(target[[1]] %|na|% target)
  !is.na(x) & x == target
}

#' Registry subdirectory for exhibit TOC JSON files
#' @keywords internal
registry_exhibit_toc_subdir <- function() {
  REGISTRY_EXHIBIT_TOC_SUBDIR
}

#' Absolute path to \code{registry/exhibit_toc/}
#' @param registry_root Registry checkout root.
#' @keywords internal
registry_exhibit_toc_dir <- function(registry_root) {
  file.path(registry_root, registry_exhibit_toc_subdir())
}

#' Registry folder key for an exhibit TOC filename
#'
#' Prefer DOI -> \code{doi_to_registry_folder()} (same stem as
#' \code{studies/<folder>.yml}). Fall back to an explicit registry
#' \code{folder} / handle when no DOI is available.
#'
#' @param doi Optional DOI.
#' @param folder Optional registry folder / handle.
#' @return Character folder key (no extension).
#' @keywords internal
resolve_exhibit_toc_registry_folder <- function(doi = NULL, folder = NULL) {
  doi_chr <- trimws(as.character(doi[[1]] %|na|% doi %|na|% ""))
  doi_chr <- doi_chr[!is.na(doi_chr)]
  if (length(doi_chr) && nzchar(doi_chr[[1]])) {
    return(doi_to_registry_folder(doi_chr[[1]]))
  }
  folder_chr <- trimws(as.character(folder[[1]] %|na|% folder %|na|% ""))
  folder_chr <- folder_chr[!is.na(folder_chr)]
  if (length(folder_chr) && nzchar(folder_chr[[1]])) {
    return(folder_chr[[1]])
  }
  stop(
    "exhibit TOC needs a DOI or registry folder key.",
    call. = FALSE
  )
}

#' Absolute path to one study's registry exhibit TOC
#'
#' @param registry_root Registry checkout root.
#' @param folder Registry folder key (same as studies stub stem).
#' @return Character path \code{exhibit_toc/<folder>.json}.
#' @keywords internal
registry_exhibit_toc_path <- function(registry_root, folder) {
  file.path(
    registry_exhibit_toc_dir(registry_root),
    paste0(folder, ".json")
  )
}

#' Relative path of an exhibit TOC inside the registry repo
#' @param folder Registry folder key.
#' @keywords internal
registry_exhibit_toc_rel_path <- function(folder) {
  file.path(registry_exhibit_toc_subdir(), paste0(folder, ".json"))
}

#' GitHub raw URL for a registry exhibit TOC
#' @keywords internal
registry_exhibit_toc_url <- function(
  folder,
  registry_repo = DEFAULT_REGISTRY_REPO,
  ref = "main"
) {
  sprintf(
    "https://raw.githubusercontent.com/%s/%s/%s",
    registry_repo,
    ref,
    registry_exhibit_toc_rel_path(folder)
  )
}

#' Resolve a usable registry root for exhibit TOC I/O
#' @noRd
resolve_registry_root_for_exhibit_toc <- function(registry_root = NULL) {
  root <- registry_root %|na|% getOption("replicateEverything.registry_root", NULL)
  if (is.null(root) || !nzchar(as.character(root[[1]] %|na|% ""))) {
    root <- tryCatch(auto_detect_registry_root(), error = function(e) NULL)
  }
  if (is.null(root) || !nzchar(as.character(root[[1]] %|na|% ""))) {
    return(NULL)
  }
  root <- normalizePath(as.character(root[[1]]), winslash = "/", mustWork = FALSE)
  if (!dir.exists(root)) {
    return(NULL)
  }
  root
}

# Backward-compatible aliases (study-repo paths are no longer written).
#' @keywords internal
study_exhibit_toc_rel_path <- function(folder = NULL) {
  if (is.null(folder) || !nzchar(as.character(folder[[1]] %|na|% ""))) {
    return(file.path(registry_exhibit_toc_subdir(), "<folder>.json"))
  }
  registry_exhibit_toc_rel_path(folder)
}

#' @keywords internal
study_exhibit_toc_path <- function(registry_root, folder = NULL) {
  if (missing(folder) || is.null(folder)) {
    # Legacy: treat first arg as a path to a TOC file or directory -- unused.
    return(as.character(registry_root))
  }
  registry_exhibit_toc_path(registry_root, folder)
}

#' Compact one yaml step for the exhibit TOC
#' @noRd
compact_step_for_exhibit_toc <- function(step, paper_meta = NULL) {
  eng <- tryCatch(
    replication_engine(step, paper_meta),
    error = function(e) "r"
  )
  outs <- step$outputs %|na|% list()
  if (is.character(outs)) {
    outs <- as.list(outs[nzchar(outs)])
  } else if (is.list(outs)) {
    outs <- as.list(as.character(unlist(outs, use.names = FALSE)))
    outs <- outs[nzchar(as.character(outs))]
  } else {
    outs <- list()
  }
  group <- trimws(as.character(step$group[[1]] %|na|% step$group %|na|% ""))
  family <- trimws(as.character(step$family[[1]] %|na|% step$family %|na|% ""))
  label <- trimws(as.character(step$label[[1]] %|na|% step$label %|na|% ""))
  desc <- trimws(as.character(step$description[[1]] %|na|% step$description %|na|% ""))
  if (!nzchar(label)) {
    label <- if (nzchar(desc)) {
      desc
    } else {
      as.character(step$id[[1]] %|na|% step$id %|na|% "")
    }
  }
  code <- as.character(step$code[[1]] %|na|% step$code %|na|% "")
  make <- as.character(step$make[[1]] %|na|% step$make %|na|% "")
  list(
    id = as.character(step$id[[1]] %|na|% step$id),
    group = if (nzchar(group)) group else NULL,
    type = as.character(step$type %|na|% ""),
    label = label,
    description = if (nzchar(desc)) desc else NULL,
    family = if (nzchar(family)) family else NULL,
    engine = eng,
    shiny_run = isTRUE(step_shiny_run_enabled(step)),
    incomplete = isTRUE(step$incomplete %|na|% FALSE),
    requires_engine = step$requires_engine %|na|% step$required_engine %|na|% NULL,
    data_unavailable = step$data_unavailable %|na|% NULL,
    blocked_reason = {
      br <- trimws(as.character(step$blocked_reason[[1]] %|na|% step$blocked_reason %|na|% ""))
      if (nzchar(br)) br else NULL
    },
    outputs = outs,
    code = if (nzchar(code)) code else NULL,
    make = if (nzchar(make)) make else NULL
  )
}

#' Drop NULL fields from a compact TOC step (jsonlite-friendly)
#' @noRd
prune_null_toc_fields <- function(x) {
  if (!is.list(x)) {
    return(x)
  }
  keep <- !vapply(x, is.null, logical(1))
  x[keep]
}

#' Build an in-memory exhibit TOC from study metadata
#'
#' @param meta Parsed \code{replication.yml} (list).
#' @param audit_jobs Optional audit jobs data frame (rows for this study).
#'   When supplied, each step receives \code{build_ok}, \code{verified},
#'   \code{runtime_seconds} / timeout fields for fast Shiny list paint.
#' @return List with class \code{study_exhibit_toc}.
#' @keywords internal
build_study_exhibit_toc <- function(meta, audit_jobs = NULL) {
  if (is.null(meta) || !is.list(meta)) {
    stop("build_study_exhibit_toc() needs parsed study metadata.", call. = FALSE)
  }
  paper <- meta$paper %|na|% list()
  doi <- tryCatch(
    normalize_doi(paper$doi %|na|% paper$study_handle %|na|% ""),
    error = function(e) as.character(paper$doi %|na|% paper$study_handle %|na|% "")
  )
  steps <- tryCatch(
    collect_study_step_entries(meta),
    error = function(e) list()
  )
  compact <- lapply(steps, function(st) {
    prune_null_toc_fields(compact_step_for_exhibit_toc(st, paper_meta = paper))
  })
  sidebar <- tryCatch(
    as.list(study_sidebar_section_labels(meta)),
    error = function(e) list()
  )
  toc <- structure(
    list(
      schema = STUDY_EXHIBIT_TOC_SCHEMA,
      schema_version = STUDY_EXHIBIT_TOC_VERSION,
      generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
      doi = doi,
      sidebar = sidebar,
      steps = compact
    ),
    class = c("study_exhibit_toc", "list")
  )
  merge_study_exhibit_toc_audit(toc, audit_jobs)
}

#' Build exhibit TOC from a local study root
#'
#' When a registry checkout is discoverable, merges per-step audit status from
#' \code{audit_jobs.csv} into each exhibit entry.
#'
#' @param study_root Path to a folder-backed study with \code{replication.yml}.
#' @param audit_jobs Optional jobs data frame; when \code{NULL}, loads from the
#'   registry for this study's DOI / folder when possible.
#' @param registry_root Optional registry root for audit lookup.
#' @return List with class \code{study_exhibit_toc}.
#' @keywords internal
build_study_exhibit_toc_from_root <- function(
  study_root,
  audit_jobs = NULL,
  registry_root = NULL
) {
  root <- normalizePath(study_root, winslash = "/", mustWork = TRUE)
  yml <- study_replication_yaml_path(root)
  if (is.null(yml)) {
    stop("No replication.yml in ", root, call. = FALSE)
  }
  meta <- yaml::read_yaml(yml)
  paper <- meta$paper %|na|% list()
  doi <- paper$doi %|na|% paper$study_handle %|na|% NULL
  if (is.null(audit_jobs)) {
    audit_jobs <- load_study_audit_jobs_for_toc(
      doi = doi,
      folder = basename(root),
      registry_root = registry_root
    )
  }
  build_study_exhibit_toc(meta, audit_jobs = audit_jobs)
}

#' Write \code{registry/exhibit_toc/<folder>.json}
#'
#' @param toc Result of [build_study_exhibit_toc()].
#' @param registry_root Registry checkout root. When \code{NULL}, uses
#'   \code{getOption("replicateEverything.registry_root")} /
#'   [auto_detect_registry_root()].
#' @param folder Optional registry folder key; defaults from \code{toc$doi}.
#' @return Path written (character).
#' @keywords internal
write_study_exhibit_toc <- function(toc, registry_root = NULL, folder = NULL) {
  if (!is.list(toc)) {
    stop("write_study_exhibit_toc() needs a study_exhibit_toc list.", call. = FALSE)
  }
  root <- resolve_registry_root_for_exhibit_toc(registry_root)
  if (is.null(root)) {
    stop(
      "write_study_exhibit_toc() needs a registry root ",
      "(set options(replicateEverything.registry_root = ...) or pass registry_root).",
      call. = FALSE
    )
  }
  folder_key <- resolve_exhibit_toc_registry_folder(
    doi = toc$doi %|na|% folder,
    folder = folder
  )
  out_dir <- registry_exhibit_toc_dir(root)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  path <- registry_exhibit_toc_path(root, folder_key)
  payload <- list(
    schema = as.character(toc$schema %|na|% STUDY_EXHIBIT_TOC_SCHEMA),
    schema_version = as.integer(toc$schema_version %|na|% STUDY_EXHIBIT_TOC_VERSION),
    generated_at = as.character(
      toc$generated_at %|na|% format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
    ),
    doi = as.character(toc$doi %|na|% ""),
    folder = folder_key,
    sidebar = as.list(toc$sidebar %|na|% list()),
    steps = toc$steps %|na|% list()
  )
  jsonlite::write_json(
    payload,
    path,
    pretty = TRUE,
    auto_unbox = TRUE,
    null = "null"
  )
  normalizePath(path, winslash = "/", mustWork = FALSE)
}

#' Build and write the exhibit TOC into the registry
#'
#' Builds from a local study yaml, merges \code{audit_jobs.csv} when available,
#' and writes \code{registry/exhibit_toc/<folder>.json}. Studies without a
#' registry TOC still load via yaml in Shiny (fallback).
#'
#' @param location Study root (default \code{"."} / \code{"local"} / \code{"here"}).
#' @param registry_root Optional registry root for write + audit merge.
#' @return Invisibly, a list with \code{toc}, \code{path}.
#' @keywords internal
build_and_write_study_exhibit_toc <- function(location = ".", registry_root = NULL) {
  root <- resolve_study_root(location)
  reg <- resolve_registry_root_for_exhibit_toc(registry_root)
  toc <- build_study_exhibit_toc_from_root(root, registry_root = reg)
  path <- write_study_exhibit_toc(toc, registry_root = reg)
  message("Wrote exhibit TOC: ", path, " (", length(toc$steps %|na|% list()), " steps)")
  invisible(list(toc = toc, path = path))
}

#' Resolve a local study root for exhibit TOC rebuild (yaml structure)
#' @noRd
resolve_study_root_for_exhibit_toc <- function(doi = NULL, folder = NULL) {
  doi <- trimws(as.character(doi %|na|% ""))
  folder <- trimws(as.character(folder %|na|% ""))
  if (is.na(doi)) doi <- ""
  if (is.na(folder)) folder <- ""

  # Prefer an explicit local study-folders root before paper_context. Earlier
  # registry/session lookups can otherwise resolve a DOI to a different checkout.
  monorepo_roots <- unique(c(
    getOption("replicateEverything.study_folders_root", NULL),
    tryCatch(sibling_monorepo_root(), error = function(e) NULL),
    Sys.getenv("REPLICATE_MONOREPO_ROOT", unset = "")
  ))
  monorepo_roots <- monorepo_roots[
    vapply(monorepo_roots, function(x) nzchar(x %|na|% "") && dir.exists(x), logical(1))
  ]

  candidates <- character(0)
  if (nzchar(folder)) {
    candidates <- c(candidates, folder)
  }
  if (nzchar(doi)) {
    candidates <- c(
      candidates,
      study_folder_from_doi(doi),
      doi_to_registry_folder(doi)
    )
    # Common active-maintenance aliases are discoverable via index repo slug.
    idx <- tryCatch(load_index(), error = function(e) NULL)
    if (!is.null(idx) && "doi" %in% names(idx) && "repo" %in% names(idx)) {
      dn <- tryCatch(normalize_doi(doi), error = function(e) doi)
      norms <- vapply(
        as.character(idx$doi),
        function(x) tryCatch(normalize_doi(x), error = function(e) x),
        character(1)
      )
      hit <- which(norms == dn)
      if (length(hit)) {
        repo <- as.character(idx$repo[[hit[[1]]]] %|na|% "")
        if (nzchar(repo) && grepl("/", repo, fixed = TRUE)) {
          candidates <- c(candidates, basename(repo))
        }
      }
    }
  }
  candidates <- unique(candidates[nzchar(candidates)])
  for (mr in monorepo_roots) {
    for (cand_name in candidates) {
      cand <- file.path(mr, cand_name)
      if (dir.exists(cand) && study_has_replication_yaml(cand)) {
        return(normalizePath(cand, winslash = "/", mustWork = FALSE))
      }
    }
  }

  if (nzchar(doi) || nzchar(folder)) {
    root <- tryCatch(
      substantive_check_study_root(
        if (nzchar(doi)) doi else NULL,
        folder = if (nzchar(folder)) folder else NULL
      ),
      error = function(e) NULL
    )
    if (!is.null(root) && dir.exists(root) && study_has_replication_yaml(root)) {
      return(normalizePath(root, winslash = "/", mustWork = FALSE))
    }
  }
  NULL
}

#' Rewrite registry exhibit TOCs after a registry audit upserts jobs
#'
#' For each audited DOI with a discoverable local study root (yaml structure),
#' rebuilds \code{registry/exhibit_toc/<folder>.json} from the full
#' \code{audit_jobs.csv} so Shiny blue ticks (\code{verified} /
#' \code{substantive_ok}) refresh without a separate bake. Soft-fails per
#' study (missing checkout -> skip).
#'
#' @param audit An \code{audit_everything} object (uses \code{$results}).
#' @param registry_root Registry root for jobs lookup and TOC write.
#' @param verbose If \code{TRUE}, message each rewrite / skip reason.
#' @return Character vector of TOC paths written (invisible).
#' @keywords internal
rewrite_audited_study_exhibit_tocs <- function(
  audit,
  registry_root = NULL,
  verbose = FALSE
) {
  results <- audit$results %|na|% NULL
  if (is.null(results) || !is.data.frame(results) || nrow(results) < 1L) {
    return(invisible(character(0)))
  }
  reg <- resolve_registry_root_for_exhibit_toc(registry_root)
  if (is.null(reg)) {
    if (isTRUE(verbose)) {
      warning(
        "Exhibit TOC rewrite skipped: no registry root available.",
        call. = FALSE
      )
    }
    return(invisible(character(0)))
  }

  dois <- trimws(as.character(results$doi %|na|% ""))
  folders <- if ("folder" %in% names(results)) {
    trimws(as.character(results$folder %|na|% ""))
  } else {
    rep("", nrow(results))
  }
  folders[is.na(folders)] <- ""
  dois[is.na(dois)] <- ""
  key <- paste(dois, folders, sep = "\r")
  keep <- nzchar(dois) | nzchar(folders)
  if (!any(keep)) {
    return(invisible(character(0)))
  }
  uniq <- !duplicated(key) & keep
  written <- character(0)

  for (i in which(uniq)) {
    doi <- dois[[i]]
    folder <- folders[[i]]
    folder_key <- tryCatch(
      resolve_exhibit_toc_registry_folder(
        doi = if (nzchar(doi)) doi else NULL,
        folder = if (nzchar(folder)) folder else NULL
      ),
      error = function(e) ""
    )
    if (!nzchar(folder_key)) {
      next
    }
    study_root <- resolve_study_root_for_exhibit_toc(
      doi = if (nzchar(doi)) doi else NULL,
      folder = if (nzchar(folder)) folder else NULL
    )
    if (is.null(study_root)) {
      if (isTRUE(verbose)) {
        message(
          "Exhibit TOC rewrite skipped (no local study root): ",
          if (nzchar(doi)) doi else folder
        )
      }
      next
    }
    path <- tryCatch(
      {
        jobs <- load_study_audit_jobs_for_toc(
          doi = if (nzchar(doi)) doi else NULL,
          folder = folder_key,
          registry_root = reg
        )
        toc <- build_study_exhibit_toc_from_root(
          study_root,
          audit_jobs = jobs,
          registry_root = reg
        )
        write_study_exhibit_toc(toc, registry_root = reg, folder = folder_key)
      },
      error = function(e) {
        if (isTRUE(verbose)) {
          warning(
            "Could not rewrite exhibit TOC for ",
            folder_key,
            ": ",
            conditionMessage(e),
            call. = FALSE
          )
        }
        ""
      }
    )
    if (nzchar(path %|na|% "")) {
      written <- c(written, path)
      if (isTRUE(verbose)) {
        message("Rewrote exhibit TOC: ", path)
      }
    }
  }
  invisible(written)
}

#' Rewrite exhibit TOCs from the current audit jobs CSV
#'
#' Used after a light registry refresh fills bake `substantive_ok` so Shiny
#' ground-truth ticks can update without a live re-audit.
#'
#' @keywords internal
rewrite_registry_exhibit_tocs_from_jobs <- function(
  registry_root = NULL,
  verbose = FALSE
) {
  jobs <- read_registry_audit_jobs(registry_root)
  if (is.null(jobs) || !nrow(jobs)) {
    return(invisible(character(0)))
  }
  rewrite_audited_study_exhibit_tocs(
    list(results = jobs),
    registry_root = registry_root,
    verbose = verbose
  )
}

#' Whether a parsed object looks like a study exhibit TOC
#' @keywords internal
is_study_exhibit_toc <- function(x) {
  if (!is.list(x)) {
    return(FALSE)
  }
  schema <- as.character(x$schema %|na|% "")
  if (identical(schema, STUDY_EXHIBIT_TOC_SCHEMA)) {
    return(TRUE)
  }
  # Accept untagged payloads that still carry a steps list (older drafts).
  is.list(x$steps) && length(x$steps) > 0L &&
    !is.null(x$steps[[1]]$id) &&
    !is.null(x$steps[[1]]$type)
}

#' Read exhibit TOC from a local JSON path
#'
#' @param path_or_root Path to an exhibit TOC JSON file. For convenience, a
#'   registry root may be passed together with \code{folder} (see
#'   [load_study_exhibit_toc()]).
#' @param folder Optional registry folder key when \code{path_or_root} is a
#'   registry root directory.
#' @return TOC list, or \code{NULL} when missing / invalid.
#' @keywords internal
read_study_exhibit_toc <- function(path_or_root, folder = NULL) {
  if (is.null(path_or_root) || !nzchar(as.character(path_or_root[[1]] %|na|% ""))) {
    return(NULL)
  }
  path <- as.character(path_or_root[[1]])
  if (dir.exists(path)) {
    if (!is.null(folder) && nzchar(as.character(folder[[1]] %|na|% ""))) {
      path <- registry_exhibit_toc_path(path, as.character(folder[[1]]))
    } else {
      # Not a TOC file; callers should use load_study_exhibit_toc(doi=...).
      return(NULL)
    }
  }
  if (!file.exists(path)) {
    return(NULL)
  }
  toc <- tryCatch(
    jsonlite::fromJSON(path, simplifyVector = FALSE),
    error = function(e) NULL
  )
  if (!is_study_exhibit_toc(toc)) {
    return(NULL)
  }
  structure(toc, class = c("study_exhibit_toc", "list"))
}

#' Expand TOC steps into yaml-like replication entries for Shiny
#'
#' @param toc Result of [read_study_exhibit_toc()] / [build_study_exhibit_toc()].
#' @return List of step entry lists (display + prep).
#' @keywords internal
study_exhibit_toc_as_entries <- function(toc) {
  if (!is_study_exhibit_toc(toc)) {
    return(list())
  }
  steps <- toc$steps %|na|% list()
  entries <- lapply(steps, function(st) {
    if (!is.list(st)) {
      return(NULL)
    }
    id <- as.character(st$id[[1]] %|na|% st$id %|na|% "")
    if (!nzchar(id)) {
      return(NULL)
    }
    out <- list(
      id = id,
      type = as.character(st$type %|na|% ""),
      label = as.character(st$label %|na|% id),
      engine = as.character(st$engine %|na|% "r"),
      shiny_run = if (is.null(st$shiny_run)) TRUE else isTRUE(st$shiny_run),
      incomplete = isTRUE(st$incomplete %|na|% FALSE)
    )
    for (field in c(
      "group", "description", "family", "requires_engine",
      "data_unavailable", "blocked_reason", "code", "make",
      "runtime_label"
    )) {
      val <- st[[field]]
      if (!is.null(val) && !(is.character(val) && !any(nzchar(val)))) {
        out[[field]] <- val
      }
    }
    # Audit / timing fields (schema v2+). Keep explicit NA/null so Shiny can
    # distinguish unknown (muted) from missing-on-old-TOC.
    for (field in c("build_ok", "verified", "timed_out")) {
      if (field %in% names(st)) {
        out[[field]] <- exhibit_audit_as_tri_logical(st[[field]])
      }
    }
    if ("runtime_seconds" %in% names(st)) {
      secs <- suppressWarnings(as.numeric(st$runtime_seconds[[1]] %|na|% st$runtime_seconds))
      out$runtime_seconds <- if (is.finite(secs)) secs else NA_real_
    }
    if ("timeout_seconds" %in% names(st)) {
      cap <- suppressWarnings(as.numeric(st$timeout_seconds[[1]] %|na|% st$timeout_seconds))
      if (is.finite(cap)) {
        out$timeout_seconds <- cap
      }
    }
    outs <- st$outputs %|na|% NULL
    if (!is.null(outs) && length(outs)) {
      out$outputs <- if (is.list(outs)) outs else as.list(as.character(outs))
    }
    out
  })
  Filter(Negate(is.null), entries)
}

#' Resolve a study exhibit TOC for Shiny / list load
#'
#' Preference order: explicit path -> local
#' \code{registry/exhibit_toc/<folder>.json} -> remote registry GitHub raw.
#' Returns \code{NULL} when absent so callers fall back to yaml-derived lists.
#' Study-repo \code{outputs/study_exhibit_toc.json} is **not** consulted.
#'
#' @param doi Optional DOI (preferred key for the registry folder stem).
#' @param folder Optional registry folder / handle.
#' @param registry_root Optional local registry checkout.
#' @param registry_repo Registry GitHub slug for remote fetch.
#' @param ref Git ref (default \code{"main"}).
#' @param path Optional explicit TOC file path.
#' @param study_root Ignored (kept for call compatibility); study repos no
#'   longer store exhibit TOCs.
#' @param study_repo Ignored (kept for call compatibility).
#' @return TOC list or \code{NULL}.
#' @keywords internal
load_study_exhibit_toc <- function(
  doi = NULL,
  folder = NULL,
  registry_root = NULL,
  registry_repo = DEFAULT_REGISTRY_REPO,
  ref = "main",
  path = NULL,
  study_root = NULL,
  study_repo = NULL
) {
  if (!is.null(path) && nzchar(as.character(path[[1]] %|na|% ""))) {
    hit <- read_study_exhibit_toc(path)
    if (!is.null(hit)) {
      return(hit)
    }
  }

  folder_key <- tryCatch(
    resolve_exhibit_toc_registry_folder(doi = doi, folder = folder),
    error = function(e) ""
  )
  if (!nzchar(folder_key)) {
    return(NULL)
  }

  reg <- resolve_registry_root_for_exhibit_toc(registry_root)
  if (!is.null(reg)) {
    hit <- read_study_exhibit_toc(reg, folder = folder_key)
    if (!is.null(hit)) {
      return(hit)
    }
  }

  repo <- as.character(registry_repo[[1]] %|na|% registry_repo %|na|% DEFAULT_REGISTRY_REPO)
  if (!nzchar(repo)) {
    return(NULL)
  }
  ref <- as.character(ref[[1]] %|na|% "main")
  url <- registry_exhibit_toc_url(folder_key, registry_repo = repo, ref = ref)
  txt <- tryCatch(
    {
      resp <- safe_http_get(url, timeout = 8)
      if (httr::status_code(resp) >= 400L) {
        NULL
      } else {
        httr::content(resp, as = "text", encoding = "UTF-8")
      }
    },
    error = function(e) NULL
  )
  if (is.null(txt) || !nzchar(txt)) {
    return(NULL)
  }
  toc <- tryCatch(
    jsonlite::fromJSON(txt, simplifyVector = FALSE),
    error = function(e) NULL
  )
  if (!is_study_exhibit_toc(toc)) {
    return(NULL)
  }
  structure(toc, class = c("study_exhibit_toc", "list"))
}

#' Find one exhibit-TOC step by id or group, optionally matching engine
#' @keywords internal
find_exhibit_toc_entry <- function(entries, what, language = NULL) {
  if (is.null(entries) || !length(entries)) {
    return(NULL)
  }
  what <- as.character(what[[1L]] %|na|% what %|na|% "")
  if (!nzchar(what)) {
    return(NULL)
  }
  ids <- vapply(entries, function(x) {
    as.character(x$id[[1L]] %|na|% x$id %|na|% "")
  }, character(1))
  exact <- which(ids == what)
  if (length(exact) == 1L) {
    return(entries[[exact[[1L]]]])
  }
  groups <- vapply(entries, function(x) {
    grp <- as.character(x$group[[1L]] %|na|% x$group %|na|% "")
    if (nzchar(grp)) grp else as.character(x$id[[1L]] %|na|% x$id %|na|% "")
  }, character(1))
  hits <- which(groups == what | ids == what)
  if (!length(hits)) {
    return(NULL)
  }
  lang <- tolower(trimws(as.character(language[[1L]] %|na|% language %|na|% "")))
  if (nzchar(lang)) {
    lang_hits <- hits[vapply(entries[hits], function(x) {
      identical(tolower(as.character(x$engine[[1L]] %|na|% x$engine %|na|% "r")), lang)
    }, logical(1))]
    if (length(lang_hits)) {
      hits <- lang_hits
    }
  }
  entries[[hits[[1L]]]]
}

#' Load a registry exhibit TOC entry for Display without parsing study yaml
#' @keywords internal
exhibit_toc_display_entry <- function(
  doi,
  what,
  language = NULL,
  folder = NULL,
  registry_repo = DEFAULT_REGISTRY_REPO
) {
  toc <- tryCatch(
    load_study_exhibit_toc(
      doi = doi,
      folder = folder,
      registry_repo = registry_repo
    ),
    error = function(e) NULL
  )
  if (is.null(toc)) {
    return(NULL)
  }
  entries <- tryCatch(study_exhibit_toc_as_entries(toc), error = function(e) list())
  find_exhibit_toc_entry(entries, what, language = language)
}

#' Resolve saved display artifact paths from a registry exhibit TOC
#'
#' Prefers local sibling study files, then the study-repo raw URL from
#' \code{paper_context()}. Returns \code{character(0)} when the TOC or
#' declared outputs are missing so callers can fall back to yaml.
#'
#' @keywords internal
exhibit_toc_artifact_paths <- function(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL
) {
  entry <- exhibit_toc_display_entry(
    doi,
    what,
    language = language,
    folder = folder,
    registry_repo = repo %|na|% DEFAULT_REGISTRY_REPO
  )
  if (is.null(entry) || isTRUE(is_prep_entry(entry))) {
    return(character(0))
  }
  rels <- tryCatch(
    study_declared_displayable_rels(entry),
    error = function(e) character(0)
  )
  if (!length(rels)) {
    rels <- tryCatch(
      study_artifact_rel_candidates(entry),
      error = function(e) character(0)
    )
  }
  if (!length(rels)) {
    return(character(0))
  }
  ctx <- tryCatch(
    paper_context(doi, repo = repo, folder = folder),
    error = function(e) NULL
  )
  if (is.null(ctx)) {
    return(character(0))
  }
  paths <- character(0)
  for (rel in rels) {
    found <- NULL
    if (!is.null(ctx$local_root) && nzchar(as.character(ctx$local_root))) {
      local <- tryCatch(
        confine_study_rel_path(rel, ctx$local_root, ctx),
        error = function(e) NULL
      )
      if (!is.null(local) && file.exists(local)) {
        found <- normalizePath(local, winslash = "/", mustWork = FALSE)
      }
    }
    if (is.null(found) && !is.null(ctx$base_url) && nzchar(as.character(ctx$base_url))) {
      found <- registry_url(ctx$base_url, rel)
    }
    if (!is.null(found) && nzchar(found)) {
      paths <- c(paths, found)
    }
  }
  unique(paths[nzchar(paths)])
}

#' Load a saved table/figure artifact from the exhibit TOC when possible
#'
#' Returns loaded Display content, or \code{NULL} when the TOC path cannot
#' serve the request (prep steps, missing TOC, missing files).
#'
#' @keywords internal
load_display_artifact_from_exhibit_toc <- function(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL
) {
  paths <- exhibit_toc_artifact_paths(
    doi,
    what,
    language = language,
    repo = repo,
    folder = folder
  )
  if (!length(paths)) {
    return(NULL)
  }
  loaded <- lapply(paths, load_artifact_file_path)
  loaded <- Filter(function(x) !artifact_content_missing(x), loaded)
  if (!length(loaded)) {
    return(NULL)
  }
  if (length(loaded) == 1L) {
    return(loaded[[1L]])
  }
  if (all(vapply(loaded, function(x) is.character(x) && length(x) == 1L, logical(1)))) {
    return(vapply(loaded, as.character, character(1)))
  }
  loaded
}
