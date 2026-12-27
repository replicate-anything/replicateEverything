#' Path to the bundled Shiny demo app
#'
#' @param package Package name; default `"replicateEverything"`.
#' @return Normalized path to `inst/shiny`, or `""` if missing.
#' @keywords internal
shiny_app_dir <- function(package = "replicateEverything") {
  normalizePath(
    system.file("shiny", package = package),
    winslash = "/",
    mustWork = FALSE
  )
}

#' Resolve Shiny deploy destination directory
#'
#' When \code{dest} is a relative path that already matches the tail of
#' \code{getwd()} (e.g. cwd is \code{.../shiny_apps/replicate} and
#' \code{dest} is \code{"shiny_apps/replicate"}), returns \code{getwd()} so
#' files are not written into a nested subfolder.
#'
#' @param dest Target directory; default current working directory.
#' @return Normalized absolute path.
#' @keywords internal
resolve_shiny_deploy_dest <- function(dest = getwd()) {
  cwd <- normalizePath(getwd(), winslash = "/", mustWork = TRUE)

  if (missing(dest) || is.null(dest)) {
    return(cwd)
  }
  dest <- as.character(dest[[1]] %|na|% dest)
  if (!nzchar(dest) || dest %in% c(".", "./")) {
    return(cwd)
  }

  dest_norm <- gsub("\\\\", "/", dest, fixed = TRUE)

  if (grepl("^/", dest_norm) || grepl(":", dest_norm, fixed = TRUE)) {
    if (!dir.exists(dest_norm)) {
      dir.create(dest_norm, recursive = TRUE, showWarnings = FALSE)
    }
    return(normalizePath(dest_norm, winslash = "/", mustWork = TRUE))
  }

  if (shiny_path_has_suffix(cwd, dest_norm)) {
    return(cwd)
  }

  out <- file.path(cwd, dest_norm)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  normalizePath(out, winslash = "/", mustWork = TRUE)
}

#' @keywords internal
shiny_path_has_suffix <- function(path, suffix) {
  path <- gsub("\\\\", "/", path, fixed = TRUE)
  suffix <- gsub("\\\\", "/", suffix, fixed = TRUE)
  suffix <- sub("^/+", "", suffix)
  suffix <- sub("/+$", "", suffix)
  if (!nzchar(suffix)) {
    return(FALSE)
  }
  endsWith(path, suffix)
}

#' Whether Shiny may open unpublished local study folders
#'
#' Public hosted deploys run only maintainer-synced registry studies.
#' Local [run_shiny_app()] may open the launch-folder study.
#'
#' @return Logical scalar.
#' @keywords internal
shiny_allow_local_study_paths <- function() {
  !isTRUE(getOption("replicate_shiny.hosted", FALSE))
}

#' Whether the Shiny app allows live replication runs
#'
#' Reads \code{options(replicate_shiny.live_run)}; default \code{TRUE} for
#' local [run_shiny_app()] sessions. Public [save_local_shiny()] deploys
#' write \code{live_run = FALSE} unless the host opts in.
#' This is the global switch. Prefer [shiny_live_run_for_engine()] when
#' deciding whether a specific step's Run control should be active --
#' deployments can leave Live Run on for R while disabling Stata/Python via
#' \code{options(replicate_shiny.live_run_disable_engines = c("stata", "python"))}.
#'
#' @return Logical scalar.
#' @keywords internal
#' @seealso [shiny_live_run_for_engine()], [shiny_live_run_disable_engines()]
shiny_live_run_enabled <- function() {
  isTRUE(getOption("replicate_shiny.live_run", TRUE))
}

#' Normalize a Live Run engine token
#'
#' @param engine Engine / language token (e.g. \code{"Stata"}, \code{"py"}).
#' @return Lowercase token: \code{"r"}, \code{"stata"}, \code{"python"},
#'   \code{"mathematica"}, or another trimmed token. Empty input becomes
#'   \code{"r"}.
#' @keywords internal
normalize_shiny_live_run_engine <- function(engine = NULL) {
  eng <- tolower(trimws(as.character(engine[[1L]] %|na|% engine %|na|% "")))
  if (!nzchar(eng) || identical(eng, "dataverse")) {
    return("r")
  }
  if (identical(eng, "py")) {
    return("python")
  }
  if (eng %in% c("wolfram", "wolframscript")) {
    return("mathematica")
  }
  eng
}

#' Engines with Live Run disabled in this Shiny deployment
#'
#' Reads \code{options(replicate_shiny.live_run_disable_engines)}. Default is
#' no engine-specific disable (\code{character(0)}). Tokens are normalized
#' with [normalize_shiny_live_run_engine()]. Typical WZB server config:
#' \code{options(replicate_shiny.live_run_disable_engines = c("stata", "python"))}
#' with \code{replicate_shiny.live_run = TRUE} so R steps remain runnable.
#'
#' @return Character vector of disabled engine tokens.
#' @keywords internal
#' @seealso [shiny_live_run_for_engine()], [write_shiny_deploy_options()]
shiny_live_run_disable_engines <- function() {
  raw <- getOption("replicate_shiny.live_run_disable_engines", NULL)
  if (is.null(raw)) {
    return(character(0))
  }
  toks <- unlist(raw, use.names = FALSE)
  if (!length(toks)) {
    return(character(0))
  }
  unique(vapply(toks, normalize_shiny_live_run_engine, character(1), USE.NAMES = FALSE))
}

