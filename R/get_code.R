#' Retrieve replication code for a paper
#'
#' Returns a single script suitable for the Code tab in Shiny. For Stata
#' replications, the substantive analysis from \code{stata_source} is inlined
#' after a short setup section so the script can be copied and run. When
#' \code{stata_source} is omitted but the runner calls nested \code{do} files,
#' those paths are inferred automatically (setup helpers such as
#' \code{init_study_paths.do} are skipped). R replications return the analysis
#' script only; optional \code{format_*} helpers in separate files are labeled
#' and omitted for Stata.
#'
#' Scripts keep pure \code{make_*} / \code{format_*} definitions; the package
#' orchestrates load \eqn{\rightarrow}{->} make \eqn{\rightarrow}{->} format via
#' [run_replication()] using \code{replication.yml} as the single source of truth.
#' Authors do not need an interactive \code{sys.nframe()} footer. Use
#' \code{mode = "run"} when you want script text that appends a yaml-implied
#' load \eqn{\rightarrow}{->} make \eqn{\rightarrow}{->} format expression so
#' \code{eval(parse(text = ...))} can produce the object (working directory =
#' study root).
#'
#' @param doi Character. DOI of the paper, registry handle, or local study
#'   path. Pass \code{"local"} or \code{"here"} (or omit / \code{NULL}) to
#'   read code from the study in the current working directory -- no registry
#'   lookup is needed; see [resolve_doi_input()].
#' @param what Character. Replication identifier (logical id).
#' @param language Optional \code{"R"} or \code{"stata"}.
#' @param style Display style: \code{"inline"} (default, inlines Stata sources for
#'   copy-paste) or \code{"source"} (raw runner only, for linked inspection in Shiny).
#' @param mode \code{"definitions"} (default) returns the stored script (pure
#'   function definitions). \code{"run"} appends a yaml-implied execute recipe
#'   (load \code{data:}, call \code{make_*}, pipe \code{format_*} when applicable).
#' @param repo Optional repository slug.
#' @param folder Optional registry folder name from \code{index.csv}.
#' @return A character vector of script lines, with class
#'   \code{replication_code}. Printing uses \code{cat()} so the console shows
#'   the script, not \code{[1] "line"} quotes.
#'
#' @examples
#' \dontrun{
#' head(get_code("10.1177/00491241211036161", "fig_1"))
#' get_code("10.1017/S0003055403000534", "tab_1", language = "stata")
#' get_code("10.1017/S0003055422000284", "tab_1")
#' get_code("10.1257/aer.91.5.1369", "tab_1", language = "stata")
#' get_code("rep-template", "tab_1", mode = "run")
#'
#' # setwd() to a checked-out study repo (or open its RStudio project):
#' setwd("path/to/rep-my-study")
#' head(get_code(what = "tab_1"))
#' head(get_code("local", "tab_1"))
#' head(get_code("here", "tab_1"))
#' }
#'
#' @export
get_code <- function(
  doi = NULL,
  what,
  language = NULL,
  style = c("inline", "source"),
  mode = c("definitions", "run"),
  repo = NULL,
  folder = NULL
) {
  style <- match.arg(style)
  mode <- match.arg(mode)

  doi <- prepare_doi_for_replication(doi)
  meta <- get_replication_meta(doi, repo = repo, folder = folder)
  ctx <- paper_context(doi, repo = repo, folder = folder)
  reader_root <- ctx$local_root %|na|% NULL

  rep <- find_replication_entry(meta, what, language = language)
  code_val <- as.character(rep$code[[1]] %|na|% rep$code %|na|% "")
  if (nzchar(code_val)) {
    assert_step_code_is_file(rep)
  }
  # Inherited steps live in the base study repo, not the extension.
  ctx <- step_code_context(rep, meta, ctx)
  engine <- replication_engine(rep, meta$paper)

  read_code_file <- function(path) {
    path <- assert_remote_rel_path(path)
    if (!is.null(ctx$local_root)) {
      local_code <- confine_study_rel_path(path, ctx$local_root, ctx)
      if (file.exists(local_code)) {
        return(readLines(local_code, warn = FALSE))
      }
    }

    # Code display should track GitHub main; the materialized study cache is for
    # runs (data files, Stata) and is not refreshed on every push.
    if (
      isTRUE(ctx$is_folder_study) &&
      !is.null(ctx$base_url) &&
      grepl("raw\\.githubusercontent\\.com", ctx$base_url, fixed = TRUE)
    ) {
      remote_lines <- tryCatch(
        read_lines_url(registry_url(ctx$base_url, path)),
        error = function(e) NULL
      )
      if (length(remote_lines)) {
        return(remote_lines)
      }
    }

    if (is.null(ctx$local_root) && !is.null(meta)) {
      study_root <- ensure_study_folder_local(meta, ctx)
      if (!is.null(study_root)) {
        local_code <- confine_study_rel_path(path, study_root, ctx)
        if (file.exists(local_code)) {
          return(readLines(local_code, warn = FALSE))
        }
      }
    }
    read_lines_url(registry_url(ctx$base_url, path))
  }

  if (is_stata_replication(rep, meta$paper)) {
    emit_get_code_usage_message(
      engine = engine,
      type = rep$type %|na|% NULL,
      rep = rep,
      doi = doi,
      what = what
    )
    if (identical(style, "source")) {
      return(as_replication_code(read_code_file(rep$code)))
    }
    return(as_replication_code(assemble_stata_display_code(rep, read_code_file)))
  }

  if (is_python_replication(rep, meta$paper)) {
    emit_get_code_usage_message(
      engine = "python",
      type = rep$type %|na|% NULL,
      rep = rep,
      doi = doi,
      what = what
    )
    return(as_replication_code(read_code_file(rep$code)))
  }

  lines <- read_code_file(rep$code)

  fmt_path <- format_script_path(rep, meta = meta)
  if (!is.null(fmt_path) && normalizePath(fmt_path, winslash = "/", mustWork = FALSE) !=
      normalizePath(rep$code, winslash = "/", mustWork = FALSE)) {
    fmt_lines <- read_code_file(fmt_path)
    if (length(fmt_lines)) {
      lines <- c(
        lines,
        "",
        "# --- Display formatting (optional; used by Shiny, not required to reproduce) ---",
        fmt_lines
      )
    }
  }

  study_root <- reader_root %|na|% ctx$local_root %|na|% NULL
  if (identical(mode, "run") || !is.null(study_root)) {
    rep <- rewrite_rep_paths_for_print(rep, study_root, meta)
  }

  emit_get_code_usage_message(
    engine = engine,
    type = rep$type %|na|% NULL,
    rep = rep,
    lines = lines,
    doi = doi,
    what = what
  )

  if (identical(mode, "run")) {
    lines <- prepare_get_code_for_run(
      lines,
      rep,
      meta = meta,
      study_root = study_root
    )
  }
  as_replication_code(lines)
}

