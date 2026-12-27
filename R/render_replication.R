#' Merge full study package steps into a lightweight registry stub
#'
#' Registry stubs omit the DAG. When the stub points at a package-backed study,
#' load `steps:` from the study package yaml (local install or configured path).
#'
#' @param meta Parsed replication metadata.
#' @param ctx Paper context from \code{paper_context()}.
#' @return Updated metadata list.
#' @keywords internal
enrich_package_replication_meta <- function(meta, ctx) {
  if (!is_package_replication(meta)) {
    return(meta)
  }
  steps <- meta$steps %|na|% list()
  if (length(steps) > 0L) {
    return(meta)
  }

  pkg_meta <- fetch_package_replication_yaml(meta, ctx)
  if (!is.null(pkg_meta) && length(pkg_meta$steps %|na|% list()) > 0L) {
    meta$steps <- pkg_meta$steps
    return(meta)
  }

  pkg <- as.character(meta$paper$package[[1]])
  ensure_replication_package(pkg, meta = meta, ctx = ctx)
  if (replication_package_usable(pkg)) {
    pkg_meta <- tryCatch(
      read_package_replication_meta(pkg),
      error = function(e) NULL
    )
    if (!is.null(pkg_meta) && length(pkg_meta$steps %|na|% list()) > 0L) {
      meta$steps <- pkg_meta$steps
    }
  }
  meta
}

#' Fetch replication metadata for a paper (uncached)
#'
#' Implementation used by [get_replication_meta()]. Prefer the memoized
#' wrapper in call sites.
#'
#' @inheritParams get_replication_meta
#' @return Parsed \code{replication.yml} contents.
#' @keywords internal
get_replication_meta_impl <- function(doi, repo = NULL, folder = NULL) {
  doi_resolved <- resolve_doi_input(doi)
  doi <- doi_resolved$doi
  is_local <- isTRUE(doi_resolved$is_local)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  if (!is.null(doi_resolved$local_root) && dir.exists(doi_resolved$local_root)) {
    ctx$local_root <- doi_resolved$local_root
  }
  meta <- NULL
  source_used <- NULL

  # 1. Local study root
  local_roots <- character(0)
  if (!is.null(ctx$local_root) && nzchar(as.character(ctx$local_root))) {
    local_roots <- c(local_roots, as.character(ctx$local_root))
  }
  sibling <- tryCatch(resolve_local_study_folder(doi), error = function(e) NULL)
  if (!is.null(sibling)) {
    local_roots <- c(local_roots, sibling)
  }
  for (root in unique(local_roots)) {
    for (rel in c("replication.yml", "inst/replication.yml")) {
      local_yml <- file.path(root, rel)
      if (file.exists(local_yml)) {
        meta <- yaml::read_yaml(local_yml)
        source_used <- local_yml
        if (is.null(ctx$local_root)) {
          ctx$local_root <- root
        }
        break
      }
    }
    if (!is.null(meta)) {
      break
    }
  }

  # 2. Configured registry stub
  if (is.null(meta)) {
    registry_root <- getOption("replicateEverything.registry_root", NULL)
    if (!is.null(registry_root) && dir.exists(registry_root)) {
      stub_path <- ctx$registry_stub_path %|na|%
        registry_study_yaml_path(registry_root, ctx$folder)
      if (!is.null(stub_path) && file.exists(stub_path)) {
        meta <- tryCatch(yaml::read_yaml(stub_path), error = function(e) NULL)
        if (!is.null(meta)) {
          source_used <- stub_path
        }
      }
    }
  }

  # 3. Remote registry stub (flat studies/<folder>.yml only).
  # Unpublished local folders are not in the GitHub registry.
  if (is.null(meta) && !is_local) {
    remote_url <- registry_study_yaml_url(ctx$folder)
    meta <- read_yaml_url(remote_url)
    if (!is.null(meta)) {
      source_used <- remote_url
    }
  }

  if (is.null(meta)) {
    stop(
      "Could not load replication.yml for ", doi, ".\n",
      "Tried, in order:\n",
      "  1. Local study root (replication.yml / inst/replication.yml)\n",
      "  2. Configured registry stub under options(replicateEverything.registry_root)\n",
      "  3. Remote registry stub at ", registry_study_yaml_url(ctx$folder), "\n",
      "Set options(replicateEverything.registry_root = ..., ",
      "replicateEverything.study_folders_root = ...) or run ",
      "configure_local_monorepo() from a monorepo checkout.",
      call. = FALSE
    )
  }

  attr(meta, "replication_meta_source") <- source_used
  meta <- enrich_package_replication_meta(meta, ctx)
  meta <- enrich_folder_study_replication_meta(meta, ctx)
  if (is_folder_study_replication(meta, ctx)) {
    local_root <- resolve_study_folder_path(meta, ctx)
    if (!is.null(local_root) && dir.exists(local_root)) {
      meta <- complete_folder_study_meta(meta, local_root)
    }
  }
  meta <- merge_extended_study_meta(meta, ctx)
  meta <- overlay_registry_study_author(meta, ctx)
  meta
}

#' Fetch replication metadata for a paper
#'
#' Deterministic resolution order (first hit wins; no silent URL scavenges):
#' 1. Local study root (`ctx$local_root` or configured study folders / monorepo)
#' 2. Configured registry stub (`registry_root/studies/<folder>.yml`)
#' 3. Remote registry stub URL for the configured registry repo
#'
#' Results are memoized in-process by DOI / repo / folder so repeated Shiny
#' and audit lookups do not re-read yaml.
#'
#' @param doi Character. DOI of the paper (or study handle / local path
#'   accepted by [prepare_doi_for_replication()]).
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name from \code{index.csv}.
#'
#' @return Parsed \code{replication.yml} contents.
#' @keywords internal
get_replication_meta <- function(doi, repo = NULL, folder = NULL) {
  resolved <- tryCatch(
    resolve_doi_input(doi),
    error = function(e) NULL
  )
  doi_key <- if (!is.null(resolved) && !is.null(resolved$doi)) {
    resolved$doi
  } else {
    tryCatch(
      prepare_doi_for_replication(doi),
      error = function(e) normalize_doi(doi)
    )
  }
  root_key <- if (!is.null(resolved) && !is.null(resolved$local_root)) {
    normalizePath(resolved$local_root, winslash = "/", mustWork = FALSE)
  } else {
    ""
  }
  key <- paste(
    doi_key,
    repo %|na|% "",
    folder %|na|% "",
    root_key,
    sep = "\x1f"
  )
  if (exists(key, envir = .replication_meta_cache, inherits = FALSE)) {
    cached <- get(key, envir = .replication_meta_cache)
    # Drop memoized registry stubs that never got study-repo steps (e.g. cached
    # while the GitHub study repo was still private).
    if (replication_meta_worth_caching(cached)) {
      return(cached)
    }
    rm(list = key, envir = .replication_meta_cache)
  }
  meta <- get_replication_meta_impl(doi, repo = repo, folder = folder)
  if (replication_meta_worth_caching(meta)) {
    assign(key, meta, envir = .replication_meta_cache)
  }
  meta
}

