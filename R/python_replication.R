#' Whether a replication entry runs in Python
#'
#' @inheritParams is_stata_replication
#' @return Logical.
#' @keywords internal
is_python_replication <- function(rep, paper_meta = NULL) {
  identical(replication_engine(rep, paper_meta), "python")
}

#' Candidate Python executables
#'
#' @return Character vector of paths.
#' @keywords internal
python_executable_candidates <- function() {
  bins <- c(
    Sys.getenv("PYTHON", unset = ""),
    Sys.getenv("RETICULATE_PYTHON", unset = "")
  )

  if (.Platform$OS.type == "windows") {
    py_launcher <- unname(Sys.which("py"))
    if (nzchar(py_launcher)) {
      launcher_paths <- tryCatch(
        {
          out <- system2(py_launcher, "-0p", stdout = TRUE, stderr = FALSE)
          out <- as.character(out)
          paths <- sub("^.*\\s+", "", trimws(out))
          paths <- paths[grepl("\\.exe$", paths, ignore.case = TRUE)]
          paths[file.exists(paths)]
        },
        error = function(e) character(0)
      )
      bins <- c(bins, launcher_paths)
    }
  }

  bins <- c(
    bins,
    unname(Sys.which(c("python3", "python"))),
    "C:/Python312/python.exe",
    "C:/Python311/python.exe",
    "C:/Python310/python.exe",
    "/usr/bin/python3",
    "/usr/local/bin/python3"
  )
  bins <- unique(bins[nzchar(bins)])
  bins <- bins[file.exists(bins)]
  # Windows Store aliases often appear before real installs on PATH.
  bins <- bins[!grepl("[/\\\\]WindowsApps[/\\\\]", bins, ignore.case = TRUE)]
  bins
}

#' Find a Python executable
#'
#' When \code{deps} is non-empty, prefers the first candidate that can import
#' every declared package (helps on Windows where \code{Sys.which("python")}
#' may point at a Store stub while packages live in another install).
#'
#' @param deps Optional character vector of PyPI dependency specs.
#' @return Character path.
#' @keywords internal
find_python_executable <- function(deps = NULL) {
  candidates <- python_executable_candidates()
  if (length(candidates) == 0L) {
    stop(
      "Python not found. Install Python 3.10+ and ensure it is on PATH, ",
      "or set Sys.setenv(PYTHON = '/path/to/python').",
      call. = FALSE
    )
  }
  deps <- unique(deps[nzchar(as.character(deps))])
  if (length(deps) > 0L) {
    for (cand in candidates) {
      if (length(python_missing_dependencies(cand, deps)) == 0L) {
        return(cand)
      }
    }
  }
  candidates[[1]]
}

#' Ensure Python is available
#'
#' @keywords internal
ensure_python_available <- function(rep = NULL) {
  invisible(find_python_executable())
}

#' Working directory for a Python replication run
#'
#' @inheritParams stata_run_dir
#' @keywords internal
python_run_dir <- function(rep, ctx, meta = NULL) {
  study_root <- resolve_study_folder_path(meta, ctx)
  if (is.null(study_root) || !nzchar(study_root) || !dir.exists(study_root)) {
    study_root <- tryCatch(
      ensure_study_folder_local(meta, ctx),
      error = function(e) NULL
    )
  }
  if (!is.null(study_root) && nzchar(study_root) && dir.exists(study_root)) {
    return(normalizePath(study_root, winslash = "/", mustWork = FALSE))
  }
  normalizePath(getwd(), winslash = "/", mustWork = FALSE)
}