#' Mark script lines so [print.replication_code()] can \code{cat()} them
#' @keywords internal
as_replication_code <- function(lines) {
  lines <- as.character(lines %|na|% character(0))
  structure(lines, class = c("replication_code", "character"))
}

#' Print replication script lines as code, not a quoted vector
#'
#' @param x A \code{replication_code} object from [get_code()].
#' @param ... Ignored.
#' @keywords internal
#' @exportS3Method print replication_code
print.replication_code <- function(x, ...) {
  if (length(x)) {
    cat(unclass(x), sep = "\n")
    cat("\n")
  }
  invisible(x)
}

#' Keep class after \code{head()} / subset so printing stays \code{cat()}
#' @keywords internal
#' @exportS3Method "[" replication_code
`[.replication_code` <- function(x, i, ...) {
  as_replication_code(NextMethod())
}

#' Noun for get_code / Code-tab run tips (table / figure / step / result)
#' @keywords internal
get_code_result_kind <- function(type = NULL) {
  type <- tolower(as.character(type %|na|% "")[[1]])
  if (identical(type, "table")) {
    "table"
  } else if (identical(type, "figure")) {
    "figure"
  } else if (nzchar(type) && !identical(type, "format")) {
    "step"
  } else {
    "result"
  }
}

#' Quoted args for run_replication / get_code examples
#' @keywords internal
get_code_tip_call_args <- function(doi = NULL, what = NULL) {
  doi_s <- trimws(as.character(doi %|na|% "")[[1]])
  what_s <- trimws(as.character(what %|na|% "")[[1]])
  list(
    doi = if (nzchar(doi_s)) shQuote(doi_s, type = "cmd") else "doi",
    what = if (nzchar(what_s)) shQuote(what_s, type = "cmd") else "what"
  )
}

