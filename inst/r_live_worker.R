# Killable Live Run worker. Invoked by run_live_display_in_child().
# Do not use package helpers such as %|na|% until replicateEverything is loaded.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2L) {
  stop("r_live_worker.R needs job and result paths.", call. = FALSE)
}
job <- readRDS(args[[1]])
result_path <- args[[2]]

if (!is.null(job$wd) && dir.exists(job$wd)) {
  setwd(job$wd)
}
if (is.list(job$options) && length(job$options)) {
  do.call(options, job$options)
}
options(replicateEverything.in_r_child = TRUE)
options(replicateEverything.r_live_child = FALSE)

if (!is.null(job$lib_paths) && length(job$lib_paths)) {
  .libPaths(unique(c(as.character(job$lib_paths), .libPaths())))
}

pkg_root <- job$pkg_root
if (is.null(pkg_root) || !length(pkg_root) || is.na(pkg_root[[1]])) {
  pkg_root <- ""
} else {
  pkg_root <- as.character(pkg_root[[1]])
}

# Installed packages also have an R/ directory, but only compiled lazy-load
# data. pkgload::load_all() on that tree leaves exports missing.
r_sources <- if (nzchar(pkg_root)) {
  list.files(file.path(pkg_root, "R"), pattern = "[.]R$", ignore.case = TRUE)
} else {
  character(0)
}
is_source_pkg <- nzchar(pkg_root) &&
  file.exists(file.path(pkg_root, "DESCRIPTION")) &&
  length(r_sources) > 0L

loaded <- FALSE
if (is_source_pkg && requireNamespace("pkgload", quietly = TRUE)) {
  pkgload::load_all(pkg_root, quiet = TRUE, export_all = TRUE)
  loaded <- TRUE
}
if (!loaded) {
  if (nzchar(pkg_root) && dir.exists(pkg_root)) {
    .libPaths(unique(c(dirname(pkg_root), .libPaths())))
  }
  library(replicateEverything)
}

live_fn <- get("run_live_display", envir = asNamespace("replicateEverything"))
out <- tryCatch(
  live_fn(
    doi = job$doi,
    what = job$what,
    language = job$language,
    install_deps = isTRUE(job$install_deps),
    repo = job$repo,
    folder = job$folder
  ),
  error = function(e) {
    list(ok = FALSE, error = e, source = "live")
  }
)
saveRDS(out, result_path)