#' Map a PyPI dependency spec to its Python import name
#'
#' Strips version specifiers, extras, and environment markers, then applies a
#' small set of well-known name overrides (e.g. \code{scikit-learn} ->
#' \code{sklearn}). Defaults to the distribution name with hyphens converted to
#' underscores.
#'
#' @param dep Character dependency spec (e.g. \code{"pandas>=1.5"}).
#' @return Character import name (may be empty).
#' @keywords internal
python_dep_import_name <- function(dep) {
  base <- trimws(as.character(dep))
  base <- sub(";.*$", "", base)
  base <- sub("\\[.*\\]", "", base)
  base <- sub("[<>=!~ ].*$", "", base)
  base <- trimws(base)
  overrides <- c(
    "scikit-learn" = "sklearn",
    "scikit-image" = "skimage",
    "imbalanced-learn" = "imblearn",
    "pillow" = "PIL",
    "opencv-python" = "cv2",
    "opencv-python-headless" = "cv2",
    "beautifulsoup4" = "bs4",
    "pyyaml" = "yaml",
    "python-dateutil" = "dateutil",
    "jupyter" = "jupyter_core"
  )
  key <- tolower(base)
  if (key %in% names(overrides)) {
    return(unname(overrides[[key]]))
  }
  gsub("-", "_", base)
}

#' Dependencies not importable by the target Python
#'
#' Probes with \code{python -c "import ..."}. Tries all imports at once first
#' (fast path when everything is already installed); only when that fails does
#' it probe each dependency individually to identify the missing ones. This lets
#' callers skip \code{pip install} entirely when packages are already present --
#' avoiding redundant local installs and spurious failures on locked-down
#' servers that forbid \code{pip}.
#'
#' @param python Path to the Python executable.
#' @param deps Character vector of PyPI dependency specs.
#' @return Character subset of \code{deps} that are not importable.
#' @keywords internal
python_missing_dependencies <- function(python, deps) {
  deps <- unique(deps[nzchar(deps)])
  if (length(deps) == 0L) {
    return(character(0))
  }
  imports <- vapply(deps, python_dep_import_name, character(1))
  keep <- nzchar(imports)
  deps <- deps[keep]
  imports <- imports[keep]
  if (length(deps) == 0L) {
    return(character(0))
  }
  quote_type <- if (.Platform$OS.type == "windows") "cmd" else "sh"
  spec_exists <- function(import_name) {
    safe <- gsub("'", "\\\\'", import_name, fixed = TRUE)
    code <- paste0(
      "import importlib.util, sys; ",
      "sys.exit(0 if importlib.util.find_spec('", safe, "') else 1)"
    )
    status <- tryCatch(
      system2(
        python,
        c("-c", shQuote(code, type = quote_type)),
        stdout = FALSE,
        stderr = FALSE
      ),
      error = function(e) 1L
    )
    identical(status, 0L) || identical(status, 0)
  }
  missing <- character(0)
  for (i in seq_along(deps)) {
    if (!spec_exists(imports[i])) {
      missing <- c(missing, deps[i])
    }
  }
  missing
}

#' Run \code{pip} and return its exit status and output
#'
#' Uses \code{stdout/stderr = TRUE}, so the return value of \code{system2()} is
#' captured output; the exit code lives in its \code{"status"} attribute.
#'
#' @param python Path to the Python executable.
#' @param args Character vector of arguments following \code{-m pip}.
#' @return List with integer \code{status} and character \code{output}.
#' @keywords internal
pip_install <- function(python, args) {
  out <- suppressWarnings(
    system2(python, c("-m", "pip", args), stdout = TRUE, stderr = TRUE)
  )
  status <- attr(out, "status")
  list(
    status = if (is.null(status)) 0L else as.integer(status),
    output = as.character(out)
  )
}

#' Declared pip packages for a Python replication run
#'
#' Merges entry-level \code{dependencies} with study-wide
#' \code{python_dependencies:} from \code{replication.yml}.
#'
#' @keywords internal
python_replication_deps <- function(rep, meta = NULL) {
  deps <- character(0)
  if (!is.null(rep$dependencies)) {
    deps <- c(deps, unlist(rep$dependencies, use.names = FALSE))
  }
  if (!is.null(meta)) {
    deps <- c(deps, study_declared_python_packages(meta))
  }
  deps <- unique(na.omit(as.character(deps)))
  deps[nzchar(deps)]
}