#' Append ", or" / ", or:" connectors to numbered advice items
#'
#' @param items List of character vectors (one entry per numbered option).
#' @return Character vector of formatted lines (no header).
#' @keywords internal
format_get_code_advice_items <- function(items) {
  n <- length(items)
  if (!n) {
    return(character(0))
  }
  out <- character(0)
  for (i in seq_len(n)) {
    block <- as.character(items[[i]])
    if (!length(block)) {
      next
    }
    is_last <- i == n
    # Penultimate R eval(parse) option uses ", or:"; others use ", or"
    suffix <- if (is_last) {
      ""
    } else if (grepl("^evaluate yaml-driven", block[[1L]])) {
      ", or:"
    } else {
      ", or"
    }
    block[[length(block)]] <- paste0(block[[length(block)]], suffix)
    block[[1L]] <- paste0(i, ". ", block[[1L]])
    out <- c(out, block)
  }
  out
}

#' How-to-run advice shared by [get_code()] tips and the Code tab setup box
#'
#' Guidance for using the displayed script (not the package Live Run path).
#' Does not mention optional \code{sys.nframe()} script footers. Returns a
#' working-directory note plus a numbered list under \code{"To produce the
#' <kind>:"}.
#'
#' @param engine \code{"r"}, \code{"stata"}, or \code{"python"} (default \code{"r"}).
#' @param type Optional step type from yaml.
#' @param rep Optional replication / step entry (yaml-implied R recipe; Stata/Python path).
#' @param lines Optional script lines (so R tips detect generate_* names).
#' @param doi,what Optional concrete ids; placeholders when omitted.
#' @return Character vector of advice lines (no \code{get_code() returns...} preamble).
#' @keywords internal
get_code_run_advice <- function(
  engine = NULL,
  type = NULL,
  rep = NULL,
  lines = NULL,
  doi = NULL,
  what = NULL
) {
  engine <- tolower(as.character(engine %|na|% "r")[[1]])
  if (!nzchar(engine)) {
    engine <- "r"
  }
  kind <- get_code_result_kind(type)
  args <- get_code_tip_call_args(doi, what)
  get_run_call <- paste0(
    "get_code(", args$doi, ", ", args$what, ", mode = \"run\")"
  )

  code_rel <- if (!is.null(rep)) {
    as.character(rep$code[[1]] %|na|% rep$code %|na|% "")
  } else {
    ""
  }

  header <- paste0("To produce the ", kind, ":")
  wd_note <- "Set your working directory to the study repository root, then:"

  if (identical(engine, "stata")) {
    do_hint <- if (nzchar(code_rel)) {
      paste0('do "', code_rel, '"')
    } else {
      'do "path/to/script.do"'
    }
    items <- list(
      paste0("in Stata run ", do_hint),
      "paste the Stata script below into Stata."
    )
  } else if (identical(engine, "python")) {
    py_hint <- if (nzchar(code_rel)) {
      paste0('python "', code_rel, '"')
    } else {
      'python "path/to/script.py"'
    }
    items <- list(
      paste0("run ", py_hint),
      "paste the Python script below into a Python session."
    )
  } else {
    items <- list()
    recipe <- r_step_plan(rep, lines)$recipe_lines
    if (length(recipe)) {
      items <- c(
        items,
        list(c(
          "run the yaml-implied call:",
          paste0("  ", recipe)
        ))
      )
    }
    items <- c(
      items,
      list(paste0(
        "evaluate yaml-driven script text: eval(parse(text = ",
        get_run_call, "))"
      )),
      list("paste the code below into your R session.")
    )
  }

  c(header, wd_note, format_get_code_advice_items(items))
}