#' Whether Live Run is allowed for a given engine
#'
#' Requires the global [shiny_live_run_enabled()] switch and that
#' \code{engine} is not listed in [shiny_live_run_disable_engines()].
#'
#' @param engine Engine / language token (default \code{"r"}).
#' @return Logical scalar.
#' @keywords internal
shiny_live_run_for_engine <- function(engine = NULL) {
  if (!shiny_live_run_enabled()) {
    return(FALSE)
  }
  eng <- normalize_shiny_live_run_engine(engine)
  !(eng %in% shiny_live_run_disable_engines())
}

#' Tooltip / gate message when Live Run is disabled for an engine
#'
#' @param engine Engine / language token.
#' @return Character scalar, bracket style matching [step_shiny_run_message()].
#' @keywords internal
shiny_live_run_engine_disabled_message <- function(engine = NULL) {
  eng <- normalize_shiny_live_run_engine(engine)
  label <- switch(
    eng,
    stata = "Stata",
    python = "Python",
    r = "R",
    mathematica = "Mathematica",
    {
      if (!nzchar(eng)) {
        "this engine"
      } else {
        paste0(toupper(substr(eng, 1L, 1L)), substr(eng, 2L, nchar(eng)))
      }
    }
  )
  sprintf("[live run not available on shiny for %s steps]", label)
}

#' Format engine labels for a short footer / banner note
#'
#' @param engines Character vector of engine tokens.
#' @return Character scalar like \code{"Stata and Python"}, or \code{""}.
#' @keywords internal
format_shiny_live_run_engine_labels <- function(engines) {
  if (!length(engines)) {
    return("")
  }
  labels <- vapply(
    engines,
    function(eng) {
      switch(
        normalize_shiny_live_run_engine(eng),
        stata = "Stata",
        python = "Python",
        r = "R",
        mathematica = "Mathematica",
        {
          e <- normalize_shiny_live_run_engine(eng)
          paste0(toupper(substr(e, 1L, 1L)), substr(e, 2L, nchar(e)))
        }
      )
    },
    character(1),
    USE.NAMES = FALSE
  )
  labels <- unique(labels[nzchar(labels)])
  if (!length(labels)) {
    return("")
  }
  if (length(labels) == 1L) {
    return(labels[[1L]])
  }
  if (length(labels) == 2L) {
    return(paste(labels, collapse = " and "))
  }
  paste0(
    paste(labels[-length(labels)], collapse = ", "),
    ", and ",
    labels[[length(labels)]]
  )
}

#' Footer note when Live Run is engine-restricted
#'
#' The engine-disable notice is shown in the grey top banner
#' ([shiny_live_run_disabled_banner_text()]). This helper returns
#' \code{NULL} so the footer does not repeat that sentence.
#'
#' @return Always \code{NULL}.
#' @keywords internal
shiny_live_run_engines_footer_note <- function() {
  NULL
}

#' Engines whose Live Run is currently off
#'
#' When global Live Run is disabled, every engine the app can run is off
#' (\code{r}, \code{stata}, \code{python}, \code{mathematica}, plus any
#' extra tokens in [shiny_live_run_disable_engines()]). When global Live
#' Run is on, this is the disable-engines list (WZB typically
#' \code{c("stata", "python")}).
#'
#' @return Character vector of engine tokens.
#' @keywords internal
shiny_live_run_banner_disabled_engines <- function() {
  extra <- shiny_live_run_disable_engines()
  if (!shiny_live_run_enabled()) {
    canonical <- c("r", "stata", "python", "mathematica")
    extra_only <- setdiff(extra, canonical)
    return(c(canonical, extra_only))
  }
  extra
}

#' Grey banner text naming engines with Live Run disabled
#'
#' Returns \code{NULL} when Live Run is fully enabled. Otherwise a
#' grey-banner string such as
#' \code{"Live Run on this server is deactivated for Stata and Python steps."}
#' or, when global Live Run is off,
#' \code{"Live Run on this server is deactivated for R, Stata, Python, and Mathematica steps."}.
#' Display of baked artifacts is unaffected.
#'
#' @return Character scalar or \code{NULL}.
#' @keywords internal
shiny_live_run_disabled_banner_text <- function() {
  engines <- shiny_live_run_banner_disabled_engines()
  if (!length(engines)) {
    return(NULL)
  }
  labels <- format_shiny_live_run_engine_labels(engines)
  if (!nzchar(labels)) {
    return(NULL)
  }
  paste0(
    "Live Run on this server is deactivated for ",
    labels,
    " steps."
  )
}

#' Serialize a character vector for deploy-options.R
#' @keywords internal
format_r_character_vector_literal <- function(x) {
  x <- as.character(unlist(x, use.names = FALSE) %|na|% character(0))
  x <- x[!is.na(x)]
  if (!length(x)) {
    return("character(0)")
  }
  paste0("c(", paste(encodeString(x, quote = '"'), collapse = ", "), ")")
}

#' Source deploy-options.R and local.R from a Shiny deploy directory
#'
#' Order: \code{deploy-options.R} (base settings from [save_local_shiny()]),
#' then \code{local.R} (server overrides; never overwritten on deploy).
#'
#' @param dir Deploy directory containing \code{app.R}.
#' @return Invisibly, \code{TRUE} when \code{dir} exists.
#' @keywords internal
source_shiny_deploy_config <- function(dir) {
  if (isTRUE(getOption("replicate_shiny.deploy_config_loaded", FALSE))) {
    return(invisible(TRUE))
  }
  dir <- as.character(dir[[1L]] %|na|% dir)
  if (!length(dir) || !nzchar(dir) || !dir.exists(dir)) {
    return(invisible(FALSE))
  }
  dir <- normalizePath(dir, winslash = "/", mustWork = TRUE)
  options(replicate_shiny.app_dir = dir)

  deploy_opts <- file.path(dir, "deploy-options.R")
  if (file.exists(deploy_opts)) {
    source(deploy_opts, local = FALSE)
  }

  local_r <- file.path(dir, "local.R")
  if (file.exists(local_r)) {
    source(local_r, local = FALSE)
    options(replicate_shiny.local_r_loaded = TRUE)
  }

  options(replicate_shiny.deploy_config_loaded = TRUE)
  invisible(TRUE)
}