#' Whether parsed replication meta is complete enough to memoize
#'
#' Folder-backed registry stubs omit \code{steps:}; caching them after a failed
#' GitHub fetch leaves Shiny stuck on
#' "replication.yml must declare a non-empty steps: block" even after the study
#' repo becomes public.
#'
#' @param meta Parsed replication metadata.
#' @return Logical.
#' @keywords internal
replication_meta_worth_caching <- function(meta) {
  if (is.null(meta) || !is.list(meta)) {
    return(FALSE)
  }
  if (length(meta$steps %|na|% list()) > 0L) {
    return(TRUE)
  }
  # Non-folder studies (or stubs with no study repo) may legitimately lack
  # steps until a later enrich; still cache to avoid hammering the registry.
  tryCatch(
    !is_folder_study_replication(meta, NULL),
    error = function(e) TRUE
  )
}

#' @keywords internal
.replication_meta_cache <- new.env(parent = emptyenv())

#' Join a registry base URL with a relative path without duplicate slashes.
#'
#' @param base Character base URL.
#' @param rel Character relative path.
#' @keywords internal
registry_url <- function(base, rel) {
  paste0(sub("/$", "", base), "/", sub("^/", "", rel))
}

#' Resolve a precomputed artifact under the registry study folder
#'
#' The artifact location comes from a single rule -- \code{study_artifact_rel_path()}
#' (first displayable path from \code{outputs:} in \code{replication.yml}, or the
#' type-based default). Builds write to that same path, so lookup is deterministic:
#' return the local file when present, otherwise the registry URL. Availability of
#' the remote file is decided by the actual fetch in \code{load_artifact_file_path()},
#' not by a separate existence probe.
#'
#' Package-backed studies ship display artifacts on the study package and are
#' resolved elsewhere (see \code{get_artifact_path()}).
#'
#' @param what Replication id (used only when \code{rep} is unavailable).
#' @param ctx Paper context.
#' @param rep Replication entry from \code{replication.yml}.
#' @param doi Unused; retained for backward compatibility.
#' @keywords internal
resolve_registry_artifact_path <- function(what, ctx, rep = NULL, doi = NULL) {
  if (is.null(rep)) {
    return(NULL)
  }
  for (rel in study_artifact_rel_candidates(rep)) {
    if (!is.null(ctx$local_root)) {
      local <- file.path(ctx$local_root, rel)
      if (file.exists(local)) {
        return(normalizePath(local, winslash = "/", mustWork = FALSE))
      }
    }
  }
  for (rel in study_artifact_rel_candidates(rep)) {
    url <- registry_url(ctx$base_url, rel)
    if (nzchar(url)) {
      return(url)
    }
  }
  NULL
}

#' Remote GitHub raw URLs for a package-backed artifact
#' @keywords internal
package_artifact_remote_candidates <- function(what, meta, ctx, rep = NULL) {
  repo <- tryCatch(package_repo_slug(meta, ctx), error = function(e) NULL)
  if (is.null(repo) || !nzchar(as.character(repo))) {
    return(character(0))
  }
  ref <- package_repo_ref(meta)
  base <- paste0("https://raw.githubusercontent.com/", repo, "/", ref, "/")
  cands <- character(0)
  if (!is.null(rep)) {
    for (rel in study_artifact_rel_candidates(rep)) {
      rel <- gsub("^/+", "", gsub("\\\\", "/", as.character(rel)))
      if (nzchar(rel)) {
        cands <- c(cands, paste0(base, rel))
      }
    }
  }
  for (ext in c("html", "png", "rds", "svg")) {
    cands <- c(cands, paste0(base, "inst/report/artifacts/", what, ".", ext))
  }
  unique(cands[nzchar(cands)])
}

#' @keywords internal
package_installed_artifact_path <- function(what, pkg, meta = NULL, ctx = NULL) {
  if (!is.null(meta) && !is.null(ctx)) {
    local_root <- resolve_replication_package_path(pkg, meta, ctx)
    art_dir <- study_artifact_dir(meta, ctx, installed = FALSE, package = pkg)
    if (!is.null(local_root) && !is.null(art_dir)) {
      for (ext in c("png", "pdf", "html", "rds", "svg")) {
        path <- file.path(local_root, "inst", "report", "artifacts", paste0(what, ".", ext))
        if (file.exists(path)) {
          return(normalizePath(path, winslash = "/", mustWork = FALSE))
        }
      }
    }
  }
  if (!replication_package_usable(pkg)) {
    return(NULL)
  }
  art_dir <- if (!is.null(meta)) {
    study_artifact_dir(meta, ctx, installed = TRUE, package = pkg)
  } else {
    system.file("report", "artifacts", package = pkg)
  }
  if (is.null(art_dir) || !nzchar(art_dir)) {
    return(NULL)
  }
  for (ext in c("png", "pdf", "html", "rds", "svg")) {
    path <- file.path(art_dir, paste0(what, ".", ext))
    if (file.exists(path)) {
      return(normalizePath(path, winslash = "/", mustWork = FALSE))
    }
  }
  NULL
}

#' @keywords internal
artifact_content_missing <- function(x) {
  if (is.null(x)) {
    return(TRUE)
  }
  if (is.character(x)) {
    if (!length(x)) {
      return(TRUE)
    }
    if (length(x) == 1L) {
      return(!nzchar(x))
    }
    # Multi-panel paths: missing only when every entry is blank.
    return(all(!nzchar(x)))
  }
  FALSE
}

