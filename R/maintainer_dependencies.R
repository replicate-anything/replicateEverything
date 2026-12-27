#' Enable maintainer-only dependency installation for a code block
#'
#' Sets \code{replicateEverything.install_dependencies} and
#' \code{replicateEverything.install_stata_deps} to \code{TRUE}, then restores
#' previous values on exit.
#'
#' @param code Expression to evaluate.
#' @return Value of \code{code}.
#' @keywords internal
with_maintainer_install_opts <- function(code) {
  old <- options(
    replicateEverything.install_dependencies = TRUE,
    replicateEverything.install_stata_deps = TRUE
  )
  on.exit(
    options(
      replicateEverything.install_dependencies = old[[
        "replicateEverything.install_dependencies"
      ]],
      replicateEverything.install_stata_deps = old[[
        "replicateEverything.install_stata_deps"
      ]]
    ),
    add = TRUE
  )
  force(code)
}

#' Engines that [install_dependencies()] currently installs
#' @keywords internal
install_dependency_engines <- function() {
  c("r", "python", "stata")
}

#' Engine names accepted by the [install_dependencies()] filter
#'
#' Includes \code{"julia"} so a requested Julia install can be skipped with a
#' message rather than treated as an unknown name.
#' @keywords internal
accepted_install_dependency_engines <- function() {
  c(install_dependency_engines(), "julia")
}

#' Normalize the [install_dependencies()] engine filter
#'
#' \code{NULL}, empty input, and \code{"all"} mean every engine this installer
#' currently handles (\code{r}, \code{python}, \code{stata}). Tokens are
#' case-insensitive. A single string or a character vector is allowed.
#' Unknown names error.
#'
#' @param engines Character vector, \code{"all"}, or \code{NULL}.
#' @return Character vector of accepted engine names.
#' @keywords internal
normalize_install_dependency_engines <- function(engines = NULL) {
  all_engines <- install_dependency_engines()
  accepted <- accepted_install_dependency_engines()
  if (is.null(engines) || length(engines) == 0L) {
    return(all_engines)
  }
  toks <- unique(tolower(trimws(as.character(engines))))
  toks <- toks[!is.na(toks) & nzchar(toks)]
  if (length(toks) == 0L) {
    return(all_engines)
  }
  if ("all" %in% toks) {
    extra <- setdiff(toks, "all")
    if (length(extra) > 0L) {
      stop(
        "install_dependencies() engines = \"all\" cannot be combined with other engines (",
        paste(extra, collapse = ", "),
        ").",
        call. = FALSE
      )
    }
    return(all_engines)
  }
  invalid <- setdiff(toks, accepted)
  if (length(invalid) > 0L) {
    stop(
      "Unknown engine(s) for install_dependencies(): ",
      paste(invalid, collapse = ", "),
      ". Use \"r\", \"python\", \"stata\", \"julia\", or \"all\".",
      call. = FALSE
    )
  }
  toks
}

#' Message when a requested engine has no installer yet
#' @keywords internal
note_unsupported_install_engines <- function(engines) {
  if ("julia" %in% engines) {
    message(
      "install_dependencies() does not install Julia packages yet; skipping julia."
    )
  }
  invisible(NULL)
}

#' Install R packages declared for a study (CRAN and explicit non-CRAN)
#'
#' Bare names install from CRAN. Maps with \code{github:} / \code{url:} ask for
#' confirmation when interactive (see [install_r_dependency_specs()]).
#' @keywords internal
install_study_r_packages <- function(meta, ask = NULL) {
  install_r_dependency_specs(
    study_declared_r_dependency_specs(meta),
    ask = ask
  )
}

#' Install Python packages declared for a study
#' @keywords internal
install_study_python_packages <- function(meta, ctx, study_root = NULL) {
  deps <- study_declared_python_packages(meta)
  if (length(deps) == 0L) {
    return(invisible(TRUE))
  }
  rep_stub <- list(
    id = "maintainer_install",
    engine = "python",
    dependencies = deps
  )
  ensure_python_dependencies(
    rep_stub,
    paper_meta = meta$paper %|na|% NULL,
    ctx = ctx,
    meta = meta,
    install_missing = TRUE
  )
}