#' Write deploy-options.R for a Shiny deploy directory
#'
#' Sets \code{options(replicate_shiny.live_run = ...)} and feedback options
#' when the deployed \code{app.R} starts (always overwritten on deploy, like
#' \code{BUNDLE_SHA}). Does **not** require \code{local.R}; if present,
#' \code{local.R} is sourced afterward and may override.
#'
#' For hosts with R but not Stata/Python (e.g. WZB), keep
#' \code{live_run = TRUE} and pass
#' \code{live_run_disable_engines = c("stata", "python")} so R Live Run stays
#' available. Local full-stack deploys leave \code{live_run_disable_engines}
#' empty.
#'
#' @param dest Deploy directory.
#' @param live_run If \code{TRUE}, enable Live Run; if \code{FALSE}, display-only.
#' @param live_run_disable_engines Character vector of engines whose Live Run
#'   controls are greyed out even when \code{live_run = TRUE}
#'   (e.g. \code{c("stata", "python")}). Default none.
#' @param feedback_enabled If \code{TRUE}, enable in-app feedback form and
#'   server-side CSV logging.
#' @param feedback_file Relative or absolute feedback CSV path.
#' @param wzb_live_run_max_seconds Max estimated live-run duration allowed on
#'   the WZB Shiny host before the app politely asks users to run locally.
#'   Default \code{600} seconds (10 minutes). Set \code{Inf} to disable.
#' @return Invisibly, a list with \code{live_run}, \code{feedback_enabled}, and
#'   \code{feedback_file}.
#' @keywords internal
write_shiny_deploy_options <- function(
  dest,
  live_run = FALSE,
  live_run_disable_engines = character(0),
  feedback_enabled = TRUE,
  feedback_file = SHINY_FEEDBACK_DEFAULT_FILE,
  wzb_live_run_max_seconds = 600,
  package = "replicateEverything"
) {
  dest <- resolve_shiny_deploy_dest(dest)
  feedback_file <- as.character(feedback_file[[1L]] %|na|% feedback_file)
  if (!nzchar(feedback_file)) {
    feedback_file <- SHINY_FEEDBACK_DEFAULT_FILE
  }
  disable_engines <- unique(vapply(
    as.character(unlist(live_run_disable_engines, use.names = FALSE) %|na|% character(0)),
    normalize_shiny_live_run_engine,
    character(1),
    USE.NAMES = FALSE
  ))
  disable_engines <- disable_engines[nzchar(disable_engines)]

  pkg_info <- package_build_info(package)
  lib_path <- package_library_path(package)
  bundled_sha <- pkg_info$bundled_sha %|na|% pkg_info$sha
  stamp <- c(
    sprintf(
      "# Deploy stamp: %s %s (bundled %s)",
      package,
      pkg_info$version,
      bundled_sha %|na|% "?"
    ),
    sprintf("# Installed from: %s", if (nzchar(lib_path)) lib_path else "(unknown)"),
    sprintf(
      "# Written by save_local_shiny() at %s",
      format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
    ),
    "# Sourced at app startup (no local.R required). Optional local.R may override.",
    "# WZB (R only): live_run = TRUE + live_run_disable_engines = c(\"stata\", \"python\").",
    ""
  )

  live_txt <- if (isTRUE(live_run)) "TRUE" else "FALSE"
  feedback_txt <- if (isTRUE(feedback_enabled)) "TRUE" else "FALSE"
  limit_seconds <- suppressWarnings(as.numeric(wzb_live_run_max_seconds[[1L]] %|na|% wzb_live_run_max_seconds))
  if (!is.finite(limit_seconds) || limit_seconds <= 0) {
    limit_txt <- "Inf"
  } else {
    limit_txt <- paste0(format(round(limit_seconds, 3), trim = TRUE, scientific = FALSE), "L")
  }
  lines <- c(
    stamp,
    sprintf("options(replicate_shiny.live_run = %s)", live_txt),
    sprintf(
      "options(replicate_shiny.live_run_disable_engines = %s)",
      format_r_character_vector_literal(disable_engines)
    ),
    sprintf("options(replicate_shiny.feedback_enabled = %s)", feedback_txt),
    sprintf("options(replicate_shiny.feedback_in_app_enabled = %s)", feedback_txt),
    sprintf(
      "options(replicate_shiny.feedback_file = %s)",
      encodeString(feedback_file, quote = '"')
    ),
    sprintf(
      "options(replicate_shiny.deploy_pkg_version = %s)",
      encodeString(pkg_info$version, quote = '"')
    ),
    sprintf(
      "options(replicate_shiny.deploy_pkg_sha = %s)",
      encodeString(bundled_sha %|na|% "", quote = '"')
    ),
    sprintf(
      "options(replicate_shiny.deploy_lib = %s)",
      encodeString(lib_path, quote = '"')
    ),
    sprintf(
      "options(replicate_shiny.wzb_live_run_max_seconds = %s)",
      limit_txt
    ),
    "options(replicate_shiny.auto_update_replicate_everything = FALSE)",
    "options(replicateEverything.shiny_auto_update = FALSE)",
    "options(replicate_shiny.auto_install_study_packages = FALSE)",
    "options(replicate_shiny.hosted = TRUE)"
  )
  writeLines(lines, file.path(dest, "deploy-options.R"), useBytes = TRUE)
  invisible(list(
    live_run = isTRUE(live_run),
    live_run_disable_engines = disable_engines,
    feedback_enabled = isTRUE(feedback_enabled),
    feedback_file = feedback_file,
    wzb_live_run_max_seconds = limit_seconds,
    pkg_version = pkg_info$version,
    pkg_sha = bundled_sha,
    deploy_lib = lib_path
  ))
}