#' Load artifact bytes from a local path or registry URL
#'
#' @param path Local path or HTTP(S) URL.
#' @keywords internal
load_artifact_file_path <- function(path) {
  if (artifact_content_missing(path)) {
    return(NULL)
  }
  if (grepl("^https?://", path, ignore.case = TRUE)) {
    ext <- tolower(tools::file_ext(path))
    resp <- tryCatch(
      safe_http_get(path, timeout = 20),
      error = function(e) NULL
    )
    if (is.null(resp) || httr::status_code(resp) >= 400L) {
      return(NULL)
    }
    if (ext %in% c("png", "pdf", "svg", "jpg", "jpeg", "xlsx", "xlsm", "xls")) {
      tmp <- tempfile(fileext = paste0(".", ext))
      writeBin(httr::content(resp, as = "raw"), tmp)
      return(tmp)
    }
    # Binary tabular sinks (prep .rds/.dta, etc.): materialize then preview.
    if (ext %in% c("rds", "csv", "dta")) {
      tmp <- tempfile(fileext = paste0(".", ext))
      writeBin(httr::content(resp, as = "raw"), tmp)
      on.exit(unlink(tmp), add = TRUE)
      return(read_artifact_file(tmp, ext))
    }
    txt <- httr::content(resp, as = "text", encoding = "UTF-8")
    if (ext == "html") {
      return(normalize_html_table(paste(txt, collapse = "\n")))
    }
    return(paste(txt, collapse = "\n"))
  }
  if (!file.exists(path)) {
    return(NULL)
  }
  read_artifact_file(path, tolower(tools::file_ext(path)))
}

#' Replication entries from a study package when the registry stub omits them
#'
#' @param meta Parsed replication metadata.
#' @return List of replication/prep entries.
#' @keywords internal
package_replication_entries <- function(meta) {
  if (!is_package_replication(meta)) {
    return(list())
  }
  pkg <- as.character(meta$paper$package[[1]])
  if (!requireNamespace(pkg, quietly = TRUE)) {
    return(list())
  }
  pkg_meta <- tryCatch(
    read_package_replication_meta(pkg),
    error = function(e) NULL
  )
  if (is.null(pkg_meta)) {
    return(list())
  }
  package_yaml_entries(pkg_meta)
}