#' Single tip string for [get_code()] (any mode)
#'
#' Engine- and yaml-aware. Shared body from [get_code_run_advice()].
#' Multiline numbered list (blank line after the preamble).
#'
#' @inheritParams get_code_run_advice
#' @return Character scalar tip.
#' @keywords internal
get_code_usage_tip <- function(
  engine = NULL,
  type = NULL,
  rep = NULL,
  lines = NULL,
  doi = NULL,
  what = NULL
) {
  engine <- tolower(as.character(engine %|na|% "r")[[1]])
  if (!nzchar(engine)) {
    engine <- "r"
  }
  preamble <- if (identical(engine, "stata")) {
    "get_code() returns Stata script text (not R)."
  } else if (identical(engine, "python")) {
    "get_code() returns Python script text (not R)."
  } else {
    "get_code() returns R function definitions."
  }
  advice <- get_code_run_advice(
    engine = engine,
    type = type,
    rep = rep,
    lines = lines,
    doi = doi,
    what = what
  )
  paste(c(preamble, "", advice), collapse = "\n")
}

#' Usage tip printed by [get_code()] (any mode)
#'
#' @inheritParams get_code_run_advice
#' @keywords internal
emit_get_code_usage_message <- function(
  engine = NULL,
  type = NULL,
  rep = NULL,
  lines = NULL,
  doi = NULL,
  what = NULL
) {
  if (isTRUE(getOption("replicateEverything.quiet_get_code", FALSE))) {
    return(invisible(NULL))
  }
  message(get_code_usage_tip(
    engine = engine,
    type = type,
    rep = rep,
    lines = lines,
    doi = doi,
    what = what
  ))
  invisible(NULL)
}

#' Whether script lines contain an interactive sys.nframe() footer (legacy)
#' @keywords internal
has_nframe_footer <- function(lines) {
  if (!length(lines)) {
    return(FALSE)
  }
  any(grepl(
    "^\\s*if\\s*\\(\\s*sys\\.nframe\\s*\\(\\s*\\)\\s*==\\s*0",
    lines
  ))
}

#' Ungate interactive footer so eval(parse()) runs the call body (legacy)
#'
#' Prefer [assemble_get_code_run_from_yaml()] / [prepare_get_code_for_run()];
#' footers are optional and not required for Live Run.
#' @keywords internal
ungate_nframe_footer <- function(lines) {
  if (!length(lines)) {
    return(lines)
  }
  sub(
    "^(\\s*if\\s*\\()\\s*sys\\.nframe\\s*\\(\\s*\\)\\s*==\\s*0L?\\s*(\\))",
    "\\1TRUE\\2",
    lines,
    perl = TRUE
  )
}

#' Drop a previously appended yaml run section from script lines
#' @keywords internal
strip_yaml_run_section <- function(lines) {
  if (!length(lines)) {
    return(lines)
  }
  idx <- which(grepl("^\\s*# --- run \\(from replication\\.yml", lines))
  if (!length(idx)) {
    return(lines)
  }
  cut_at <- idx[[1]]
  if (cut_at > 1L && !nzchar(trimws(lines[[cut_at - 1L]]))) {
    cut_at <- cut_at - 1L
  }
  if (cut_at <= 1L) {
    return(character(0))
  }
  lines[seq_len(cut_at - 1L)]
}

#' Analysis function name defined in script lines (make_* or generate_*)
#' @keywords internal
detect_analysis_fn_name <- function(lines, what) {
  make_name <- make_function_name(what)
  if (length(lines) && any(grepl(paste0("^\\s*", make_name, "\\s*<-\\s*function\\b"), lines))) {
    return(make_name)
  }
  if (length(lines) && any(grepl("^\\s*generate_table\\s*<-\\s*function\\b", lines))) {
    return("generate_table")
  }
  if (length(lines) && any(grepl("^\\s*generate_figure\\s*<-\\s*function\\b", lines))) {
    return("generate_figure")
  }
  make_name
}