#' Bake live_run / feedback options into a materialized app.R
#'
#' Replaces the \code{BAKED_DEPLOY_OPTIONS_*} marker block so deploy settings
#' are present even if \code{deploy-options.R} is missing. Does not require
#' \code{local.R}.
#'
#' @param app_path Path to the deployed \code{app.R}.
#' @inheritParams write_shiny_deploy_options
#' @return Invisibly, \code{app_path}.
#' @keywords internal
bake_shiny_app_deploy_options <- function(
  app_path,
  live_run = FALSE,
  live_run_disable_engines = character(0),
  feedback_enabled = TRUE,
  feedback_file = SHINY_FEEDBACK_DEFAULT_FILE,
  wzb_live_run_max_seconds = 600
) {
  app_path <- as.character(app_path[[1L]] %|na|% app_path)
  if (!nzchar(app_path) || !file.exists(app_path)) {
    stop("app.R not found for baking deploy options: ", app_path, call. = FALSE)
  }
  feedback_file <- as.character(feedback_file[[1L]] %|na|% feedback_file)
  if (!nzchar(feedback_file)) {
    feedback_file <- SHINY_FEEDBACK_DEFAULT_FILE
  }
  disable_engines <- unique(vapply(
    as.character(unlist(live_run_disable_engines, use.names = FALSE) %|na|% character(0)),
    normalize_shiny_live_run_engine,
    character(1),
    USE.NAMES = FALSE
  ))
  disable_engines <- disable_engines[nzchar(disable_engines)]
  live_txt <- if (isTRUE(live_run)) "TRUE" else "FALSE"
  feedback_txt <- if (isTRUE(feedback_enabled)) "TRUE" else "FALSE"
  limit_seconds <- suppressWarnings(as.numeric(wzb_live_run_max_seconds[[1L]] %|na|% wzb_live_run_max_seconds))
  if (!is.finite(limit_seconds) || limit_seconds <= 0) {
    limit_txt <- "Inf"
  } else {
    limit_txt <- paste0(format(round(limit_seconds, 3), trim = TRUE, scientific = FALSE), "L")
  }
  block <- c(
    "# BAKED_DEPLOY_OPTIONS_START",
    "# Written by save_local_shiny(); redeploy overwrites. No local.R required.",
    sprintf("options(replicate_shiny.live_run = %s)", live_txt),
    sprintf(
      "options(replicate_shiny.live_run_disable_engines = %s)",
      format_r_character_vector_literal(disable_engines)
    ),
    sprintf("options(replicate_shiny.feedback_enabled = %s)", feedback_txt),
    sprintf("options(replicate_shiny.feedback_in_app_enabled = %s)", feedback_txt),
    sprintf(
      "options(replicate_shiny.feedback_file = %s)",
      encodeString(feedback_file, quote = '"')
    ),
    sprintf(
      "options(replicate_shiny.wzb_live_run_max_seconds = %s)",
      limit_txt
    ),
    "# BAKED_DEPLOY_OPTIONS_END"
  )
  lines <- readLines(app_path, warn = FALSE, encoding = "UTF-8")
  start <- which(grepl("BAKED_DEPLOY_OPTIONS_START", lines, fixed = TRUE))
  end <- which(grepl("BAKED_DEPLOY_OPTIONS_END", lines, fixed = TRUE))
  if (length(start) >= 1L && length(end) >= 1L && end[[1L]] > start[[1L]]) {
    lines <- c(
      lines[seq_len(start[[1L]] - 1L)],
      block,
      lines[seq.int(end[[1L]] + 1L, length(lines))]
    )
  } else {
    hits <- which(grepl(
      "replicate_shiny.deploy_config_loaded",
      lines,
      fixed = TRUE
    ))
    if (!length(hits)) {
      lines <- c(block, "", lines)
    } else {
      insert_at <- hits[[1L]]
      lines <- c(
        lines[seq_len(insert_at - 1L)],
        block,
        "",
        lines[seq(insert_at, length(lines))]
      )
    }
  }
  writeLines(lines, app_path, useBytes = TRUE)
  invisible(app_path)
}

#' Parse a Shiny URL query string
#'
#' Accepts values from \code{session$clientData$url_search} or
#' \code{window.location.search}. Leading \code{?} is optional.
#'
#' @param query_string Character scalar, e.g. \code{"?doi=10.1017/..."}.
#' @return Named character list suitable for deep-link handling; empty when absent.
#' @keywords internal
parse_shiny_query_string <- function(query_string) {
  if (is.null(query_string) || length(query_string) != 1L) {
    return(list())
  }
  query_string <- trimws(as.character(query_string))
  if (!nzchar(query_string)) {
    return(list())
  }
  qs <- sub("^\\?", "", query_string)
  if (!nzchar(trimws(qs))) {
    return(list())
  }
  if (!requireNamespace("shiny", quietly = TRUE)) {
    parts <- strsplit(qs, "&", fixed = TRUE)[[1]]
    out <- list()
    for (part in parts) {
      kv <- strsplit(part, "=", fixed = TRUE)[[1]]
      if (length(kv) >= 2L) {
        out[[URLdecode(kv[[1]])]] <- URLdecode(paste(kv[-1], collapse = "="))
      }
    }
    return(out)
  }
  shiny::parseQueryString(qs)
}