#' Render a single replication
#'
#' Loads data, sources the replication script, and returns a typed result
#' envelope suitable for Shiny display or artifact generation.
#'
#' @param doi Character. DOI of the paper.
#' @param what Character. Replication identifier (logical id, e.g. \code{"tab_1"}).
#' @param language Optional \code{"R"} or \code{"stata"}.
#' @param install_deps Logical. Install missing CRAN dependencies when
#'   \code{TRUE}. Defaults to \code{FALSE}.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name from \code{index.csv}.
#'
#' @return A list with \code{id}, \code{type}, \code{object}, and \code{format}.
#'
#' @examples
#' \dontrun{
#' render_replication("10.1177/00491241211036161", "fig_1")
#' render_replication("10.1017/S0003055403000534", "tab_1", language = "stata")
#' render_replication("10.1017/S0003055422000284", "tab_1")
#' render_replication("rep-template", "tab_1")
#' }
#'
#' @keywords internal
render_replication <- function(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL,
  skip_prep = FALSE,
  force = FALSE,
  meta = NULL,
  ctx = NULL,
  engines = NULL
) {
  doi <- prepare_doi_for_replication(doi)
  if (is.null(meta)) {
    meta <- get_replication_meta(doi, repo = repo, folder = folder)
  }
  # Scope readiness to the engine being run. Otherwise a multi-language study
  # (e.g. R + Stata) fails every R audit/live run when Stata is absent.
  if (is.null(language) || !nzchar(trimws(as.character(language[[1]] %|na|% "")))) {
    rep_for_engine <- tryCatch(
      find_replication_entry(meta, what, language = NULL),
      error = function(e) NULL
    )
    if (!is.null(rep_for_engine)) {
      language <- replication_engine(rep_for_engine, meta$paper)
    }
  }
  engines_for_ready <- engines
  if (
    (is.null(engines_for_ready) || !length(engines_for_ready)) &&
      !is.null(language)
  ) {
    lang <- tolower(trimws(as.character(language[[1]] %|na|% "")))
    if (nzchar(lang)) {
      engines_for_ready <- lang
    }
  }
  assert_study_ready_for_replication(
    doi,
    meta = meta,
    repo = repo,
    folder = folder,
    install_deps = install_deps,
    engines = engines_for_ready
  )
  if (is.null(ctx)) {
    ctx <- paper_context(doi, repo = repo, folder = folder)
  }

  # GitHub clones omit gitignored original/; fetch declared remote roots
  # before ancestor / prep skip so a tracked deposit.csv cannot hide a
  # missing input tree. Writes into the resolved local/cache study root.
  if (!is_package_replication(meta)) {
    study_root <- tryCatch(
      ensure_study_folder_local(meta, ctx),
      error = function(e) ctx$local_root
    )
    if (!is.null(study_root) && dir.exists(study_root)) {
      meta <- tryCatch(
        complete_folder_study_meta(meta, study_root),
        error = function(e) meta
      )
      ctx$local_root <- study_root
      materialize_study_declared_inputs(meta, ctx = ctx, study_root = study_root)
    }
  }

  if (is_package_replication(meta)) {
    pkg <- as.character(meta$paper$package[[1]])
    ensure_replication_package(pkg, meta = meta, ctx = ctx)
    pkg_meta <- tryCatch(
      read_package_replication_meta(pkg),
      error = function(e) meta
    )
    obj <- run_package_replication(
      pkg,
      what,
      meta = pkg_meta,
      install_deps = install_deps
    )
    entries <- package_yaml_entries(pkg_meta)
    if (length(entries) == 0L) {
      entries <- package_yaml_entries(meta)
    }
    rep_matches <- entries[vapply(entries, function(x) identical(x$id, what), logical(1))]
    rep <- if (length(rep_matches) > 0) {
      rep_matches[[1]]
    } else {
      list(id = what, type = "unknown", description = "Package-backed replication")
    }
    has_fmt <- !is.null(rep$format) && nzchar(as.character(rep$format[[1]] %|na|% ""))
    return(structure(
      list(
        id = what,
        type = rep$type %|na|% "unknown",
        object = obj,
        format = infer_result_format(obj, rep$type %|na|% "unknown"),
        has_format = has_fmt,
        meta = rep,
        source = "package"
      ),
      class = "replication_result"
    ))
  }

  rep <- find_replication_entry(meta, what, language = language)

  if (is_prep_entry(rep)) {
  run_ctx <- step_code_context(rep, meta, ctx)
  study_root <- step_study_root(rep, meta, ctx)
    if (!isTRUE(force) && step_outputs_ready(rep, run_ctx, meta = meta)) {
      out_path <- step_primary_output_path(rep, run_ctx, meta = meta)
      return(structure(
        list(
          id = what,
          entry_id = rep$id,
          language = replication_engine(rep, meta$paper),
          type = rep$type %|na|% "step",
          object = preview_data_file(out_path),
          output_path = out_path,
          status = paste0("Using existing output: ", basename(out_path)),
          format = "data.frame",
          has_format = FALSE,
          meta = rep,
          source = "prep"
        ),
        class = "replication_result"
      ))
    }
    out_path <- prep_output_path(rep, run_ctx, meta = meta)
    if (
      !isTRUE(force) &&
        !is.null(out_path) &&
        file.exists(out_path) &&
        !isTRUE(step_declared_inputs_missing(rep, run_ctx, meta = meta))
    ) {
      return(structure(
        list(
          id = what,
          entry_id = rep$id,
          language = replication_engine(rep, meta$paper),
          type = rep$type %|na|% "step",
          object = preview_data_file(out_path),
          output_path = out_path,
          status = paste0("Using existing output: ", basename(out_path)),
          format = "data.frame",
          has_format = FALSE,
          meta = rep,
          source = "prep"
        ),
        class = "replication_result"
      ))
    }
    status_msg <- NULL
    prep_obj <- NULL
    out_path <- prep_output_path(rep, run_ctx, meta = meta)
    stale_path <- NULL
    if (isTRUE(force)) {
      stale_path <- stash_transform_output(out_path)
      declared_rels <- step_primary_declared_output_rels(rep)
      for (rel in declared_rels) {
        rel <- as.character(rel[[1]] %|na|% rel)
        dest <- tryCatch(
          resolve_study_file(rel, run_ctx, meta = meta, local_only = TRUE, step = rep),
          error = function(e) NULL
        )
        if (is.null(dest) || !nzchar(dest)) {
          next
        }
        if (grepl("[/\\\\]$", rel) || dir.exists(stale_path) || !grepl("\\.[^./\\\\]+$", rel)) {
          dir.create(dest, recursive = TRUE, showWarnings = FALSE)
        } else {
          dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
        }
      }
    }
    prep_ok <- FALSE
    on.exit({
      if (!isTRUE(prep_ok)) {
        drop_partial_transform_output(out_path)
      } else {
        drop_stashed_transform_output(stale_path)
      }
    }, add = TRUE)
    if (is_dataverse_replication(rep, meta$paper)) {
      run_dataverse_access_step(
        rep,
        study_root,
        meta = meta,
        force = isTRUE(force)
      )
      status_msg <- "Dataverse file fetch finished."
    } else if (is_stata_replication(rep, meta$paper)) {
      ensure_stata_available(rep)
      run_stata_replication(rep, run_ctx, meta = meta, install_deps = install_deps)
      status_msg <- "Stata pipeline step finished."
    } else if (is_python_replication(rep, meta$paper)) {
      ensure_python_available(rep)
      run_python_replication(rep, run_ctx, meta = meta, install_deps = install_deps)
      status_msg <- "Python pipeline step finished."
    } else {
      ensure_replication_dependencies(
        rep,
        paper_meta = meta$paper,
        install_missing = allow_dependency_install(install_deps)
      )
      prep_obj <- with_r_run_timeout(with_replicate_study_root(study_root, {
        env <- new.env(parent = globalenv())
        source_replication_scripts(rep, run_ctx, env, install_deps = install_deps, include_format = FALSE, meta = meta)
        fn <- get_analysis_function(env, what, rep$type %|na|% "step")
        data_paths <- replication_data_paths(rep)
        data <- if (length(data_paths) > 0L) {
          load_replication_data(data_paths, run_ctx, meta = meta)
        } else {
          NULL
        }
        bind_replication_data_objects(env, data, data_paths)
        retry_with_missing_package(
          call_analysis_function(fn, data),
          install_missing = allow_dependency_install(install_deps)
        )
      }))
      status_msg <- "Pipeline step finished."
    }
    out_path <- prep_output_path(rep, run_ctx, meta = meta)
    # Pure transform helpers may return an object instead of writing the yaml
    # sink. On success, replace declared .rds/.csv outputs atomically.
    persist_transform_output_atomic(prep_obj, out_path, force = isTRUE(force))
    prep_ok <- TRUE
    preview <- if (!is.null(out_path) && file.exists(out_path)) {
      preview_data_file(out_path)
    } else {
      list(id = what, note = "Prep step completed (no preview available).")
    }
    return(structure(
      list(
        id = what,
        entry_id = rep$id,
        language = replication_engine(rep, meta$paper),
        type = rep$type %|na|% "step",
        object = preview,
        output_path = out_path,
        status = status_msg,
        format = "data.frame",
        has_format = FALSE,
        meta = rep,
        source = "prep"
      ),
      class = "replication_result"
    ))
  }

  if (!isTRUE(skip_prep)) {
    steps <- normalize_study_steps(meta)
    if (length(steps) > 0L && !is_prep_entry(rep)) {
      ensure_study_ancestor_steps(
        meta,
        rep,
        ctx,
        doi = doi,
        install_deps = install_deps,
        repo = repo,
        folder = folder
      )
    } else {
      ensure_prep_dependencies(
        meta,
        rep,
        ctx,
        doi = doi,
        install_deps = install_deps
      )
    }
  }

  run_ctx <- step_code_context(rep, meta, ctx)

  if (is_stata_replication(rep, meta$paper)) {
    ensure_stata_available(rep)
    obj <- run_stata_replication(rep, run_ctx, meta = meta, install_deps = install_deps)
    return(structure(
      list(
        id = what,
        entry_id = rep$id,
        language = replication_engine(rep, meta$paper),
        type = rep$type,
        object = obj,
        format = infer_result_format(obj, rep$type),
        has_format = format_specified(rep, meta = meta),
        meta = rep,
        source = "stata"
      ),
      class = "replication_result"
    ))
  }

  if (is_python_replication(rep, meta$paper)) {
    ensure_python_available(rep)
    obj <- run_python_replication(rep, run_ctx, meta = meta, install_deps = install_deps)
    obj_type <- rep$type %|na|% "figure"
    return(structure(
      list(
        id = what,
        entry_id = rep$id,
        language = "python",
        type = obj_type,
        object = obj,
        format = infer_result_format(obj, obj_type),
        has_format = format_specified(rep, meta = meta),
        meta = rep,
        source = "python"
      ),
      class = "replication_result"
    ))
  }

  ensure_replication_dependencies(
    rep,
    paper_meta = meta$paper,
    install_missing = allow_dependency_install(install_deps)
  )

  data_paths <- replication_data_paths(rep)
  data <- load_replication_data(
    if (length(data_paths) > 0L) data_paths else NULL,
    run_ctx,
    meta = meta
  )

  study_root <- step_study_root(rep, meta, ctx)
  env <- new.env(parent = globalenv())
  result <- with_r_run_timeout(with_replicate_study_root(study_root, {
    source_replication_scripts(rep, run_ctx, env, install_deps = install_deps, include_format = FALSE, meta = meta)
    analysis_fn <- get_analysis_function(env, what, rep$type)
    bind_replication_data_objects(env, data, data_paths)
    retry_with_missing_package(
      call_analysis_function(analysis_fn, data),
      install_missing = allow_dependency_install(install_deps)
    )
  }))

  structure(
    list(
      id = what,
      entry_id = rep$id,
      language = replication_engine(rep, meta$paper),
      type = rep$type,
      object = result,
      format = infer_result_format(result, rep$type),
      has_format = format_specified(rep, meta = meta),
      meta = rep,
      source = "r"
    ),
    class = "replication_result"
  )
}