#' Ensure Python pip dependencies for a replication entry
#'
#' Installs packages listed under entry-level \code{dependencies} (engine
#' \code{python} only) or a \code{requirements} file path when
#' \code{install_missing = TRUE}.
#'
#' @keywords internal
ensure_python_dependencies <- function(
  replication_meta,
  paper_meta = NULL,
  ctx = NULL,
  meta = NULL,
  install_missing = FALSE
) {
  if (!identical(replication_engine(replication_meta, paper_meta), "python")) {
    return(invisible(TRUE))
  }

  req_rel <- replication_meta$requirements %|na|% NULL
  req_path <- NULL
  if (!is.null(req_rel) && nzchar(as.character(req_rel))) {
    if (!is.null(ctx)) {
      req_path <- resolve_registry_file(as.character(req_rel), ctx, meta = meta)
    } else {
      req_path <- as.character(req_rel)
    }
  }

  deps <- character(0)
  if (!is.null(replication_meta$dependencies)) {
    deps <- c(deps, unlist(replication_meta$dependencies, use.names = FALSE))
  }
  if (!is.null(meta)) {
    deps <- c(deps, study_declared_python_packages(meta))
  }
  deps <- unique(na.omit(as.character(deps)))
  deps <- deps[nzchar(deps)]

  if (length(deps) == 0 && (is.null(req_path) || !file.exists(req_path))) {
    return(invisible(TRUE))
  }

  python <- tryCatch(
    find_python_executable(deps),
    error = function(e) NULL
  )
  if (is.null(python)) {
    stop(
      "Python not found. Install Python 3.10+ and ensure it is on PATH, ",
      "or set Sys.setenv(PYTHON = '/path/to/python').",
      call. = FALSE
    )
  }

  if (length(deps) > 0L) {
    missing <- python_missing_dependencies(python, deps)
    if (length(missing) > 0L) {
      if (!isTRUE(install_missing)) {
        stop(
          "Missing Python dependencies: ",
          paste(missing, collapse = ", "),
          ".\n\n",
          maintainer_dependency_hint(),
          call. = FALSE
        )
      }
    }
  }

  if (!isTRUE(install_missing)) {
    return(invisible(TRUE))
  }

  quote_type <- if (.Platform$OS.type == "windows") "cmd" else "sh"
  err_tail <- function(output) {
    if (length(output) == 0L) {
      return("")
    }
    paste0(":\n", paste(utils::tail(output, 15L), collapse = "\n"))
  }

  if (!is.null(req_path) && file.exists(req_path)) {
    message("Installing Python requirements from ", basename(req_path), " ...")
    res <- pip_install(
      python,
      c("install", "-q", "-r", shQuote(req_path, type = quote_type))
    )
    if (!identical(res$status, 0L)) {
      stop(
        "Failed to install Python requirements from ", req_path,
        err_tail(res$output),
        call. = FALSE
      )
    }
  }

  if (length(deps) > 0L) {
    missing <- python_missing_dependencies(python, deps)
    if (length(missing) == 0L) {
      message("Python dependencies already satisfied: ", paste(deps, collapse = ", "))
    } else {
      message("Installing Python dependencies: ", paste(missing, collapse = ", "))
      res <- pip_install(python, c("install", "-q", missing))
      if (!identical(res$status, 0L)) {
        still_missing <- python_missing_dependencies(python, missing)
        if (length(still_missing) > 0L) {
          stop(
            "Failed to install Python dependencies: ",
            paste(still_missing, collapse = ", "),
            err_tail(res$output),
            call. = FALSE
          )
        }
      }
    }
  }

  invisible(TRUE)
}