#' Coerce a Shiny client deep-link payload to a normalized list
#'
#' Accepts a list or named vector from \code{Shiny.setInputValue()} and a bare
#' DOI string. Study-only: \code{doi} or \code{handle}. Legacy \code{what} /
#' \code{language} fields are ignored if present.
#'
#' @param x Client payload for \code{url_deep_link}.
#' @return List with \code{doi} (study key), or \code{NULL}.
#' @keywords internal
coerce_shiny_deep_link <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  if (is.character(x) && length(x) == 1L) {
    doi <- trimws(x)
    if (!nzchar(doi)) {
      return(NULL)
    }
    return(list(doi = doi))
  }
  if (is.list(x) || (is.atomic(x) && !is.null(names(x)))) {
    doi <- trimws(as.character(x[["doi"]] %|na|% x$doi %|na|% ""))
    if (!nzchar(doi)) {
      doi <- trimws(as.character(x[["handle"]] %|na|% x$handle %|na|% ""))
    }
    if (!nzchar(doi)) {
      return(NULL)
    }
    return(list(doi = doi))
  }
  NULL
}

#' Prefer a URL-safe registry key for Shiny deep links
#'
#' Journal DOIs contain \code{/}, which becomes \code{\%2F} in query strings and
#' can break on some reverse proxies. Registry \code{handle}/\code{folder} values
#' already use underscores (e.g. \code{10.1017_s0003055403000534}) or \code{rep-*}
#' slugs. Prefer those when present; fall back to the normalized DOI.
#'
#' Inbound parsing still accepts raw slash DOIs and \code{\%2F}-encoded values.
#'
#' @param key DOI or handle.
#' @param index Optional registry index data frame. When \code{NULL}, uses
#'   \code{load_index()} if available.
#' @return Character scalar for \code{?doi=} (no slash when a handle exists).
#' @keywords internal
shiny_deep_link_study_key <- function(key, index = NULL) {
  key <- trimws(as.character(key %|na|% ""))
  if (!nzchar(key)) {
    return("")
  }
  if (is.null(index)) {
    index <- tryCatch(load_index(), error = function(e) NULL)
  }
  if (is.data.frame(index) && nrow(index) > 0L) {
    index <- ensure_index_handles(index)
    norm <- tryCatch(normalize_doi(key), error = function(e) tolower(key))
    hit <- NULL
    if ("doi" %in% names(index)) {
      index_dois <- as.character(index$doi %|na|% "")
      normalized_index <- vapply(index_dois, function(x) {
        x <- trimws(x)
        if (!nzchar(x)) {
          return(NA_character_)
        }
        tryCatch(normalize_doi(x), error = function(e) x)
      }, character(1))
      row <- index[!is.na(normalized_index) & normalized_index == norm, , drop = FALSE]
      if (nrow(row) > 0L) {
        hit <- row
      }
    }
    if (is.null(hit) && "handle" %in% names(index)) {
      row <- index[tolower(as.character(index$handle)) == tolower(key), , drop = FALSE]
      if (nrow(row) > 0L) {
        hit <- row
      }
    }
    if (is.null(hit) && "folder" %in% names(index)) {
      row <- index[tolower(as.character(index$folder)) == tolower(key), , drop = FALSE]
      if (nrow(row) > 0L) {
        hit <- row
      }
    }
    # Folder-style DOI alias: 10.1017_s000... <-> 10.1017/s000...
    if (is.null(hit) && grepl("^10\\.[0-9]+_", key)) {
      doi_alias <- tryCatch(
        normalize_doi(gsub("_", "/", key, fixed = TRUE)),
        error = function(e) gsub("_", "/", key, fixed = TRUE)
      )
      if ("doi" %in% names(index)) {
        index_dois <- as.character(index$doi %|na|% "")
        normalized_index <- vapply(index_dois, function(x) {
          x <- trimws(x)
          if (!nzchar(x)) {
            return(NA_character_)
          }
          tryCatch(normalize_doi(x), error = function(e) x)
        }, character(1))
        row <- index[
          !is.na(normalized_index) & normalized_index == doi_alias,
          ,
          drop = FALSE
        ]
        if (nrow(row) > 0L) {
          hit <- row
        }
      }
    }
    if (!is.null(hit) && nrow(hit) > 0L) {
      handle <- trimws(as.character(hit$handle[[1]] %|na|% hit$folder[[1]] %|na|% ""))
      if (nzchar(handle) && !grepl("/", handle, fixed = TRUE)) {
        return(handle)
      }
    }
  }
  if (!grepl("/", key, fixed = TRUE)) {
    return(key)
  }
  tryCatch(normalize_doi(key), error = function(e) key)
}

#' Extract study deep-link key from a parsed query list
#'
#' Query contract (path prefix such as \code{/ipi/replicate/} is irrelevant;
#' only the search string matters):
#' \itemize{
#'   \item \code{doi} -- study DOI or URL-safe registry handle/folder, or
#'   \item \code{handle} -- registry handle / study key when there is no DOI
#' }
#' Legacy \code{what} / \code{language} query params are ignored if present.
#' Prefer emitting underscore handles (see [shiny_deep_link_study_key()]); raw
#' slash DOIs remain accepted for bookmarks.
#'
#' @param query_list Named list from \code{parse_shiny_query_string()}.
#' @return List with \code{doi} (study key: DOI or handle), or \code{NULL}.
#' @keywords internal
extract_shiny_deep_link <- function(query_list) {
  if (is.null(query_list) || !length(query_list)) {
    return(NULL)
  }
  doi <- trimws(as.character(query_list$doi %|na|% ""))
  if (!nzchar(doi)) {
    doi <- trimws(as.character(query_list$handle %|na|% ""))
  }
  if (!nzchar(doi)) {
    return(NULL)
  }
  list(doi = doi)
}