#' Format helper name from yaml or script definitions
#' @keywords internal
detect_format_fn_name <- function(rep, lines = NULL) {
  what <- as.character(rep$id[[1]] %|na|% rep$id %|na|% "")
  fmt_field <- as.character(rep$format[[1]] %|na|% rep$format %|na|% "")
  if (length(fmt_field) && nzchar(fmt_field[[1]])) {
    fmt_field <- fmt_field[[1]]
    if (!grepl("[/\\\\]|\\.R$", fmt_field, ignore.case = TRUE)) {
      return(fmt_field)
    }
  }
  if (!nzchar(what)) {
    return(NULL)
  }
  candidate <- paste0("format_", gsub("[^a-zA-Z0-9_]", "_", what))
  if (length(lines) && any(grepl(paste0("^\\s*", candidate, "\\s*<-\\s*function\\b"), lines))) {
    return(candidate)
  }
  # Format child step or yaml format: path -- still suggest format_<id> when defined later
  if (length(fmt_field) && nzchar(fmt_field[[1]])) {
    return(candidate)
  }
  NULL
}

#' Suggest a load expression for a study-root-relative data path
#' @keywords internal
suggest_data_load_expr <- function(path) {
  path <- as.character(path[[1]])
  qpath <- encodeString(path, quote = "\"")
  ext <- tolower(tools::file_ext(path))
  if (identical(ext, "csv")) {
    return(paste0("utils::read.csv(", qpath, ", stringsAsFactors = FALSE)"))
  }
  if (identical(ext, "rds")) {
    return(paste0("readRDS(", qpath, ")"))
  }
  if (identical(ext, "dta")) {
    return(paste0("haven::read_dta(", qpath, ")"))
  }
  if (identical(ext, "sav")) {
    return(paste0("haven::read_sav(", qpath, ")"))
  }
  if (ext %in% c("rda", "rdata")) {
    return(paste0(
      "local({ env <- new.env(parent = emptyenv()); ",
      "nms <- load(", qpath, ", envir = env); ",
      "if (length(nms) == 1L) env[[nms[[1]]]] else as.list(env) })"
    ))
  }
  paste0(
    "stop(\"Load data from ", path,
    " (study root as working directory), then call the analysis function\")"
  )
}

#' Formals of a function defined or aliased in script lines
#' @keywords internal
detect_script_fn_formals <- function(lines, fn_name, seen = character(0)) {
  if (!length(lines) || !nzchar(fn_name) || fn_name %in% seen) {
    return(NULL)
  }
  text <- paste(lines, collapse = "\n")
  def_pat <- paste0(
    "(?m)^\\s*", gsub("([.\\\\+*?\\[^\\]$(){}=!<>|:-])", "\\\\\\1", fn_name, perl = TRUE),
    "\\s*<-\\s*function\\s*\\(([^)]*)\\)"
  )
  m <- regexpr(def_pat, text, perl = TRUE)
  if (m[[1]] > 0L) {
    args <- sub(def_pat, "\\1", regmatches(text, m), perl = TRUE)
    args <- trimws(unlist(strsplit(args, ",", fixed = TRUE), use.names = FALSE))
    args <- args[nzchar(args)]
    args <- sub("\\s*=.*$", "", args)
    return(args)
  }
  alias_pat <- paste0(
    "(?m)^\\s*", gsub("([.\\\\+*?\\[^\\]$(){}=!<>|:-])", "\\\\\\1", fn_name, perl = TRUE),
    "\\s*<-\\s*([A-Za-z.][A-Za-z0-9._]*)\\s*$"
  )
  m <- regexpr(alias_pat, text, perl = TRUE)
  if (m[[1]] > 0L) {
    target <- sub(alias_pat, "\\1", regmatches(text, m), perl = TRUE)
    return(detect_script_fn_formals(lines, target, seen = c(seen, fn_name)))
  }
  NULL
}

#' Analysis call matching [call_analysis_function()]
#' @keywords internal
yaml_implied_analysis_call <- function(fn_name, data_paths, lines = NULL) {
  fmls <- detect_script_fn_formals(lines, fn_name)
  stems <- tools::file_path_sans_ext(basename(data_paths))
  if (length(data_paths) > 1L && length(fmls)) {
    matched <- intersect(stems, fmls)
    if (length(matched)) {
      args <- paste0(matched, " = data$", matched, collapse = ", ")
      return(paste0(fn_name, "(", args, ")"))
    }
  }
  if (!length(data_paths)) {
    if (is.null(fmls) || "data" %in% fmls || "..." %in% fmls) {
      return(paste0(fn_name, "()"))
    }
    return(paste0(fn_name, "()"))
  }
  if (is.null(fmls) || "data" %in% fmls || "..." %in% fmls) {
    return(paste0(fn_name, "(data)"))
  }
  if (length(data_paths) > 1L && length(fmls) == length(data_paths)) {
    args <- paste0("data[[", seq_along(data_paths), "]]", collapse = ", ")
    return(paste0(fn_name, "(", args, ")"))
  }
  paste0(fn_name, "()")
}