#' Get artifact URL or local path for a replication
#'
#' @param doi Character. DOI of the paper.
#' @param what Replication identifier.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name from \code{index.csv}.
#'
#' @return Character path or URL, or \code{NULL} if no artifact is registered.
#'
#' @examples
#' \dontrun{
#' get_artifact_path("10.1177/00491241211036161", "fig_1")
#' get_artifact_path("10.1017/S0003055403000534", "tab_1")
#' get_artifact_path("rep-template", "tab_1")
#' }
#'
#' @keywords internal
get_artifact_path <- function(doi, what, repo = NULL, folder = NULL, language = NULL) {
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  rep <- tryCatch(
    find_replication_entry(meta, what, language = NULL),
    error = function(e) NULL
  )
  if (!is.null(rep)) {
    # Inherited steps: Display sinks live under the parent study.
    ctx <- step_run_context(rep, meta, ctx)
  }

  if (is_package_replication(meta)) {
    pkg <- as.character(meta$paper$package[[1]])
    tryCatch(
      prepare_package_replication(pkg, meta, ctx),
      error = function(e) NULL
    )
    if (replication_package_usable(pkg)) {
      path <- tryCatch(
        call_replication_package(pkg, "artifact_file", what),
        error = function(e) NULL
      )
      if (!is.null(path) && nzchar(path) && file.exists(path)) {
        return(path)
      }
    }
    installed <- package_installed_artifact_path(what, pkg, meta = meta, ctx = ctx)
    if (!is.null(installed)) {
      return(installed)
    }
    rep <- tryCatch(
      find_replication_entry(meta, what, language = NULL),
      error = function(e) NULL
    )
    remotes <- package_artifact_remote_candidates(what, meta, ctx, rep = rep)
    if (length(remotes)) {
      return(remotes[[1]])
    }
    return(NULL)
  }

  if (is.null(rep)) {
    return(resolve_registry_artifact_path(what, ctx, rep = NULL, doi = doi))
  }
  for (rel in study_artifact_rel_candidates(rep)) {
    if (!is.null(ctx$local_root)) {
      local <- file.path(ctx$local_root, rel)
      if (file.exists(local)) {
        return(normalizePath(local, winslash = "/", mustWork = FALSE))
      }
    }
  }
  resolve_registry_artifact_path(rep$id, ctx, rep, doi = doi)
}

#' Resolve all declared displayable artifact paths for a replication
#'
#' Unlike [get_artifact_path()], which returns the first existing candidate,
#' this returns every declared \code{outputs:} display sink that exists on
#' disk (or a single fallback path when none of the declared sinks exist).
#' Used by Shiny Display to stack multi-panel figures.
#'
#' @inheritParams get_artifact_path
#' @return Character vector of local paths or URLs (may be length 0).
#' @keywords internal
get_artifact_paths <- function(doi, what, repo = NULL, folder = NULL, language = NULL) {
  toc_paths <- tryCatch(
    exhibit_toc_artifact_paths(
      doi,
      what,
      language = language,
      repo = repo,
      folder = folder
    ),
    error = function(e) character(0)
  )
  if (length(toc_paths)) {
    local_hits <- toc_paths[!grepl("^https?://", toc_paths, ignore.case = TRUE)]
    if (length(local_hits)) {
      return(unique(local_hits[nzchar(local_hits)]))
    }
  }
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  rep <- tryCatch(
    find_replication_entry(meta, what, language = NULL),
    error = function(e) NULL
  )
  if (!is.null(rep)) {
    ctx <- step_run_context(rep, meta, ctx)
  }

  declared <- if (!is.null(rep)) {
    study_declared_displayable_rels(rep)
  } else {
    character(0)
  }
  # Prefer declared outputs: only so type-based fallbacks (outputs/fig_2.png)
  # are not treated as extra panels when the yaml lists real panel names.
  rels <- if (length(declared)) {
    declared
  } else if (!is.null(rep)) {
    study_artifact_rel_candidates(rep)
  } else {
    character(0)
  }

  paths <- character(0)
  for (rel in rels) {
    found <- NULL
    if (!is.null(ctx$local_root)) {
      local <- file.path(ctx$local_root, rel)
      if (file.exists(local)) {
        found <- normalizePath(local, winslash = "/", mustWork = FALSE)
      }
    }
    if (is.null(found) && is_package_replication(meta)) {
      # Package-backed: only the primary installed path is reliable here.
      next
    }
    if (is.null(found) && !is.null(ctx$base_url) && nzchar(as.character(ctx$base_url))) {
      # Remote panels: include URL candidates so load_artifact_file_path can fetch.
      found <- registry_url(ctx$base_url, rel)
    }
    if (!is.null(found) && nzchar(found)) {
      paths <- c(paths, found)
    }
  }

  if (!length(paths)) {
    one <- get_artifact_path(doi, what, repo = repo, folder = folder, language = language)
    if (!is.null(one) && nzchar(as.character(one))) {
      paths <- as.character(one)
    }
  }
  unique(paths[nzchar(paths)])
}