#' Parse DOI deep-link fields from a URL search string
#'
#' @param url_search Value of \code{session$clientData$url_search}.
#' @return List from \code{extract_shiny_deep_link()}, or \code{NULL}.
#' @keywords internal
parse_shiny_deep_link_from_search <- function(url_search) {
  extract_shiny_deep_link(parse_shiny_query_string(url_search))
}

#' Copy the bundled Shiny app into a deploy directory
#'
#' Materializes `inst/shiny` from an installed `replicateEverything` build into
#' `dest`, for Shiny Server and similar hosts that expect `app.R` (and `www/`)
#' in a fixed folder. Existing `local.R` in `dest` is never overwritten.
#'
#' Deploy settings (`live_run`, feedback) are written to \code{deploy-options.R}
#' and baked into the top of the materialized \code{app.R}. No \code{local.R}
#' is required for those options.
#'
#' @param dest Target directory. Defaults to the current working directory.
#' @param package Package that ships the app; default `"replicateEverything"`.
#' @param overwrite If `TRUE`, replace existing app files except `local.R`.
#' @param live_run If `TRUE`, deployed app shows Live Run controls;
#'   if `FALSE` (default), display-only deployment. Hosted isolation is
#'   not yet verified, so public deploys stay display-only unless an
#'   administrator opts in.
#' @param live_run_disable_engines Engines to grey out for Live Run even when
#'   `live_run = TRUE` (e.g. `c("stata", "python")` on WZB). Default none.
#' @param feedback_enabled If `TRUE` (default for server deploys), enable the
#'   in-app feedback form and CSV logging at `feedback_file`. Interactive
#'   [run_shiny_app()] leaves feedback off unless you set options yourself.
#' @param feedback_file Relative or absolute path for the feedback CSV
#'   (default `data/feedback.csv`, relative to the deploy directory).
#' @param wzb_live_run_max_seconds Max estimated live-run duration allowed on
#'   the WZB Shiny host before the app asks users to run locally. Default
#'   `600` seconds (10 minutes). Set `Inf` to disable.
#' @return Invisibly, normalized `dest`.
#' @export
#' @examples
#' \dontrun{
#' # After install_github("replicate-anything/replicateEverything"):
#' save_local_shiny("/srv/shiny/replicate", live_run = FALSE, feedback_enabled = TRUE)
#' save_local_shiny("/srv/shiny/replicate", live_run = TRUE) # feedback ON by default
#' # WZB: R Live Run on; Stata/Python Live Run off
#' save_local_shiny(
#'   "/srv/shiny/replicate",
#'   live_run = TRUE,
#'   live_run_disable_engines = c("stata", "python")
#' )
#' }
save_local_shiny <- function(
  dest = getwd(),
  package = "replicateEverything",
  overwrite = TRUE,
  live_run = FALSE,
  live_run_disable_engines = character(0),
  feedback_enabled = TRUE,
  feedback_file = "data/feedback.csv",
  wzb_live_run_max_seconds = 600
) {
  src <- shiny_app_dir(package)
  if (!nzchar(src) || !dir.exists(src)) {
    stop(
      "No Shiny app found in ", package,
      ". Reinstall the package from GitHub?",
      call. = FALSE
    )
  }

  dest <- resolve_shiny_deploy_dest(dest)

  copy_file <- function(from, to) {
    if (!file.exists(from)) {
      return(invisible(FALSE))
    }
    if (!overwrite && file.exists(to)) {
      return(invisible(FALSE))
    }
    parent <- dirname(to)
    if (!dir.exists(parent)) {
      dir.create(parent, recursive = TRUE, showWarnings = FALSE)
    }
    file.copy(from, to, overwrite = overwrite)
    invisible(TRUE)
  }

  app_r <- file.path(src, "app.R")
  if (!file.exists(app_r)) {
    stop("Missing app.R in package Shiny directory.", call. = FALSE)
  }
  dest_app <- file.path(dest, "app.R")
  copy_file(app_r, dest_app)
  bake_shiny_app_deploy_options(
    dest_app,
    live_run = live_run,
    live_run_disable_engines = live_run_disable_engines,
    feedback_enabled = feedback_enabled,
    feedback_file = feedback_file,
    wzb_live_run_max_seconds = wzb_live_run_max_seconds
  )

  www_src <- file.path(src, "www")
  if (dir.exists(www_src)) {
    www_files <- list.files(www_src, recursive = TRUE, full.names = TRUE, all.files = FALSE)
    www_root <- normalizePath(www_src, winslash = "/", mustWork = FALSE)
    for (f in www_files) {
      rel <- sub(paste0("^", gsub("\\\\", "/", www_root), "/?"), "", gsub("\\\\", "/", f))
      if (!nzchar(rel) || dir.exists(f)) {
        next
      }
      copy_file(f, file.path(dest, "www", rel))
    }
  }

  example <- file.path(src, "local.R.example")
  if (file.exists(example)) {
    copy_file(example, file.path(dest, "local.R.example"))
  }

  bundle_sha <- write_shiny_bundle_sha(dest, package = package)
  write_shiny_deploy_options(
    dest,
    live_run = live_run,
    live_run_disable_engines = live_run_disable_engines,
    feedback_enabled = feedback_enabled,
    feedback_file = feedback_file,
    wzb_live_run_max_seconds = wzb_live_run_max_seconds,
    package = package
  )
  disable_engines <- unique(vapply(
    as.character(unlist(live_run_disable_engines, use.names = FALSE) %|na|% character(0)),
    normalize_shiny_live_run_engine,
    character(1),
    USE.NAMES = FALSE
  ))
  disable_engines <- disable_engines[nzchar(disable_engines)]
  mode_label <- if (!isTRUE(live_run)) {
    "display-only"
  } else if (length(disable_engines)) {
    paste0(
      "live run (disabled: ",
      paste(disable_engines, collapse = "/"),
      ")"
    )
  } else {
    "live run"
  }
  feedback_label <- if (isTRUE(feedback_enabled)) "feedback on" else "feedback off"
  message(
    "Shiny app written to ", dest,
    " (BUNDLE_SHA=", bundle_sha, ", ", mode_label, ", ", feedback_label, "). ",
    "Restart Shiny workers after deploy. ",
    "Verify with package_deploy_diagnostics(\"", dest, "\")."
  )
  invisible(dest)
}

