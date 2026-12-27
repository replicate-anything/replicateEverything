#' Execute a planned study run (ordered steps, memoized within session)
#'
#' The **target** step always runs live. When \code{force = FALSE}, non-target
#' upstream steps whose declared \code{outputs/} already exist are skipped
#' (message: "Using existing output for step"). [run_replication()] defaults to
#' \code{force = TRUE} so a Run recomputes; Display uses [load_artifact()].
#'
#' @param plan Output of [plan_study_run()].
#' @param doi Study DOI or local path.
#' @param meta Parsed replication metadata.
#' @param ctx Paper context.
#' @param language Optional engine for display steps.
#' @param install_deps Passed to [render_replication()].
#' @param force Re-run upstream steps even when outputs exist. The target always
#'   re-runs regardless of this flag.
#' @param format Whether to include format child in plan (already applied in plan).
#' @param repo Optional registry repo slug.
#' @param folder Optional registry folder.
#' @return List with final step result and named intermediate results.
#' @keywords internal
execute_study_plan <- function(
  plan,
  doi,
  meta,
  ctx,
  language = NULL,
  install_deps = FALSE,
  force = FALSE,
  format = FALSE,
  repo = NULL,
  folder = NULL
) {
  steps <- normalize_study_steps(meta)
  graph <- study_step_graph(steps)
  step_by_id <- setNames(steps, vapply(steps, function(x) as.character(x$id), character(1)))
  results <- list()
  executed <- character(0)
  run_engines <- study_engines_for_plan(meta, plan)
  target_id <- plan$target_id

  memo <- getOption("replicateEverything.study_run_memo", NULL)
  for (step_id in plan$step_ids) {
    if (step_id %in% executed) {
      next
    }
    if (is.environment(memo) && exists(step_id, envir = memo, inherits = FALSE)) {
      results[[step_id]] <- get(step_id, envir = memo, inherits = FALSE)
      executed <- c(executed, step_id)
      next
    }
    step <- step_by_id[[step_id]]
    if (is.null(step)) {
      stop("Step '", step_id, "' missing from study metadata.", call. = FALSE)
    }
    is_format <- identical(as.character(step$type), "format")
    is_target <- identical(step_id, target_id)
    # Display artifacts live under outputs/; reuse those only for upstream
    # steps. The requested target always recomputes (Run != Display).
    if (
      !isTRUE(force) &&
        !is_format &&
        !is_target &&
        step_outputs_ready(step, ctx, meta = meta)
    ) {
      message("Using existing output for step: ", step_id)
      results[[step_id]] <- list(status = "cached", id = step_id)
      executed <- c(executed, step_id)
      next
    }
    # Path-box language applies to the target (and its format child). Upstream
    # steps use their own engine default -- never force e.g. language=stata onto
    # an R-only parent such as cost_curve_data_r.
    lang <- if (is_target || is_format) language else NULL
    message("Running step: ", step_id)
    step_force <- isTRUE(force) || is_target
    result <- render_replication_step(
      doi,
      step_id,
      meta = meta,
      ctx = ctx,
      language = lang,
      install_deps = install_deps,
      repo = repo,
      folder = folder,
      skip_prep = TRUE,
      force = step_force,
      engines = run_engines
    )
    results[[step_id]] <- result
    executed <- c(executed, step_id)
    if (is.environment(memo)) {
      assign(step_id, result, envir = memo)
    }
  }

  result <- results[[target_id]]
  if (is.null(result) || (is.list(result) && identical(result$status, "cached"))) {
    message("Running step: ", target_id)
    result <- render_replication_step(
      doi,
      target_id,
      meta = meta,
      ctx = ctx,
      language = language,
      install_deps = install_deps,
      repo = repo,
      folder = folder,
      skip_prep = TRUE,
      force = TRUE,
      engines = run_engines
    )
    results[[target_id]] <- result
  }

  list(
    target_id = target_id,
    result = result,
    steps = results
  )
}

#' Render one step without legacy prep dependency runner
#' @keywords internal
render_replication_step <- function(
  doi,
  what,
  meta = NULL,
  ctx = NULL,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL,
  skip_prep = FALSE,
  force = FALSE,
  engines = NULL
) {
  if (is.null(meta)) {
    meta <- get_replication_meta(doi, repo = repo, folder = folder)
  }
  if (is.null(ctx)) {
    ctx <- paper_context(doi, repo = repo, folder = folder)
  }
  render_replication(
    doi,
    what,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder,
    skip_prep = skip_prep,
    force = force,
    meta = meta,
    ctx = ctx,
    engines = engines
  )
}

#' Prepare and validate a study run plan
#' @keywords internal
prepare_study_run <- function(
  doi,
  what,
  given = "parents",
  format = FALSE,
  force = FALSE,
  repo = NULL,
  folder = NULL
) {
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  # Materialize yaml-declared remote roots (dataverse.files / data_files:)
  # before DAG readiness checks -- location wiring, not a step.
  study_root <- tryCatch(
    ensure_study_folder_local(meta, ctx),
    error = function(e) ctx$local_root
  )
  if (!is.null(study_root) && dir.exists(study_root)) {
    meta <- complete_folder_study_meta(meta, study_root)
    ctx$local_root <- study_root
    recorded_sha <- study_cache_recorded_sha(study_root)
    if (!is.na(recorded_sha) && nzchar(recorded_sha)) {
      ctx$resolved_sha <- recorded_sha
      if (isTRUE(getOption("replicate_shiny.hosted", FALSE))) {
        options(replicateEverything.hosted_resolved_sha = recorded_sha)
      }
    }
    materialized_ok <- tryCatch(
      {
        materialize_declared_data(meta, study_root = study_root, ctx = ctx)
        TRUE
      },
      error = function(e) {
        # Defer hard failure to ensure_study_data_files / the step that needs
        # the file; still surface the message for diagnosis.
        message(conditionMessage(e))
        FALSE
      }
    )
    missing_inputs <- missing_declared_data_paths(meta, study_root)
    if (length(missing_inputs) > 0L && identical(normalize_given_argument(given), "parents")) {
      stop(
        "Declared remote inputs are missing after materialize",
        if (!isTRUE(materialized_ok)) " (fetch failed)" else "",
        ": ",
        paste(utils::head(missing_inputs, 8L), collapse = ", "),
        if (length(missing_inputs) > 8L) ", ..." else "",
        ". A tracked parent sink is not enough for Live Run on empty inputs. ",
        "Restore dataverse.files / data_files, or re-run the producer step ",
        "(for example deposit) with given = \"nothing\".",
        call. = FALSE
      )
    }
  }
  steps <- normalize_study_steps(meta)
  graph <- study_step_graph(steps)
  validate_study_step_graph(graph)
  plan <- plan_study_run(what, given, format, graph)

  given_norm <- normalize_given_argument(given)
  if (identical(given_norm, "parents")) {
    assert_parents_ready(what, graph, ctx, meta, force = force)
  } else if (length(given_norm) > 0L && !identical(given_norm, "nothing")) {
    assert_given_outputs_ready(plan$given_ids, graph, ctx, meta, force = force)
  }

  list(meta = meta, ctx = ctx, graph = graph, plan = plan)
}