#' Install Stata SSC / GitHub packages declared for a study
#' @keywords internal
install_study_stata_packages <- function(study_root, meta) {
  if (is.null(study_root) || !dir.exists(study_root)) {
    return(invisible(FALSE))
  }
  install_stata_dependencies(
    study_root,
    meta = meta,
    install_deps = TRUE,
    force = TRUE
  )
}

#' Install dependencies for a package-backed study
#'
#' Loads or installs the study package, then installs declared R, Python, and
#' Stata dependencies from its \code{replication.yml}. Does not build
#' \code{inst/report/outputs/} -- use [build_study_outputs()] for that.
#'
#' @param meta Parsed replication metadata with \code{paper.package}.
#' @param ctx Paper context.
#' @param engines Optional engine filter passed from [install_dependencies()].
#' @keywords internal
install_package_dependencies <- function(meta, ctx, engines = NULL) {
  engines <- normalize_install_dependency_engines(engines)
  pkg <- as.character(meta$paper$package[[1]] %|na|% "")
  if (!nzchar(pkg)) {
    stop("Package-backed study is missing paper.package.", call. = FALSE)
  }
  ensure_replication_package(pkg, meta = meta, ctx = ctx)
  full_meta <- read_package_replication_meta(pkg)
  pkg_root <- package_source_root(pkg)

  with_maintainer_install_opts({
    if ("r" %in% engines) {
      install_study_r_packages(full_meta)
    }
    if (!is.null(pkg_root) && dir.exists(pkg_root)) {
      if ("python" %in% engines) {
        install_study_python_packages(full_meta, ctx, study_root = pkg_root)
      }
      if ("stata" %in% engines) {
        install_study_stata_packages(pkg_root, full_meta)
      }
    }
    note_unsupported_install_engines(engines)
  })
  invisible(TRUE)
}

#' Install dependencies for one folder-backed or registry study
#'
#' Maintainer setup only. Installs declared R packages (CRAN strings, or maps
#' with explicit \code{github:}/\code{url:}), Python pip packages, and runs
#' study Stata install scripts (\code{install_stata_deps.do}) once. Works for
#' **folder-backed** and **package-backed** registry studies.
#' Does **not** build display outputs -- use [build_study_outputs()] for that.
#'
#' Live Run and Shiny probe dependencies only; call this function (or
#' [install_dependencies()] with \code{what = "everywhere"}) when onboarding a
#' machine.
#'
#' @param location Study DOI, registry handle, local path, or GitHub slug.
#' @param registry_root Optional registry checkout for monorepo dev.
#' @param repo,folder Optional registry row hints.
#' @param from_registry_index Logical. When \code{TRUE} (set by the registry
#'   scope of [install_dependencies()]), never treat blank input or a sibling
#'   folder name in \code{getwd()} as the local study.
#' @param engines Optional engine filter passed from [install_dependencies()].
#' @return Invisibly \code{TRUE} on success.
#' @seealso [install_dependencies()], [check_study_compatibility()],
#'   [build_study_outputs()]
#' @keywords internal
install_study_dependencies <- function(
  location,
  registry_root = NULL,
  repo = NULL,
  folder = NULL,
  from_registry_index = FALSE,
  engines = NULL
) {
  engines <- normalize_install_dependency_engines(engines)
  old_root <- getOption("replicateEverything.registry_root", NULL)
  if (!is.null(registry_root) && nzchar(registry_root)) {
    on.exit(
      options(replicateEverything.registry_root = old_root),
      add = TRUE
    )
    options(replicateEverything.registry_root = registry_root)
  }

  loc <- trimws(as.character(location[[1]] %|na|% location))
  if (
    isTRUE(from_registry_index) &&
      (!nzchar(loc) || is_local_doi_query(loc))
  ) {
    folder_hint <- trimws(as.character(folder[[1]] %|na|% folder %|na|% ""))
    if (nzchar(folder_hint)) {
      loc <- folder_hint
    } else {
      stop(
        "Registry index row has no resolvable study location (doi, handle, or folder).",
        call. = FALSE
      )
    }
  }

  is_local <- !isTRUE(from_registry_index) &&
    dir.exists(loc) &&
    file.exists(file.path(loc, "replication.yml"))

  if (is_local) {
    study_root <- normalizePath(loc, winslash = "/", mustWork = FALSE)
    meta <- read_study_replication_yaml(study_root)
    if (is.null(meta)) {
      stop("Missing replication.yml in ", study_root, call. = FALSE)
    }
    doi <- normalize_doi(meta$paper$doi)
    ctx <- paper_context(doi, repo = repo, folder = folder)
    kind <- "folder"
  } else {
    doi <- prepare_doi_for_replication(
      loc,
      allow_local = !isTRUE(from_registry_index)
    )
    meta <- get_replication_meta(
      doi,
      repo = repo,
      folder = folder
    )
    ctx <- paper_context(doi, repo = repo, folder = folder)
    kind <- replication_kind(meta, ctx)
    if (identical(kind, "package")) {
      with_maintainer_install_opts({
        message("Installing dependencies for ", doi, " (package ", meta$paper$package[[1]], ") ...")
        install_package_dependencies(meta, ctx, engines = engines)
      })
      message("Dependency install finished for ", doi)
      return(invisible(TRUE))
    }
    if (!identical(kind, "folder")) {
      stop(
        "Study ", doi, " is registry-embedded (not folder- or package-backed). ",
        "Install dependencies manually or use build_study_outputs() from ",
        "the registry checkout.",
        call. = FALSE
      )
    }
    study_root <- ensure_study_folder_local(meta, ctx)
  }

  study_root <- normalizePath(study_root, winslash = "/", mustWork = FALSE)
  meta <- complete_folder_study_meta(meta, study_root)

  with_maintainer_install_opts({
    message("Installing dependencies for ", doi, " ...")
    if ("r" %in% engines) {
      install_study_r_packages(meta)
    }
    if ("python" %in% engines) {
      install_study_python_packages(meta, ctx, study_root = study_root)
    }
    if ("stata" %in% engines) {
      install_study_stata_packages(study_root, meta)
    }
    note_unsupported_install_engines(engines)
  })

  message("Dependency install finished for ", doi)
  invisible(TRUE)
}