#' Whether Shiny may auto-update replicateEverything from GitHub
#'
#' Reads \code{options(replicate_shiny.auto_update_replicate_everything)} or
#' the alias \code{options(replicateEverything.shiny_auto_update)}. Default
#' \code{FALSE}. Server hosts that want GitHub auto-update must opt in.
#' [run_shiny_app()] forces the option off. Auto-update, when opted in,
#' runs at app startup, never from a user request handler.
#'
#' @return Logical scalar.
#' @keywords internal
shiny_auto_update_enabled <- function() {
  opt <- getOption("replicate_shiny.auto_update_replicate_everything", NULL)
  if (is.null(opt)) {
    opt <- getOption("replicateEverything.shiny_auto_update", NULL)
  }
  if (is.null(opt)) {
    return(FALSE)
  }
  isTRUE(opt)
}

#' Classify local vs remote package SHAs
#'
#' @param local_sha Installed \code{RemoteSha} (or other build SHA).
#' @param remote_sha Latest GitHub commit SHA for the tracked ref.
#' @return One of \code{"current"}, \code{"outdated"}, or \code{"unknown"}.
#' @keywords internal
package_sha_update_status <- function(local_sha, remote_sha) {
  local_sha <- as.character(local_sha[[1]] %|na|% NA_character_)
  remote_sha <- as.character(remote_sha[[1]] %|na|% NA_character_)
  if (length(local_sha) != 1L || is.na(local_sha) || !nzchar(local_sha)) {
    local_sha <- NA_character_
  }
  if (length(remote_sha) != 1L || is.na(remote_sha) || !nzchar(remote_sha)) {
    remote_sha <- NA_character_
  }
  if (is.na(remote_sha)) {
    return("unknown")
  }
  if (is.na(local_sha)) {
    return("outdated")
  }
  if (identical(local_sha, remote_sha)) {
    return("current")
  }
  # Compare short SHAs when one side is abbreviated (BUNDLE_SHA is 7 chars).
  local_short <- substr(local_sha, 1L, 7L)
  remote_short <- substr(remote_sha, 1L, 7L)
  if (identical(local_short, remote_short)) {
    return("current")
  }
  "outdated"
}

#' @keywords internal
try_reload_package_namespace <- function(package = "replicateEverything") {
  if (isNamespaceLoaded(package)) {
    unloaded <- tryCatch(
      {
        search_name <- paste0("package:", package)
        if (search_name %in% search()) {
          detach(search_name, unload = TRUE, character.only = TRUE)
        }
        unloadNamespace(package)
        TRUE
      },
      error = function(e) FALSE
    )
    if (!isTRUE(unloaded)) {
      return(FALSE)
    }
  }
  isTRUE(requireNamespace(package, quietly = TRUE))
}