#' Relative path from one directory to a file, using forward slashes
#' @keywords internal
relative_path_from_dir <- function(from_dir, to_path) {
  from_dir <- normalizePath(from_dir, winslash = "/", mustWork = FALSE)
  to_path <- normalizePath(to_path, winslash = "/", mustWork = FALSE)
  from_parts <- strsplit(from_dir, "/", fixed = TRUE)[[1]]
  to_parts <- strsplit(to_path, "/", fixed = TRUE)[[1]]
  n <- min(length(from_parts), length(to_parts))
  i <- 1L
  while (i <= n && identical(tolower(from_parts[[i]]), tolower(to_parts[[i]]))) {
    i <- i + 1L
  }
  up <- if (i <= length(from_parts)) rep("..", length(from_parts) - i + 1L) else character(0)
  down <- if (i <= length(to_parts)) to_parts[i:length(to_parts)] else character(0)
  rel <- c(up, down)
  if (!length(rel)) {
    return(".")
  }
  paste(rel, collapse = "/")
}

#' Rewrite declared data paths that live only in an inherited base study
#' @keywords internal
rewrite_declared_paths_for_print <- function(paths, study_root, meta = NULL) {
  paths <- as.character(paths %|na|% character(0))
  if (!length(paths) || is.null(study_root) || !nzchar(study_root)) {
    return(paths)
  }
  base_root <- if (!is.null(meta)) extended_study_base_root(meta) else NULL
  vapply(paths, function(rel) {
    if (!nzchar(rel) || grepl("^[A-Za-z]:[/\\\\]|^/", rel)) {
      return(rel)
    }
    local <- file.path(study_root, rel)
    if (file.exists(local) || is.null(base_root)) {
      return(rel)
    }
    base <- file.path(base_root, rel)
    if (!file.exists(base)) {
      return(rel)
    }
    relative_path_from_dir(study_root, base)
  }, character(1), USE.NAMES = FALSE)
}

#' Copy a replication entry with print-time data paths
#' @keywords internal
rewrite_rep_paths_for_print <- function(rep, study_root, meta = NULL) {
  if (is.null(rep) || is.null(study_root)) {
    return(rep)
  }
  if (!is.null(rep$data)) {
    rep$data <- rewrite_declared_paths_for_print(
      coerce_yaml_declared_paths(rep$data),
      study_root,
      meta
    )
  }
  if (!is.null(rep$inputs)) {
    rep$inputs <- rewrite_declared_paths_for_print(
      coerce_yaml_declared_paths(rep$inputs),
      study_root,
      meta
    )
  }
  rep
}

#' Visible source() lines for yaml helpers not already sourced in the script
#' @keywords internal
helper_source_lines_for_run <- function(lines, meta = NULL, study_root = NULL) {
  if (is.null(meta)) {
    return(character(0))
  }
  declared <- meta$helpers %|na|% meta$paper$helpers %|na|% NULL
  paths <- character(0)
  if (!is.null(declared)) {
    paths <- as.character(unlist(declared, use.names = FALSE))
    paths <- paths[nzchar(paths)]
  } else if (!is.null(study_root) && file.exists(file.path(study_root, "code", "helpers.R"))) {
    paths <- "code/helpers.R"
  }
  if (!length(paths)) {
    return(character(0))
  }
  text <- paste(lines, collapse = "\n")
  missing <- paths[!vapply(paths, function(rel) {
    grepl(rel, text, fixed = TRUE)
  }, logical(1))]
  if (!length(missing)) {
    return(character(0))
  }
  c(
    "# Helpers declared in replication.yml",
    paste0("source(", encodeString(missing, quote = "\""), ")")
  )
}