#' Resolve a registry index row to a study location for maintainer APIs
#'
#' Rows without a DOI (handle-only stubs) must not pass an empty string to
#' [install_dependencies()], because blank input means "local study in
#' getwd()".
#'
#' @param row One row from [load_index()].
#' @return Character DOI, handle, or folder slug.
#' @keywords internal
resolve_index_study_location <- function(row) {
  doi <- index_row_field(row, "doi")
  if (nzchar(doi)) {
    return(doi)
  }
  handle <- index_row_field(row, "handle")
  if (nzchar(handle)) {
    return(handle)
  }
  folder <- index_row_field(row, "folder")
  if (nzchar(folder)) {
    return(folder)
  }
  stop(
    "Registry index row is missing doi, handle, and folder.",
    call. = FALSE
  )
}

#' Format a registry bulk-install failure with row context
#' @keywords internal
registry_install_error_message <- function(
  error,
  row,
  i,
  n,
  location,
  repo = NULL,
  folder = NULL
) {
  paste(
    conditionMessage(error),
    "",
    paste0("Registry row ", i, "/", n, ":"),
    paste0("  location: ", location),
    paste0("  folder: ", index_row_field(row, "folder")),
    paste0("  handle: ", index_row_field(row, "handle")),
    paste0("  doi: ", index_row_field(row, "doi")),
    paste0("  repo: ", index_row_field(row, "repo", repo %|na|% "")),
    "",
    "Resolution path: index row -> registry stub -> study GitHub repo ",
    "(install_dependencies(\"everywhere\") never uses getwd() as the study).",
    sep = "\n"
  )
}