#' Ensure installed replicateEverything matches GitHub \code{main}
#'
#' Used by the bundled Shiny app at startup. Compares installed
#' \code{RemoteSha} to the latest commit on
#' \code{replicate-anything/replicateEverything} via [github_remote_sha()].
#' When outdated and auto-update is enabled, installs with
#' \code{remotes::install_github()} and attempts a namespace reload.
#' Network failures fail soft (status \code{unknown}) without blocking app start.
#'
#' @param package Package name.
#' @param repo GitHub slug.
#' @param ref Git ref.
#' @param install If \code{FALSE}, only check (no install).
#' @return Named list status (also stored in
#'   \code{options(replicate_shiny.auto_update_status)}).
#' @keywords internal
ensure_replicate_everything_current <- function(
  package = "replicateEverything",
  repo = "replicate-anything/replicateEverything",
  ref = "main",
  install = TRUE
) {
  status <- list(
    enabled = FALSE,
    checked = FALSE,
    state = "skipped",
    outdated = FALSE,
    updated = FALSE,
    refresh_needed = FALSE,
    local_sha = NA_character_,
    remote_sha = NA_character_,
    version = NA_character_,
    message = NULL,
    warning = NULL
  )

  finish <- function(status) {
    options(replicate_shiny.auto_update_status = status)
    status
  }

  if (isTRUE(getOption("replicate_shiny.use_local_replicate_everything", FALSE))) {
    status$state <- "local_dev"
    status$message <- "Local load_all / monorepo package in use; GitHub auto-update skipped."
    return(finish(status))
  }

  if (!shiny_auto_update_enabled()) {
    status$state <- "disabled"
    status$message <- "Shiny auto-update disabled via options."
    return(finish(status))
  }
  status$enabled <- TRUE

  if (!requireNamespace(package, quietly = TRUE)) {
    status$state <- "missing"
    status$outdated <- TRUE
    status$warning <- paste0(
      package, " is not installed. Install with remotes::install_github(\"",
      repo, "\")."
    )
    return(finish(status))
  }

  status$version <- tryCatch(
    as.character(utils::packageVersion(package)),
    error = function(e) NA_character_
  )
  status$local_sha <- tryCatch(
    installed_package_remote_sha(package),
    error = function(e) NA_character_
  )
  if (is.na(status$local_sha) || !nzchar(status$local_sha)) {
    # Fall back to bundled Shiny stamp when RemoteSha is absent.
    bundled <- tryCatch(package_bundled_sha(package), error = function(e) NA_character_)
    if (nzchar(bundled %|na|% "")) {
      status$local_sha <- bundled
    }
  }

  status$remote_sha <- tryCatch(
    github_remote_sha(repo, ref),
    error = function(e) NA_character_
  )
  status$checked <- TRUE
  status$state <- package_sha_update_status(status$local_sha, status$remote_sha)

  if (identical(status$state, "unknown")) {
    status$warning <- paste0(
      "Could not verify whether ", package,
      " is up to date against GitHub (", repo, "@", ref,
      "). Continuing with the installed version."
    )
    warning(status$warning, call. = FALSE)
    return(finish(status))
  }

  if (identical(status$state, "current")) {
    status$message <- paste0(package, " matches GitHub ", repo, "@", ref, ".")
    return(finish(status))
  }

  status$outdated <- TRUE
  if (!isTRUE(install)) {
    status$message <- paste0(
      package, " is behind GitHub (", repo, "@", ref, ")."
    )
    return(finish(status))
  }

  message(
    "Shiny auto-update: installing ", package, " from GitHub (",
    repo, "@", ref, ") ..."
  )
  ok <- try_install_replication_package_github(package, repo, ref)
  if (!isTRUE(ok)) {
    status$warning <- paste0(
      "Failed to auto-update ", package, " from GitHub (", repo, "@", ref,
      "). Continuing with the installed version ", status$version %|na|% "?", "."
    )
    warning(status$warning, call. = FALSE)
    return(finish(status))
  }

  status$updated <- TRUE
  status$version <- tryCatch(
    as.character(utils::packageVersion(package)),
    error = function(e) status$version
  )
  status$local_sha <- tryCatch(
    installed_package_remote_sha(package),
    error = function(e) status$local_sha
  )

  reloaded <- try_reload_package_namespace(package)
  status$refresh_needed <- !isTRUE(reloaded)

  deploy_dir <- getOption("replicate_shiny.app_dir", NULL)
  if (!is.null(deploy_dir) && length(deploy_dir) == 1L && nzchar(deploy_dir) &&
      dir.exists(deploy_dir)) {
    tryCatch(
      save_local_shiny(deploy_dir),
      error = function(e) {
        warning(
          "Package updated but save_local_shiny() failed for ", deploy_dir, ": ",
          conditionMessage(e),
          call. = FALSE
        )
      }
    )
  }

  status$message <- paste0(
    package, " was updated from GitHub (", repo, "@", ref, ").",
    if (isTRUE(status$refresh_needed)) {
      " Refresh the browser; restart Shiny workers if the old build banner persists."
    } else {
      " Using the newly installed package in this session."
    }
  )
  message(status$message)
  finish(status)
}

#' Run the bundled Shiny demo app
#'
#' Launches the demo from `inst/shiny` inside the installed package. Does not
#' auto-update `replicateEverything` from GitHub (the running session already
#' uses the installed package). Interactive defaults: Live Run available;
#' feedback form off. For server deploys with feedback on, use
#' [save_local_shiny()]. A live instance is hosted at
#' \url{https://shiny2.wzb.eu/ipi/replicate/}.
#'
#' @param ... Passed to [shiny::runApp()].
#' @return The value returned by [shiny::runApp()].
#' @export
#' @examples
#' \dontrun{
#' run_shiny_app()
#' }
run_shiny_app <- function(...) {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    stop("Install the suggested package 'shiny' to run the demo app.", call. = FALSE)
  }
  if (!requireNamespace("bslib", quietly = TRUE)) {
    stop("Install the suggested package 'bslib' to run the demo app.", call. = FALSE)
  }

  app_dir <- shiny_app_dir()
  if (!nzchar(app_dir) || !file.exists(file.path(app_dir, "app.R"))) {
    stop(
      "Shiny app not found. Reinstall replicateEverything from GitHub?",
      call. = FALSE
    )
  }

  launch_wd <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  options(replicateEverything.shiny_launch_wd = launch_wd)
  monorepo <- monorepo_root_from_path(launch_wd)
  if (!is.null(monorepo)) {
    tryCatch(
      configure_local_monorepo(monorepo),
      error = function(e) {
        options(
          replicateEverything.study_folders_root = monorepo,
          replicateEverything.study_data_root = monorepo,
          replicateEverything.use_sibling_packages = TRUE
        )
      }
    )
  }

  # When launched from a saved deploy copy, load deploy-options.R then local.R
  # before app.R starts (same order as Shiny Server sourcing app.R).
  if (!identical(normalizePath(launch_wd, winslash = "/"), normalizePath(app_dir, winslash = "/"))) {
    source_shiny_deploy_config(launch_wd)
  } else {
    source_shiny_deploy_config(app_dir)
  }

  options(replicate_shiny.auto_update_replicate_everything = FALSE)
  options(replicateEverything.shiny_auto_update = FALSE)
  options(replicate_shiny.auto_install_study_packages = FALSE)
  options(replicate_shiny.hosted = FALSE)
  # Local interactive sessions keep Live Run unless the caller already set it.
  if (is.null(getOption("replicate_shiny.live_run", NULL))) {
    options(replicate_shiny.live_run = TRUE)
  }
  shiny::runApp(app_dir, ...)
}
