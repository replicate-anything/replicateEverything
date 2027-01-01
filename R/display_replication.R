#' Whether display content is missing or empty
#'
#' Used by Shiny and other UIs to decide whether to fall back to a live run.
#'
#' @param x Artifact or display value.
#' @return Logical scalar.
#' @keywords internal
artifact_display_missing <- function(x) {
  artifact_content_missing(x)
}

#' Resolve a replication result envelope to a display-ready value
#'
#' Accepts a precomputed artifact, a \code{render_for_display()} result, or a
#' raw analysis object. Applies \code{format_for_display()} when needed.
#'
#' @param doi Character. DOI of the paper.
#' @param what Replication identifier.
#' @param result Artifact HTML/path, replication result list, or analysis object.
#' @param install_deps Logical. Passed to \code{format_for_display()}.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name.
#' @param passive When \code{TRUE}, never call study formatters or source study
#'   scripts. Artifact Display uses this path.
#' @return Display-ready value (HTML string, ggplot, path, etc.) or an error.
#' @keywords internal
resolve_display_value <- function(
  doi,
  what,
  result,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL,
  passive = FALSE
) {
  if (inherits(result, "error")) {
    return(result)
  }
  # data.frames/tibbles are lists; guard so $field does not warn on tibbles
  if (is.list(result) && !is.data.frame(result) && !is.null(result$display)) {
    disp <- result$display
    if (is.character(disp) && length(disp) == 1L && grepl("<", disp, fixed = TRUE)) {
      disp <- highlight_display_coef_deviations(
        disp, doi, what, repo = repo, folder = folder
      )
      return(sanitize_display_html(disp))
    }
    return(disp)
  }
  # A saved figure or table file is the display. Do not call format_*.
  if (is.character(result) && length(result) >= 1L) {
    if (length(result) == 1L && nzchar(result) && file.exists(result)) {
      return(result)
    }
    if (length(result) > 1L && all(nzchar(result)) && all(file.exists(result))) {
      return(result)
    }
  }
  if (
    is.character(result) &&
      length(result) == 1L &&
      grepl("<table|<html|<!DOCTYPE|<pre", result, ignore.case = TRUE)
  ) {
    result <- highlight_display_coef_deviations(
      result, doi, what, repo = repo, folder = folder
    )
    return(sanitize_display_html(result))
  }

  analysis <- if (is.list(result) && !is.data.frame(result) && !is.null(result$object)) {
    replication_object(result)
  } else {
    result
  }
  if (artifact_display_missing(analysis)) {
    return(NULL)
  }

  if (isTRUE(passive)) {
    # Tables and figures fail closed here: a raw analysis object is not the
    # saved display. Prep steps are different. Their saved Display is the
    # already-loaded preview (data-frame head, or a prep note).
    prep_preview <- passive_prep_display_value(
      doi,
      what,
      analysis,
      language = language,
      repo = repo,
      folder = folder
    )
    if (!is.null(prep_preview)) {
      return(prep_preview)
    }
    return(NULL)
  }

  formatted <- tryCatch(
    format_for_display(
      analysis,
      doi,
      what,
      language = language,
      install_deps = install_deps,
      repo = repo,
      folder = folder
    ),
    error = function(e) e
  )
  if (
    is.character(formatted) &&
      length(formatted) == 1L &&
      grepl("<table|<html|<!DOCTYPE|<pre", formatted, ignore.case = TRUE)
  ) {
    formatted <- highlight_display_coef_deviations(
      formatted, doi, what, repo = repo, folder = folder
    )
  }
  formatted
}

#' Load or run a replication for display
#'
#' Centralizes artifact-vs-live logic for Shiny and other front ends.
#'
#' @param doi Character. DOI of the paper.
#' @param what Replication identifier.
#' @param prefer Character. \code{"artifact"} tries the precomputed file first;
#'   \code{"live"} runs the replication; \code{"auto"} is an alias for
#'   \code{"artifact"} with \code{fallback_live = TRUE}.
#' @param fallback_live When \code{TRUE} and the artifact is missing, run live.
#' @param install_deps Logical. Passed to live rendering.
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name.
#' @return A list with \code{ok}, \code{value}, \code{source} (\code{"artifact"}
#'   or \code{"live"}), and optional \code{error} or \code{missing}.
#' @keywords internal
load_replication_for_display <- function(
  doi,
  what,
  language = NULL,
  prefer = c("auto", "artifact", "live"),
  fallback_live = TRUE,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  prefer <- match.arg(prefer)
  if (identical(prefer, "auto")) {
    prefer <- "artifact"
  }

  if (identical(prefer, "live")) {
    return(run_live_display(
      doi, what,
      language = language,
      install_deps = install_deps,
      repo = repo,
      folder = folder
    ))
  }

  artifact <- tryCatch(
    load_artifact_panels(doi, what, repo = repo, folder = folder, language = language),
    error = function(e) e
  )
  if (inherits(artifact, "error")) {
    return(list(ok = FALSE, error = artifact, source = "artifact"))
  }
  if (!artifact_display_missing(artifact)) {
    return(list(
      ok = TRUE,
      value = artifact,
      source = "artifact",
      raw = artifact
    ))
  }

  if (isTRUE(fallback_live)) {
    return(run_live_display(
      doi, what,
      language = language,
      install_deps = install_deps,
      repo = repo,
      folder = folder
    ))
  }

  list(ok = FALSE, missing = TRUE, source = "artifact")
}