#' Load every displayable panel for a replication
#'
#' Returns a single loaded artifact when there is one panel, or a character
#' vector / list of loaded panels when \code{outputs:} lists several
#' displayable sinks (png/html/svg/xlsx). Prep/transform steps use
#' [load_artifact()] (via [load_prep_step_display()]) so \code{.done}/
#' \code{.dta}/\code{.csv} sinks are summarized or previewed instead of falling
#' through to remote \code{outputs/<id>.html} HTTP 404s.
#'
#' @inheritParams load_artifact
#' @keywords internal
load_artifact_panels <- function(doi, what, repo = NULL, folder = NULL, language = NULL) {
  toc_loaded <- tryCatch(
    load_display_artifact_from_exhibit_toc(
      doi,
      what,
      language = language,
      repo = repo,
      folder = folder
    ),
    error = function(e) NULL
  )
  if (!is.null(toc_loaded) && !artifact_content_missing(toc_loaded)) {
    return(toc_loaded)
  }
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  rep <- tryCatch(
    find_replication_entry(meta, what, language = NULL),
    error = function(e) NULL
  )
  if (!is.null(rep) && is_prep_entry(rep)) {
    return(load_artifact(doi, what, repo = repo, folder = folder, language = language))
  }

  paths <- get_artifact_paths(doi, what, repo = repo, folder = folder, language = language)
  if (!length(paths)) {
    return(NULL)
  }
  loaded <- lapply(paths, load_artifact_file_path)
  loaded <- Filter(function(x) !artifact_content_missing(x), loaded)
  if (!length(loaded)) {
    return(NULL)
  }
  if (length(loaded) == 1L) {
    return(loaded[[1]])
  }
  if (all(vapply(loaded, function(x) is.character(x) && length(x) == 1L, logical(1)))) {
    return(vapply(loaded, as.character, character(1)))
  }
  loaded
}

#' Load a precomputed artifact for a replication
#'
#' @inheritParams render_replication
#' @return Artifact contents suitable for display, or \code{NULL}.
#'
#' @examples
#' \dontrun{
#' load_artifact("10.1177/00491241211036161", "fig_1")
#' load_artifact("10.1017/S0003055403000534", "tab_1")
#' load_artifact("10.1017/S0003055422000284", "tab_1")
#' load_artifact("rep-template", "tab_1")
#' }
#'
#' @keywords internal
load_artifact <- function(doi, what, repo = NULL, folder = NULL, language = NULL) {
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  rep <- tryCatch(
    find_replication_entry(meta, what, language = NULL),
    error = function(e) NULL
  )
  if (!is.null(rep)) {
    # Inherited steps: resolve Display against the parent study root/URL.
    ctx <- step_run_context(rep, meta, ctx)
  }

  if (is_package_replication(meta)) {
    pkg <- as.character(meta$paper$package[[1]])
    tryCatch(
      prepare_package_replication(pkg, meta, ctx),
      error = function(e) NULL
    )
    if (replication_package_usable(pkg)) {
      result <- tryCatch(
        call_replication_package(pkg, "load_artifact", what),
        error = function(e) NULL
      )
      if (!artifact_content_missing(result)) {
        return(result)
      }
    }
    path <- package_installed_artifact_path(what, pkg, meta = meta, ctx = ctx)
    if (!is.null(path)) {
      loaded <- load_artifact_file_path(path)
      if (!artifact_content_missing(loaded)) {
        return(loaded)
      }
    }
    rep <- tryCatch(
      find_replication_entry(meta, what, language = NULL),
      error = function(e) NULL
    )
    for (url in package_artifact_remote_candidates(what, meta, ctx, rep = rep)) {
      loaded <- load_artifact_file_path(url)
      if (!artifact_content_missing(loaded)) {
        return(loaded)
      }
    }
    return(NULL)
  }

  if (!is.null(rep) && is_prep_entry(rep)) {
    prep_display <- load_prep_step_display(meta, ctx, rep)
    if (!artifact_content_missing(prep_display)) {
      return(resolve_prep_display_object(prep_display))
    }
  }

  path <- get_artifact_path(doi, what, repo = repo, folder = folder, language = language)
  if (!is.null(path)) {
    loaded <- load_artifact_file_path(path)
    if (!artifact_content_missing(loaded)) {
      return(loaded)
    }
  }
  if (!is.null(rep)) {
    for (rel in study_artifact_rel_candidates(rep)) {
      candidate <- NULL
      if (!is.null(ctx$local_root)) {
        local <- file.path(ctx$local_root, rel)
        if (file.exists(local)) {
          candidate <- local
        }
      }
      if (is.null(candidate)) {
        candidate <- registry_url(ctx$base_url, rel)
      }
      loaded <- load_artifact_file_path(candidate)
      if (!artifact_content_missing(loaded)) {
        return(loaded)
      }
    }
  }
  NULL
}