#' Install dependencies for every study in the registry index
#'
#' Maintainer setup for a shared server or audit machine. Calls
#' [install_study_dependencies()] for each row in [load_index()]. Failures are
#' collected and reported; other studies continue. Called by
#' [install_dependencies()] with \code{what = "everywhere"}.
#'
#' @param registry_root Optional registry checkout path.
#' @param verbose Logical. Print progress lines.
#' @param engines Optional engine filter passed from [install_dependencies()].
#' @return Invisibly, a named list of per-DOI results (\code{ok} / \code{error}).
#' @seealso [install_dependencies()], [check_study_compatibility()]
#' @keywords internal
install_registry_dependencies <- function(
  registry_root = NULL,
  verbose = TRUE,
  engines = NULL
) {
  engines <- normalize_install_dependency_engines(engines)
  old_root <- getOption("replicateEverything.registry_root", NULL)
  if (!is.null(registry_root) && nzchar(registry_root)) {
    on.exit(
      options(replicateEverything.registry_root = old_root),
      add = TRUE
    )
    options(replicateEverything.registry_root = registry_root)
  }

  idx <- load_index()
  if (is.null(idx) || nrow(idx) == 0L) {
    stop("Registry index is empty.", call. = FALSE)
  }

  results <- list()

  for (i in seq_len(nrow(idx))) {
    row <- idx[i, , drop = FALSE]
    location <- resolve_index_study_location(row)
    doi <- index_row_field(row, "doi")
    result_key <- if (nzchar(doi)) doi else location
    repo <- index_row_field(row, "repo", default = NA_character_)
    repo <- if (nzchar(repo)) repo else NULL
    folder <- index_row_field(row, "folder", default = NA_character_)
    folder <- if (nzchar(folder)) folder else NULL
    if (verbose) {
      label <- if (nzchar(doi)) doi else paste0(location, " (no DOI)")
      message("[", i, "/", nrow(idx), "] ", label)
    }
    results[[result_key]] <- tryCatch(
      {
        install_study_dependencies(
          location,
          registry_root = registry_root,
          repo = repo,
          folder = folder,
          from_registry_index = TRUE,
          engines = engines
        )
        list(ok = TRUE)
      },
      error = function(e) {
        msg <- registry_install_error_message(
          e,
          row = row,
          i = i,
          n = nrow(idx),
          location = location,
          repo = repo,
          folder = folder
        )
        if (verbose) {
          message("  failed: ", msg)
        }
        list(ok = FALSE, error = msg)
      }
    )
  }

  failed <- names(results)[!vapply(results, function(x) isTRUE(x$ok), logical(1))]
  if (length(failed) > 0L) {
    warning(
      "Dependency install failed for ",
      length(failed),
      " study/studies: ",
      paste(failed, collapse = ", "),
      call. = FALSE
    )
  }

  invisible(results)
}

#' Install declared dependencies for a study, or for the whole registry
#'
#' Single maintainer entry point for dependency setup. Mirrors the
#' [build_outputs()] / [validate_outputs()] scope pattern: pass a study
#' location to install for one study, or \code{what = "everywhere"} to install
#' for every study in the registry index (see [load_index()]).
#'
#' R packages in \code{paper.dependencies} may be bare CRAN names or maps with
#' \code{name:} plus \code{github:} / \code{url:}. Declared non-CRAN sources
#' require interactive confirmation; non-interactive sessions fail instead of
#' silent-installing. Bare names that are not on CRAN must be rewritten with an
#' explicit source (no GitHub guessing).
#'
#' @param what Study DOI, registry handle, local path, or GitHub slug
#'   (default \code{"."}, the current working directory); or
#'   \code{"everywhere"} to install dependencies for every study in the
#'   registry index.
#' @param registry_root Optional registry checkout for monorepo dev.
#' @param repo,folder Optional registry row hints. Ignored when
#'   \code{what = "everywhere"}.
#' @param verbose Logical. Print progress lines. Only used when
#'   \code{what = "everywhere"}.
#' @param engines Optional character vector of engines to install.
#'   Accepts \code{"r"}, \code{"python"}, \code{"stata"}, and
#'   \code{"julia"} (case-insensitive). A single string or a vector such as
#'   \code{c("r", "stata", "python", "julia")} is allowed.
#'   \code{NULL} or \code{"all"} (the default) installs every engine this
#'   function currently handles: R, Python, and Stata.
#'   \code{"julia"} is accepted but skipped with a message because Julia
#'   packages are not installed yet. Unknown names error.
#' @return Invisibly \code{TRUE} for a single study, or (when
#'   \code{what = "everywhere"}) a named list of per-DOI results
#'   (\code{ok} / \code{error}).
#' @seealso [check_study_compatibility()], [build_study_outputs()],
#'   [build_outputs()], [validate_outputs()]
#'
#' @examples
#' \dontrun{
#' install_dependencies("10.1017/S0003055403000534")
#' install_dependencies("10.1017/S0003055422000284")
#' install_dependencies("10.1257/aer.91.5.1369")
#' install_dependencies("rep-template")
#' install_dependencies("path/to/study-repo")
#' options(replicateEverything.registry_root = "../registry")
#' install_dependencies("everywhere")
#' install_dependencies("everywhere", engines = "r")
#' install_dependencies("10.1017/S0003055403000534", engines = c("r", "python"))
#' install_dependencies(
#'   "everywhere",
#'   engines = c("r", "stata", "python", "julia")
#' )
#' }
#'
#' @export
install_dependencies <- function(
  what = ".",
  registry_root = NULL,
  repo = NULL,
  folder = NULL,
  verbose = TRUE,
  engines = NULL
) {
  engines <- normalize_install_dependency_engines(engines)
  if (identical(what, "everywhere")) {
    return(install_registry_dependencies(
      registry_root = registry_root,
      verbose = verbose,
      engines = engines
    ))
  }
  install_study_dependencies(
    what,
    registry_root = registry_root,
    repo = repo,
    folder = folder,
    engines = engines
  )
}