#' Live Run for Shiny / prefer=live: leaf-only (given = parents)
#'
#' Same semantics as [run_replication()] with \code{given = "parents"},
#' \code{force = TRUE}, and formatting applied for display. Does **not** call
#' [ensure_study_ancestor_steps()]; missing parent sinks fail clearly.
#'
#' @keywords internal
run_live_display <- function(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  if (exists("shiny_live_run_enabled", mode = "function") &&
      !isTRUE(shiny_live_run_enabled())) {
    err <- simpleError("Live Run is disabled in this deployment.")
    return(list(ok = FALSE, error = err, source = "live", message = conditionMessage(err)))
  }
  if (isTRUE(r_live_child_enabled())) {
    child <- tryCatch(
      run_live_display_in_child(
        doi,
        what,
        language = language,
        install_deps = install_deps,
        repo = repo,
        folder = folder
      ),
      error = function(e) e
    )
    if (inherits(child, "error")) {
      return(list(ok = FALSE, error = child, source = "live"))
    }
    if (!is.null(child)) {
      return(child)
    }
  }
  result <- tryCatch(
    with_r_run_timeout(
      render_live_replication_for_display(
        doi,
        what,
        language = language,
        install_deps = install_deps,
        repo = repo,
        folder = folder
      )
    ),
    error = function(e) e
  )
  if (inherits(result, "error")) {
    return(list(ok = FALSE, error = result, source = "live"))
  }
  value <- resolve_display_value(
    doi,
    what,
    result,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder
  )
  if (inherits(value, "error")) {
    return(list(ok = FALSE, error = value, source = "live"))
  }
  if (artifact_display_missing(value)) {
    return(list(ok = FALSE, missing = TRUE, source = "live"))
  }
  list(ok = TRUE, value = value, source = "live", raw = result)
}

#' Render one Live Run via prepare/execute (given = parents)
#'
#' Studies use [prepare_study_run()] + [execute_study_plan()] so parent
#' readiness is asserted and ancestors are not rebuilt.
#'
#' @keywords internal
render_live_replication_for_display <- function(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  if (exists("shiny_live_run_enabled", mode = "function") &&
      isTRUE(getOption("replicate_shiny.hosted", FALSE)) &&
      !isTRUE(shiny_live_run_enabled())) {
    stop("Live Run is disabled in this deployment.", call. = FALSE)
  }
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  stop_if_step_blocked(meta, what)

  prepared <- prepare_study_run(
    doi,
    what,
    given = "parents",
    format = TRUE,
    force = TRUE,
    repo = repo,
    folder = folder
  )
  executed <- execute_study_plan(
    prepared$plan,
    doi,
    meta = prepared$meta,
    ctx = prepared$ctx,
    language = language,
    install_deps = install_deps,
    force = TRUE,
    format = TRUE,
    repo = repo,
    folder = folder
  )
  result <- executed$result
  display <- format_for_display(
    replication_object(result),
    doi,
    what,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder
  )
  result$display <- display
  result$display_format <- infer_result_format(display, result$type)
  result
}

#' Saved Display value for a prep step, without calling study formatters
#'
#' Artifact Display is passive for tables and figures. Prep steps store a
#' data preview or a short note, and that preview is the Display.
#'
#' @keywords internal
passive_prep_display_value <- function(
  doi,
  what,
  analysis,
  language = NULL,
  repo = NULL,
  folder = NULL
) {
  meta <- tryCatch(
    get_replication_meta(doi, repo = repo, folder = folder),
    error = function(e) NULL
  )
  if (is.null(meta)) {
    return(NULL)
  }
  rep <- tryCatch(
    find_replication_entry(meta, what, language = language),
    error = function(e) NULL
  )
  if (is.null(rep) && !is.null(language)) {
    rep <- tryCatch(
      find_replication_entry(meta, what, language = NULL),
      error = function(e) NULL
    )
  }
  if (is.null(rep) || !isTRUE(is_prep_entry(rep))) {
    return(NULL)
  }
  if (is.data.frame(analysis) || inherits(analysis, "prep_output_preview")) {
    return(analysis)
  }
  NULL
}

#' Resolve display output for an already-selected result
#'
#' @inheritParams resolve_display_value
#' @param source Character. \code{"artifact"} or \code{"live"}.
#' @return A list with \code{ok}, \code{value}, and optional \code{error} or
#'   \code{missing}.
#' @keywords internal
resolve_replication_display <- function(
  doi,
  what,
  result,
  language = NULL,
  source = c("artifact", "live"),
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  source <- match.arg(source)
  if (inherits(result, "error")) {
    return(list(ok = FALSE, error = result))
  }
  if (artifact_display_missing(result)) {
    return(list(ok = FALSE, missing = TRUE))
  }
  value <- resolve_display_value(
    doi,
    what,
    result,
    language = language,
    install_deps = identical(source, "live"),
    repo = repo,
    folder = folder,
    passive = identical(source, "artifact")
  )
  if (inherits(value, "error")) {
    return(list(ok = FALSE, error = value))
  }
  if (artifact_display_missing(value)) {
    return(list(ok = FALSE, missing = TRUE))
  }
  list(ok = TRUE, value = value)
}