#' Human-readable list of artifact URLs/paths tried for a replication
#'
#' @inheritParams get_artifact_path
#' @keywords internal
artifact_lookup_candidates <- function(doi, what, repo = NULL, folder = NULL, language = NULL) {
  toc_paths <- tryCatch(
    exhibit_toc_artifact_paths(
      doi,
      what,
      language = language,
      repo = repo,
      folder = folder
    ),
    error = function(e) character(0)
  )
  if (length(toc_paths)) {
    local_hits <- toc_paths[!grepl("^https?://", toc_paths, ignore.case = TRUE)]
    if (length(local_hits)) {
      return(unique(local_hits[nzchar(local_hits)]))
    }
  }
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)

  if (is_package_replication(meta)) {
    pkg <- as.character(meta$paper$package[[1]])
    paths <- character(0)
    tryCatch(
      prepare_package_replication(pkg, meta, ctx),
      error = function(e) NULL
    )
    if (replication_package_usable(pkg)) {
      path <- tryCatch(
        call_replication_package(pkg, "artifact_file", what),
        error = function(e) NULL
      )
      if (!is.null(path) && nzchar(path)) {
        paths <- c(paths, path)
      }
    }
    installed <- package_installed_artifact_path(what, pkg, meta = meta, ctx = ctx)
    if (!is.null(installed)) {
      paths <- c(paths, installed)
    }
    rep <- tryCatch(
      find_replication_entry(meta, what, language = NULL),
      error = function(e) NULL
    )
    paths <- c(paths, package_artifact_remote_candidates(what, meta, ctx, rep = rep))
    return(unique(paths[nzchar(paths)]))
  }

  rep <- tryCatch(
    find_replication_entry(meta, what, language = NULL),
    error = function(e) NULL
  )
  if (is.null(rep)) {
    return(character(0))
  }
  # Inherited steps: probe parent local_root / base_url (same as Run/Code).
  ctx <- step_run_context(rep, meta, ctx)
  paths <- character(0)
  for (rel in study_artifact_rel_candidates(rep)) {
    if (!is.null(ctx$local_root)) {
      local <- file.path(ctx$local_root, rel)
      if (file.exists(local)) {
        paths <- c(paths, normalizePath(local, winslash = "/", mustWork = FALSE))
      }
    }
    if (!is.null(ctx$base_url) && nzchar(as.character(ctx$base_url))) {
      paths <- c(paths, registry_url(ctx$base_url, rel))
    }
  }
  unique(paths[nzchar(paths)])
}

#' @keywords internal
read_artifact_file <- function(path, ext) {
  switch(
    ext,
    html = normalize_html_table(paste(readLines(path, warn = FALSE), collapse = "\n")),
    png = path,
    pdf = path,
    svg = path,
    # File-backed Excel tables (e.g. Hahn tab_1/tab_2): keep the path so Shiny
    # can preview via readxl instead of treating the workbook as text.
    xlsx = path,
    xlsm = path,
    xls = path,
    rds = preview_data_file(path),
    csv = preview_data_file(path),
    dta = preview_data_file(path),
    paste(readLines(path, warn = FALSE), collapse = "\n")
  )
}

#' Save a replication result as an artifact file
#'
#' @param result A replication result envelope from \code{render_replication()}.
#' @param output_dir Directory in which to write the artifact.
#' @param doi Optional DOI; required to apply a registered \code{format_*} step.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name.
#' @param install_deps Logical; passed to \code{format_for_display()}.
#'
#' @importFrom grDevices dev.off png
#'
#' @return Invisibly the output file path.
#'
#' @examples
#' \dontrun{
#' tmp <- tempfile()
#' dir.create(tmp)
#' result <- structure(
#'   list(
#'     id = "tab_1",
#'     type = "table",
#'     object = data.frame(x = 1:2, y = 3:4),
#'     format = "data.frame",
#'     meta = list(id = "tab_1")
#'   ),
#'   class = "replication_result"
#' )
#' save_artifact(result, tmp)
#' }
#'
#' @keywords internal
save_artifact <- function(
  result,
  output_dir,
  doi = NULL,
  repo = NULL,
  folder = NULL,
  install_deps = FALSE
) {
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }

  rep <- result$meta %|na|% list()
  object <- replication_object(result)
  format_type <- infer_result_format(object, result$type %|na|% rep$type %|na|% "unknown")

  study_meta <- NULL
  if (!is.null(doi) && nzchar(as.character(doi))) {
    study_meta <- tryCatch(
      get_replication_meta(doi, repo = repo, folder = folder),
      error = function(e) NULL
    )
  }

  if (format_specified(rep, meta = study_meta)) {
    if (is.null(doi) || !nzchar(doi)) {
      stop("doi is required to save display artifacts when format is specified.", call. = FALSE)
    }
    object <- format_for_display(
      object,
      doi,
      result$id,
      install_deps = install_deps,
      repo = repo,
      folder = folder
    )
    format_type <- infer_result_format(object, result$type %|na|% rep$type %|na|% "unknown")
  }

  natural_ext <- switch(
    format_type,
    ggplot = "png",
    html = "html",
    `data.frame` = "html",
    plot = "png",
    png = "png",
    # "stata_output" always writes the do-file's own output file byte-for-byte
    # (see the file.copy() branch below) - a raw .smcl batch log only when the
    # step has no declared outputs: path (see stata_output_path()'s fallback),
    # but equally often a real .xlsx/.csv/.dta the do-file already wrote (e.g.
    # tab_1/tab_2 do their own `copy ... outputs/*.xlsx`). Since the copy is
    # extension-agnostic, the "natural" extension IS whatever the resolved
    # output file already is, not a hardcoded "smcl" - onboarding_notes/
    # openicpsr-aer-239169.md "tab_1/tab_2 stata_output extension mismatch".
    stata_output = if (inherits(object, "stata_replication_result")) {
      path <- object$output_path %|na|% object$smcl_path
      ext <- if (!is.null(path)) stata_output_extension(path) else ""
      if (nzchar(ext)) ext else "smcl"
    } else {
      "smcl"
    },
    "rds"
  )

  # Single source of truth for the artifact location: study_artifact_rel_path()
  # (first displayable outputs: path in replication.yml, or the type-based
  # default). Builds write exactly where lookup reads. The filename and
  # extension come from that rule; a mismatch with what the result actually
  # serializes to is a study configuration error and is reported here rather
  # than silently written to a path lookup will never check.
  rel <- study_artifact_rel_path(rep)
  declared_ext <- tolower(tools::file_ext(rel))
  if (nzchar(declared_ext) && !identical(declared_ext, natural_ext)) {
    stop(
      "outputs: for ", result$id, " declares a .", declared_ext,
      " file but the result serializes as .", natural_ext,
      ". Fix the outputs: extension in replication.yml.",
      call. = FALSE
    )
  }
  ext <- if (nzchar(declared_ext)) declared_ext else natural_ext
  out_path <- file.path(output_dir, basename(rel))

  if (format_type == "ggplot") {
    if (!requireNamespace("ggplot2", quietly = TRUE)) {
      stop("Saving ggplot artifacts requires the 'ggplot2' package.")
    }
    ggplot2::ggsave(out_path, plot = object, width = 8, height = 6, dpi = 150)
  } else if (format_type == "html") {
    html <- if (inherits(object, "html")) {
      as.character(object)
    } else {
      as.character(object)
    }
    html <- normalize_html_table(html)
    writeLines(html, out_path, useBytes = TRUE)
  } else if (format_type == "data.frame") {
    if (!is.data.frame(object) && !is.matrix(object)) {
      stop(
        "Cannot save ", result$id, " as a table artifact: expected a data frame, got ",
        paste(class(object), collapse = "/"),
        call. = FALSE
      )
    }
    html <- paste0(
      "<table class=\"table table-striped table-bordered\">",
      .df_to_html(object),
      "</table>"
    )
    writeLines(html, out_path, useBytes = TRUE)
  } else if (format_type == "stata_output" && inherits(object, "stata_replication_result")) {
    src <- object$output_path %|na|% object$smcl_path
    if (is.null(src) || !nzchar(as.character(src[[1]] %|na|% ""))) {
      stop("stata_output result has no output_path to save.", call. = FALSE)
    }
    src_n <- normalizePath(src, winslash = "/", mustWork = FALSE)
    dest_n <- normalizePath(out_path, winslash = "/", mustWork = FALSE)
    # Steps that already wrote the declared sink (e.g. tab_1 staging into
    # outputs/*.xlsx) must not file.copy(src, src).
    if (!identical(tolower(src_n), tolower(dest_n))) {
      if (!isTRUE(file.copy(src, out_path, overwrite = TRUE))) {
        stop("Failed to copy Stata artifact from ", src, " to ", out_path, call. = FALSE)
      }
    }
  } else if (format_type == "png" && is.character(object) && length(object) == 1L && file.exists(object)) {
    src <- normalizePath(object, winslash = "/", mustWork = FALSE)
    dest <- normalizePath(out_path, winslash = "/", mustWork = FALSE)
    if (!identical(src, dest)) {
      file.copy(object, out_path, overwrite = TRUE)
    }
  } else if (format_type == "plot" && !is.null(object)) {
    png(out_path, width = 800, height = 600)
    on.exit(dev.off(), add = TRUE)
    print(object)
  } else {
    saveRDS(object, out_path)
  }

  invisible(out_path)
}