#' Execute a Python script or notebook
#'
#' @param rep Replication entry.
#' @param ctx Paper context.
#' @param meta Parsed metadata.
#' @param install_deps When \code{TRUE}, install pip dependencies before running.
#' @keywords internal
run_python_replication <- function(rep, ctx, meta = NULL, install_deps = FALSE) {
  py_deps <- python_replication_deps(rep, meta)
  ensure_python_dependencies(
    rep,
    paper_meta = meta$paper %|na|% NULL,
    ctx = ctx,
    meta = meta,
    install_missing = allow_dependency_install(install_deps)
  )
  python <- find_python_executable(py_deps)
  code_rel <- as.character(rep$code %|na|% "")
  if (!nzchar(code_rel)) {
    stop("Python replication ", rep$id, " is missing a code path.", call. = FALSE)
  }
  code_path <- resolve_registry_file(code_rel, ctx, meta = meta)
  if (!file.exists(code_path)) {
    stop("Python code not found: ", code_path, call. = FALSE)
  }

  run_dir <- python_run_dir(rep, ctx, meta = meta)
  declared <- step_primary_declared_output_rels(rep)
  out_path <- if (length(declared) > 0L) declared[[1]] else NULL
  if (!is.null(out_path) && nzchar(as.character(out_path))) {
    out_path <- resolve_registry_file(as.character(out_path), ctx, meta = meta, local_only = TRUE)
    dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
    Sys.setenv(REPLICATE_PYTHON_OUTPUT = out_path)
  } else {
    Sys.setenv(REPLICATE_PYTHON_OUTPUT = "")
  }

  ext <- tolower(tools::file_ext(code_path))
  log_path <- file.path(
    run_dir,
    "outputs",
    "staging",
    paste0(as.character(rep$id), "_python.log")
  )
  dir.create(dirname(log_path), recursive = TRUE, showWarnings = FALSE)

  status <- if (ext == "ipynb") {
    run_python_notebook(python, code_path, run_dir, log_path)
  } else {
    run_python_script(python, code_path, run_dir, log_path)
  }

  if (!identical(status, 0L)) {
    log_tail <- if (file.exists(log_path)) {
      paste(tail(readLines(log_path, warn = FALSE), 20L), collapse = "\n")
    } else {
      ""
    }
    stop(
      "Python replication failed for ", rep$id,
      if (nzchar(log_tail)) paste0(":\n", log_tail) else ".",
      call. = FALSE
    )
  }

  result_path <- Sys.getenv("REPLICATE_PYTHON_OUTPUT", unset = "")
  if (nzchar(result_path) && file.exists(result_path)) {
    ext_out <- tolower(tools::file_ext(result_path))
    if (ext_out %in% c("png", "jpg", "jpeg", "gif", "svg", "pdf")) {
      return(structure(
        list(output_path = result_path, type = "image"),
        class = "python_replication_result"
      ))
    }
    if (ext_out %in% c("csv")) {
      return(structure(
        list(
          output_path = result_path,
          preview = utils::read.csv(result_path, nrows = 6L, stringsAsFactors = FALSE)
        ),
        class = "python_replication_result"
      ))
    }
    return(structure(list(output_path = result_path), class = "python_replication_result"))
  }

  log_body <- if (file.exists(log_path)) {
    paste(readLines(log_path, warn = FALSE), collapse = "\n")
  } else {
    "Python replication completed."
  }
  structure(
    list(output_path = log_path, text = log_body),
    class = "python_replication_result"
  )
}

#' @keywords internal
run_python_script <- function(python, script_path, run_dir, log_path) {
  script_path <- normalizePath(script_path, winslash = "/", mustWork = TRUE)
  quote_type <- if (.Platform$OS.type == "windows") "cmd" else "sh"
  old_root <- Sys.getenv("REPLICATE_STUDY_ROOT", unset = NA)
  on.exit({
    if (is.na(old_root)) {
      Sys.unsetenv("REPLICATE_STUDY_ROOT")
    } else {
      Sys.setenv(REPLICATE_STUDY_ROOT = old_root)
    }
  }, add = TRUE)
  Sys.setenv(REPLICATE_STUDY_ROOT = run_dir)
  if (dir.exists(run_dir)) {
    old_wd <- getwd()
    on.exit(setwd(old_wd), add = TRUE)
    setwd(run_dir)
  }
  run_processx_with_timeout(
    command = python,
    args = script_path,
    timeout = python_run_timeout_seconds(),
    stdout = log_path,
    stderr = log_path,
    wd = run_dir,
    env = study_execution_env(c(REPLICATE_STUDY_ROOT = run_dir)),
    label = "Python"
  )
}

