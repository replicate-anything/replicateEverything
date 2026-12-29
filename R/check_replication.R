#' Validate a study replication repository
#'
#' Runs a transparent checklist: study layout, `replication.yml`, code and data
#' paths, resolvable code file links (`source()` / Stata `do`), printed-code
#' runs from the study root, baked display outputs, optional `tests/testthat/`,
#' substantive (published-value) checks under `tests/substantive/`, and
#' (optionally) live execution of every table and figure.
#'
#' @param location Local study path, GitHub address, or installed package path.
#'   Defaults to the current working directory when it contains
#'   `replication.yml` or `inst/replication.yml`. \code{"local"} and \code{"here"} are
#'   synonyms for that cwd study -- the `location` analog of
#'   `doi = "local"` / `"here"` used by [list_replications()],
#'   [run_replication()], and [get_code()]; no registry lookup is required.
#' @param full_replication If `TRUE`, also run every table and figure via
#'   [run_replication()] and require success.
#' @param registry_root Optional path to the registry checkout (folder studies
#'   in a monorepo). Defaults to
#'   `getOption("replicateEverything.registry_root")`.
#' @return A list with `ok` (logical), `checks` (data frame), and `study_path`
#'   and `study_path`. Prefer the public [check_and_bake_study()] entry point.
#' @keywords internal
check_replication <- function(
  location = ".",
  full_replication = FALSE,
  registry_root = NULL
) {
  root <- tryCatch(
    resolve_study_root(location),
    error = function(e) NULL
  )
  if (!is.null(root)) {
    detect_study_kind_from_root(root)
    return(check_folder_replication(
      root,
      full_replication = full_replication,
      registry_root = registry_root
    ))
  }
  check_folder_replication(
    location,
    full_replication = full_replication,
    registry_root = registry_root
  )
}