#' Move a declared transform sink aside before a forced recompute
#' @keywords internal
stash_transform_output <- function(path) {
  if (is.null(path) || !nzchar(as.character(path[[1]] %|na|% ""))) {
    return(NULL)
  }
  path <- as.character(path[[1]])
  if (!file.exists(path) && !dir.exists(path)) {
    return(NULL)
  }
  stale <- paste0(sub("[/\\\\]+$", "", path), ".stale-", Sys.getpid())
  if (file.exists(stale) || dir.exists(stale)) {
    unlink(stale, recursive = TRUE, force = TRUE)
  }
  ok <- tryCatch(file.rename(path, stale), error = function(e) FALSE)
  if (!isTRUE(ok)) {
    stop("Could not move stale transform output aside: ", path, call. = FALSE)
  }
  stale
}

#' Drop a partial transform sink after a failed recompute
#' @keywords internal
drop_partial_transform_output <- function(path) {
  if (is.null(path) || !nzchar(as.character(path[[1]] %|na|% ""))) {
    return(invisible(NULL))
  }
  path <- as.character(path[[1]])
  if (file.exists(path) || dir.exists(path)) {
    unlink(path, recursive = TRUE, force = TRUE)
  }
  invisible(NULL)
}

#' Remove a stashed transform sink after a successful recompute
#' @keywords internal
drop_stashed_transform_output <- function(stale) {
  if (is.null(stale) || !nzchar(as.character(stale[[1]] %|na|% ""))) {
    return(invisible(NULL))
  }
  unlink(stale, recursive = TRUE, force = TRUE)
  invisible(NULL)
}

#' Write declared .rds/.csv transform outputs atomically
#' @keywords internal
persist_transform_output_atomic <- function(prep_obj, out_path, force = FALSE) {
  if (is.null(out_path) || !nzchar(as.character(out_path[[1]] %|na|% "")) || is.null(prep_obj)) {
    return(invisible(NULL))
  }
  out_path <- as.character(out_path[[1]])
  if (file.exists(out_path) && !isTRUE(force)) {
    return(invisible(out_path))
  }
  ext <- tolower(tools::file_ext(out_path))
  if (!ext %in% c("rds", "csv")) {
    return(invisible(NULL))
  }
  if (identical(ext, "csv") && !(is.data.frame(prep_obj) || is.matrix(prep_obj))) {
    return(invisible(NULL))
  }
  dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(out_path, ".tmp-", Sys.getpid())
  on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
  if (identical(ext, "rds")) {
    saveRDS(prep_obj, tmp)
  } else {
    utils::write.csv(prep_obj, tmp, row.names = FALSE)
  }
  if (file.exists(out_path)) {
    unlink(out_path)
  }
  ok <- tryCatch(file.rename(tmp, out_path), error = function(e) FALSE)
  if (!isTRUE(ok)) {
    file.copy(tmp, out_path, overwrite = TRUE)
    unlink(tmp)
  }
  invisible(out_path)
}

#' @keywords internal
.df_to_html <- function(df) {
  headers <- paste0("<th>", colnames(df), "</th>", collapse = "")
  rows <- apply(df, 1, function(row) {
    paste0("<tr>", paste0("<td>", row, "</td>", collapse = ""), "</tr>")
  })
  paste0("<thead><tr>", headers, "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody>")
}