#' Sanitize a Jupyter notebook so nbformat validation accepts it
#'
#' Older or hand-edited notebooks sometimes omit required stream-output
#' fields (notably \code{name}: \code{stdout}/\code{stderr}). Current
#' \code{nbconvert} validates the input notebook before execute and fails
#' with \code{NotebookValidationError: 'name' is a required property}.
#' Writes a sanitized copy and returns its path.
#'
#' @param notebook_path Path to the source \code{.ipynb}.
#' @param dest_path Optional destination path. Defaults to a temp file.
#' @return Character path to the sanitized notebook.
#' @keywords internal
sanitize_notebook_for_nbconvert <- function(notebook_path, dest_path = NULL) {
  notebook_path <- normalizePath(notebook_path, winslash = "/", mustWork = TRUE)
  nb <- tryCatch(
    jsonlite::fromJSON(notebook_path, simplifyVector = FALSE),
    error = function(e) {
      stop("Failed to parse notebook JSON: ", notebook_path, "\n", conditionMessage(e), call. = FALSE)
    }
  )
  cells <- nb$cells
  if (is.null(cells) || !length(cells)) {
    if (is.null(dest_path)) {
      return(notebook_path)
    }
    file.copy(notebook_path, dest_path, overwrite = TRUE)
    return(normalizePath(dest_path, winslash = "/", mustWork = FALSE))
  }
  for (i in seq_along(cells)) {
    outs <- cells[[i]]$outputs
    if (is.null(outs) || !length(outs)) {
      next
    }
    for (j in seq_along(outs)) {
      o <- outs[[j]]
      if (!identical(o$output_type, "stream")) {
        next
      }
      nm <- o$name
      if (is.null(nm) || !nzchar(as.character(nm)[[1]])) {
        o$name <- "stdout"
        outs[[j]] <- o
      }
    }
    cells[[i]]$outputs <- outs
  }
  nb$cells <- cells
  if (is.null(dest_path) || !nzchar(as.character(dest_path))) {
    dest_path <- tempfile(
      pattern = paste0(tools::file_path_sans_ext(basename(notebook_path)), "_sanitized_"),
      fileext = ".ipynb"
    )
  }
  dir.create(dirname(dest_path), recursive = TRUE, showWarnings = FALSE)
  jsonlite::write_json(
    nb,
    dest_path,
    pretty = TRUE,
    auto_unbox = TRUE,
    null = "null"
  )
  normalizePath(dest_path, winslash = "/", mustWork = TRUE)
}