#' YAML-derived R step plan shared by printed recipes, tips, and the printed check
#'
#' Returns the load / make / format recipe implied by `replication.yml`.
#' [run_replication()] executes the same YAML through the engine; it does not
#' eval this printed plan.
#'
#' @param rep Replication / step entry from yaml.
#' @param lines Optional script lines (analysis and format function names).
#' @param meta Optional study metadata (helpers).
#' @param study_root Optional study root for helper discovery.
#' @return A list with `id`, `data_paths`, `analysis_fn`, `format_fn`,
#'   `helper_source_lines`, and `recipe_lines`.
#' @keywords internal
r_step_plan <- function(rep, lines = NULL, meta = NULL, study_root = NULL) {
  empty <- list(
    id = "",
    data_paths = character(0),
    analysis_fn = NULL,
    format_fn = NULL,
    helper_source_lines = character(0),
    recipe_lines = character(0)
  )
  if (is.null(rep)) {
    return(empty)
  }
  what <- as.character(rep$id[[1]] %|na|% rep$id %|na|% "")
  if (!nzchar(what)) {
    return(empty)
  }
  fn_name <- detect_analysis_fn_name(lines, what)
  data_paths <- character(0)
  if (exists("replication_data_paths", mode = "function", inherits = TRUE)) {
    data_paths <- tryCatch(
      as.character(replication_data_paths(rep) %|na|% character(0)),
      error = function(e) character(0)
    )
  }
  if (!length(data_paths)) {
    data_paths <- unique(as.character(unlist(
      c(rep$data %|na|% list(), rep$inputs %|na|% list()),
      use.names = FALSE
    )))
    data_paths <- data_paths[nzchar(data_paths)]
  }

  load_lines <- character(0)
  if (!length(data_paths)) {
    call_line <- yaml_implied_analysis_call(fn_name, character(0), lines)
  } else if (length(data_paths) == 1L) {
    load_lines <- paste0("data <- ", suggest_data_load_expr(data_paths[[1]]))
    call_line <- yaml_implied_analysis_call(fn_name, data_paths, lines)
  } else {
    stems <- tools::file_path_sans_ext(basename(data_paths))
    loads <- vapply(data_paths, suggest_data_load_expr, character(1))
    list_lines <- paste0("  ", stems, " = ", loads)
    if (length(list_lines) > 1L) {
      list_lines[-length(list_lines)] <- paste0(list_lines[-length(list_lines)], ",")
    }
    load_lines <- c("data <- list(", list_lines, ")")
    call_line <- yaml_implied_analysis_call(fn_name, data_paths, lines)
  }

  fmt_fn <- detect_format_fn_name(rep, lines)
  if (!is.null(fmt_fn) && nzchar(fmt_fn)) {
    call_line <- paste0(call_line, " |> ", fmt_fn, "()")
  }
  list(
    id = what,
    data_paths = data_paths,
    analysis_fn = fn_name,
    format_fn = fmt_fn,
    helper_source_lines = helper_source_lines_for_run(
      lines,
      meta = meta,
      study_root = study_root
    ),
    recipe_lines = c(load_lines, call_line)
  )
}

#' Compact yaml-implied call lines (no section banner) for tips / recipes
#'
#' Shared by [emit_get_code_usage_message()] and [assemble_get_code_run_from_yaml()].
#' Built from [r_step_plan()].
#' @keywords internal
yaml_implied_call_lines <- function(rep, lines = NULL) {
  r_step_plan(rep, lines)$recipe_lines
}

#' Append a yaml-implied run expression (replication.yml is the execute recipe)
#' @keywords internal
assemble_get_code_run_from_yaml <- function(rep, lines) {
  recipe <- yaml_implied_call_lines(rep, lines)
  c(
    "",
    "# --- run (from replication.yml; working directory = study root) ---",
    recipe
  )
}

#' Make R get_code lines runnable under eval(parse()) via yaml recipe
#'
#' Always appends the yaml-implied execute recipe from [r_step_plan()].
#' Does not rely on optional \code{sys.nframe()} footers (left gated if present).
#'
#' @param lines Character. Script lines from the step file.
#' @param rep List. Replication / step entry from yaml.
#' @param meta Optional study metadata used to source declared helpers.
#' @param study_root Optional study repository root for helper discovery.
#' @keywords internal
prepare_get_code_for_run <- function(lines, rep, meta = NULL, study_root = NULL) {
  lines <- strip_yaml_run_section(lines)
  plan <- r_step_plan(rep, lines, meta = meta, study_root = study_root)
  recipe_block <- c(
    "",
    "# --- run (from replication.yml; working directory = study root) ---",
    plan$recipe_lines
  )
  c(plan$helper_source_lines, lines, recipe_block)
}

