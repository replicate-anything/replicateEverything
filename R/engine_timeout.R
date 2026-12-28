#' Killable child-process timeouts for Live Run engines
#'
#' @name engine_timeout
#' @keywords internal
NULL

#' Python Live Run timeout in seconds
#' @keywords internal
python_run_timeout_seconds <- function() {
  val <- suppressWarnings(
    as.numeric(getOption("replicateEverything.python_timeout", 900))[1]
  )
  if (length(val) != 1L || is.na(val) || val < 0) {
    return(900)
  }
  val
}

#' R Live Run timeout in seconds
#' @keywords internal
r_run_timeout_seconds <- function() {
  val <- suppressWarnings(
    as.numeric(getOption("replicateEverything.r_timeout", 900))[1]
  )
  if (length(val) != 1L || is.na(val) || val < 0) {
    return(900)
  }
  val
}

#' Whether Live Run should execute R steps in a killable child
#' @keywords internal
r_live_child_enabled <- function() {
  if (isTRUE(getOption("replicateEverything.in_r_child", FALSE))) {
    return(FALSE)
  }
  opt <- getOption("replicateEverything.r_live_child", NULL)
  if (!is.null(opt)) {
    return(isTRUE(opt))
  }
  requireNamespace("processx", quietly = TRUE)
}

#' Package root used to reload replicateEverything in a Live Run child
#' @keywords internal
r_live_package_root <- function() {
  ns <- tryCatch(asNamespace("replicateEverything"), error = function(e) NULL)
  if (is.null(ns)) {
    return("")
  }
  path <- tryCatch(getNamespaceInfo(ns, "path"), error = function(e) "")
  as.character(path[[1]] %|na|% "")
}

#' Run an R expression with a wall-time cap
#'
#' In-process fallback when a child process is not used. \code{setTimeLimit}
#' cannot kill a hung native call; Live Run prefers [run_live_display_in_child()].
#'
#' @keywords internal
with_r_run_timeout <- function(expr, timeout = r_run_timeout_seconds()) {
  timeout <- as.numeric(timeout[[1]] %|na|% 0)
  if (!is.finite(timeout) || timeout <= 0) {
    return(force(expr))
  }
  timeout_msg <- paste0(
    "R did not finish within ", timeout,
    " seconds. The run was stopped so the session can continue."
  )
  started <- proc.time()[["elapsed"]]
  clear_time_limit <- function() {
    setTimeLimit(cpu = Inf, elapsed = Inf, transient = TRUE)
  }
  setTimeLimit(elapsed = timeout, transient = TRUE)
  on.exit(clear_time_limit(), add = TRUE)
  result <- tryCatch(
    force(expr),
    error = function(e) {
      msg <- conditionMessage(e)
      if (grepl("elapsed time limit|cpu time limit", msg, ignore.case = TRUE)) {
        clear_time_limit()
        stop(timeout_msg, call. = FALSE)
      }
      stop(e)
    }
  )
  # Unix setTimeLimit does not interrupt Sys.sleep(); still fail closed if
  # the expression returned after the wall-time cap. Clear the limit first so
  # the timeout error itself is not replaced by "reached elapsed time limit".
  clear_time_limit()
  if ((proc.time()[["elapsed"]] - started) > timeout) {
    stop(timeout_msg, call. = FALSE)
  }
  result
}

#' Run Shiny Live Run in a killable R child process
#' @keywords internal
run_live_display_in_child <- function(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
) {
  timeout <- r_run_timeout_seconds()
  worker <- system.file("r_live_worker.R", package = "replicateEverything")
  if (!nzchar(worker) || !file.exists(worker)) {
    pkg_root <- r_live_package_root()
    worker <- file.path(pkg_root, "inst", "r_live_worker.R")
  }
  if (!file.exists(worker)) {
    return(NULL)
  }
  rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  if (!file.exists(rscript)) {
    rscript <- Sys.which("Rscript")
  }
  if (!nzchar(rscript) || !file.exists(rscript)) {
    return(NULL)
  }

  job_path <- tempfile("r-live-job-", fileext = ".rds")
  result_path <- tempfile("r-live-result-", fileext = ".rds")
  on.exit(unlink(c(job_path, result_path)), add = TRUE)
  opt_names <- grep("^(replicateEverything|replicate_shiny)\\.", names(options()), value = TRUE)
  job <- list(
    doi = doi,
    what = what,
    language = language,
    install_deps = install_deps,
    repo = repo,
    folder = folder,
    pkg_root = r_live_package_root(),
    wd = getwd(),
    lib_paths = .libPaths(),
    options = options()[opt_names]
  )
  saveRDS(job, job_path)

  log <- tempfile("r-live-", fileext = ".log")
  on.exit(unlink(log), add = TRUE)
  status <- tryCatch(
    run_processx_with_timeout(
      command = rscript,
      args = c("--vanilla", worker, job_path, result_path),
      timeout = timeout,
      stdout = log,
      stderr = log,
      wd = getwd(),
      env = study_execution_env(),
      label = "R"
    ),
    error = function(e) e
  )
  if (file.exists(log)) {
    lines <- readLines(log, warn = FALSE)
    for (ln in lines) {
      if (nzchar(ln)) {
        message(ln)
      }
    }
  }
  if (inherits(status, "error")) {
    stop(status)
  }
  if (!file.exists(result_path)) {
    detail <- if (file.exists(log)) paste(readLines(log, warn = FALSE), collapse = "\n") else ""
    stop(
      "R Live Run child produced no result.",
      if (nzchar(detail)) paste0("\n", detail) else "",
      call. = FALSE
    )
  }
  readRDS(result_path)
}

#' Run a command with processx and kill the child on timeout
#'
#' Falls back to \code{system2()} when \pkg{processx} is missing (no kill).
#'
#' @param command Executable.
#' @param args Character vector of arguments.
#' @param timeout Seconds; \code{0} or negative means no limit.
#' @param stdout,stderr processx / system2 destinations.
#' @param wd Working directory.
#' @param env Named environment vector; secrets should already be stripped.
#' @param label Engine label for the timeout error.
#' @return Integer exit status.
#' @keywords internal
run_processx_with_timeout <- function(
  command,
  args,
  timeout = 900,
  stdout = "|",
  stderr = "|",
  wd = NULL,
  env = NULL,
  label = "Process"
) {
  timeout <- as.numeric(timeout[[1]] %|na|% 0)
  use_timeout <- is.finite(timeout) && timeout > 0
  if (is.null(env)) {
    env <- study_execution_env()
  }
  if (requireNamespace("processx", quietly = TRUE)) {
    proc_args <- list(
      command = command,
      args = args,
      stdout = stdout,
      stderr = stderr,
      env = env,
      wd = wd
    )
    if (.Platform$OS.type == "windows") {
      proc_args$windows_hide <- TRUE
    }
    proc <- do.call(processx::process$new, proc_args)
    if (isTRUE(use_timeout)) {
      proc$wait(timeout = as.integer(timeout * 1000))
      if (proc$is_alive()) {
        proc$kill()
        stop(
          label, " did not finish within ", timeout,
          " seconds. The run was stopped so the session can continue.",
          call. = FALSE
        )
      }
    } else {
      proc$wait()
    }
    status <- proc$get_exit_status()
    return(if (is.null(status)) 1L else as.integer(status))
  }
  sys_args <- list(
    command = command,
    args = args,
    stdout = stdout,
    stderr = stderr,
    wait = TRUE,
    env = paste(paste0(names(env), "=", env), collapse = "\n")
  )
  as.integer(do.call(system2, sys_args))
}