#' Build \code{python -m jupyter nbconvert --execute} argv
#'
#' Always appends a non-empty notebook path ending in \code{.ipynb}. Paths are
#' shell-quoted for [system2()] (which pastes args into a shell command line).
#'
#' @param notebook_path Absolute path to the \code{.ipynb} to execute.
#' @param output_basename Output notebook filename (no directory).
#' @param output_dir Directory for the executed notebook.
#' @return Character vector of arguments following the Python executable.
#' @keywords internal
python_nbconvert_args <- function(notebook_path, output_basename, output_dir) {
  notebook_path <- as.character(notebook_path)
  if (length(notebook_path) != 1L || !nzchar(notebook_path)) {
    stop("python_nbconvert_args(): notebook_path must be a non-empty string.", call. = FALSE)
  }
  notebook_path <- normalizePath(notebook_path, winslash = "/", mustWork = TRUE)
  if (!grepl("\\.ipynb$", notebook_path, ignore.case = TRUE)) {
    stop("python_nbconvert_args(): notebook_path must end in .ipynb: ", notebook_path, call. = FALSE)
  }
  output_basename <- basename(as.character(output_basename)[[1]])
  output_dir <- normalizePath(as.character(output_dir)[[1]], winslash = "/", mustWork = FALSE)
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  quote_type <- if (.Platform$OS.type == "windows") "cmd" else "sh"
  args <- c(
    "-m", "jupyter", "nbconvert",
    "--execute",
    "--to", "notebook",
    "--output", shQuote(output_basename, type = quote_type),
    "--output-dir", shQuote(output_dir, type = quote_type),
    shQuote(notebook_path, type = quote_type)
  )
  # Guard against shQuote(NULL) -> character(0) silently dropping the notebook.
  last <- args[[length(args)]]
  stripped <- gsub("^['\"]|['\"]$", "", last)
  if (!grepl("\\.ipynb$", stripped, ignore.case = TRUE)) {
    stop(
      "python_nbconvert_args(): notebook argument missing from argv (got: ",
      last, ").",
      call. = FALSE
    )
  }
  args
}

#' @keywords internal
run_python_notebook <- function(python, notebook_path, run_dir, log_path) {
  out_nb <- file.path(
    dirname(notebook_path),
    paste0(tools::file_path_sans_ext(basename(notebook_path)), "_executed.ipynb")
  )
  # Sanitize before nbconvert: input notebooks are validated strictly and
  # fail if stream outputs omit required "name" (stdout/stderr).
  # Do NOT use <<- here: <<- skips the local binding and can leave a NULL
  # path, after which shQuote(NULL) is character(0) and drops the notebook
  # from argv (nbconvert then prints --help).
  original_nb <- normalizePath(notebook_path, winslash = "/", mustWork = TRUE)
  sanitize_tmp <- NULL
  sanitized <- tryCatch(
    sanitize_notebook_for_nbconvert(original_nb),
    error = function(e) {
      warning(
        "Notebook sanitize failed; executing original: ",
        conditionMessage(e),
        call. = FALSE
      )
      original_nb
    }
  )
  if (!identical(sanitized, original_nb)) {
    sanitize_tmp <- sanitized
  }
  on.exit({
    if (!is.null(sanitize_tmp) && file.exists(sanitize_tmp)) {
      unlink(sanitize_tmp)
    }
  }, add = TRUE)
  args <- python_nbconvert_args(
    notebook_path = sanitized,
    output_basename = basename(out_nb),
    output_dir = dirname(original_nb)
  )
  old_root <- Sys.getenv("REPLICATE_STUDY_ROOT", unset = NA)
  on.exit({
    if (is.na(old_root)) {
      Sys.unsetenv("REPLICATE_STUDY_ROOT")
    } else {
      Sys.setenv(REPLICATE_STUDY_ROOT = old_root)
    }
  }, add = TRUE)
  Sys.setenv(REPLICATE_STUDY_ROOT = run_dir)
  if (dir.exists(run_dir)) {
    old_wd <- getwd()
    on.exit(setwd(old_wd), add = TRUE)
    setwd(run_dir)
  }
  status <- run_processx_with_timeout(
    command = python,
    args = args,
    timeout = python_run_timeout_seconds(),
    stdout = log_path,
    stderr = log_path,
    wd = run_dir,
    env = study_execution_env(c(REPLICATE_STUDY_ROOT = run_dir)),
    label = "Python notebook"
  )
  # Prepend argv so failed runs that print usage/help still show what was invoked.
  if (file.exists(log_path)) {
    body <- readLines(log_path, warn = FALSE)
    writeLines(
      c(paste("python", paste(args, collapse = " ")), "", body),
      log_path
    )
  }
  if (!identical(status, 0L)) {
    return(status)
  }
  0L
}

#' Code language for Python entries
#'
#' @keywords internal
replication_code_language_python <- function() {
  "python"
}