#' @keywords internal
stata_code_banner <- function(title) {
  bar <- paste(rep("=", 60L), collapse = "")
  c(paste0("* ", bar), paste0("* ", title), paste0("* ", bar))
}

#' @keywords internal
extract_stata_do_paths <- function(lines) {
  if (!length(lines)) {
    return(character())
  }
  matched <- regmatches(
    lines,
    regexec('^\\s*(?:quietly\\s+)?do\\s+"([^"]+)"', lines, perl = TRUE)
  )
  vapply(matched, function(m) if (length(m) >= 2L) m[[2L]] else "", character(1L))
}

#' @keywords internal
normalize_stata_source_path <- function(path) {
  path <- gsub("\\\\", "/", path)
  path <- sub("^\\$\\{maindir\\}/", "", path)
  sub("^\\./", "", path)
}

#' @keywords internal
is_stata_setup_do_path <- function(path) {
  base <- basename(path)
  grepl("init_study_paths|init_paths|^init_", base, ignore.case = TRUE) ||
    grepl("/helpers/init", path, ignore.case = TRUE) ||
    grepl("setup_analysis|setup_paths", base, ignore.case = TRUE)
}

#' Infer substantive Stata scripts from nested \code{do} calls in a runner.
#' @keywords internal
infer_stata_source_paths <- function(wrapper_lines) {
  paths <- extract_stata_do_paths(wrapper_lines)
  paths <- paths[nzchar(paths)]
  paths <- vapply(paths, normalize_stata_source_path, character(1L))
  paths <- paths[!vapply(paths, is_stata_setup_do_path, logical(1L))]
  unique(paths)
}

#' @keywords internal
drop_nested_stata_do_calls <- function(lines) {
  if (!length(lines)) {
    return(lines)
  }
  keep <- !grepl('^\\s*(quietly\\s+)?do\\s+"', lines, ignore.case = TRUE)
  lines[keep]
}

#' @keywords internal
drop_stata_log_directives <- function(lines) {
  if (!length(lines)) {
    return(lines)
  }
  keep <- !grepl("^\\s*(capture\\s+)?log\\s+(using|close)", lines, ignore.case = TRUE)
  keep <- keep & !grepl("^\\s*cd\\s+", lines, ignore.case = TRUE)
  lines[keep]
}

#' @keywords internal
assemble_stata_display_code <- function(rep, read_code_file) {
  wrapper_raw <- read_code_file(rep$code)

  stata_paths <- rep$stata_source %|na|% rep$stata_sources %|na|% NULL
  stata_paths <- as.character(unlist(stata_paths, use.names = FALSE))
  stata_paths <- stata_paths[nzchar(stata_paths)]
  if (!length(stata_paths)) {
    stata_paths <- infer_stata_source_paths(wrapper_raw)
  }

  wrapper <- drop_nested_stata_do_calls(wrapper_raw)

  if (!length(stata_paths)) {
    return(c(
      stata_code_banner("STATA REPLICATION -- setup and runner"),
      wrapper
    ))
  }

  source_label <- stata_paths[[1]]
  source_lines <- read_code_file(stata_paths[[1]])
  source_lines <- drop_stata_log_directives(source_lines)

  out <- c(
    stata_code_banner("STATA REPLICATION -- setup (edit maindir if needed)"),
    wrapper,
    "",
    stata_code_banner(paste0("ANALYSIS -- ", source_label)),
    source_lines
  )

  if (length(stata_paths) > 1L) {
    for (extra in stata_paths[-1L]) {
      extra_lines <- read_code_file(extra)
      extra_lines <- drop_stata_log_directives(extra_lines)
      out <- c(
        out,
        "",
        stata_code_banner(paste0("ANALYSIS -- ", extra)),
        extra_lines
      )
    }
  }

  out
}