#' Check yaml-declared dependencies against this machine (no installs)
#'
#' Reads \code{languages:}, \code{paper.dependencies},
#' \code{python_dependencies:}, \code{stata_packages:}, and
#' \code{stata_deps_probe:} from the study \code{replication.yml} and probes
#' the local R, Python, and Stata stack. Alias for
#' [study_system_compatibility()].
#'
#' @inheritParams study_system_compatibility
#' @return A \code{study_system_compatibility} list with \code{ready},
#'   \code{install_needed}, per-engine \code{dependencies}, and when not ready
#'   stable \code{message} / \code{error} fields (maintainer hint text) for
#'   Shiny and verification consumers.
#' @seealso [install_dependencies()], [maintainer_dependency_hint()]
#'
#' @examples
#' \dontrun{
#' check_study_compatibility("10.1017/S0003055403000534")
#' check_study_compatibility("10.1017/S0003055422000284")
#' check_study_compatibility("10.1257/aer.91.5.1369")
#' check_study_compatibility("rep-template")
#' }
#'
#' @export
check_study_compatibility <- function(
  doi,
  repo = NULL,
  folder = NULL,
  registry_root = NULL,
  materialize_study = TRUE,
  include_registry_audit = FALSE
) {
  study_system_compatibility(
    doi = doi,
    repo = repo,
    folder = folder,
    registry_root = registry_root,
    materialize_study = materialize_study,
    include_registry_audit = include_registry_audit
  )
}

#' Stop when dependencies are missing before a live replication run
#'
#' @inheritParams render_replication
#' @keywords internal
assert_study_ready_for_replication <- function(
  doi,
  meta = NULL,
  repo = NULL,
  folder = NULL,
  install_deps = FALSE,
  engines = NULL
) {
  if (allow_dependency_install(install_deps)) {
    return(invisible(TRUE))
  }

  if (is.null(meta)) {
    meta <- get_replication_meta(doi, repo = repo, folder = folder)
  }
  ctx <- tryCatch(
    paper_context(doi, repo = repo, folder = folder),
    error = function(e) list()
  )
  eval <- evaluate_study_compatibility(
    meta,
    ctx,
    do_materialize = TRUE,
    engines = engines
  )
  if (isTRUE(eval$ready)) {
    return(invisible(TRUE))
  }

  compat <- c(list(doi = doi), eval, list(registry_audit = list(available = FALSE)))
  class(compat) <- "study_system_compatibility"
  stop(
    maintainer_dependency_hint(doi = doi, audit = compat),
    call. = FALSE
  )
}
