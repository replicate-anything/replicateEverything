## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
`%|na|%` <- getFromNamespace("%|na|%", "replicateEverything")
knitr::opts_chunk$set(collapse = TRUE, comment = "#>")
audit_rds <- system.file(
  "vignette-data", "audit_latest.rds",
  package = "replicateEverything"
)
if (!nzchar(audit_rds) || !file.exists(audit_rds)) {
  candidates <- c(
    "inst/vignette-data/audit_latest.rds",
    "../inst/vignette-data/audit_latest.rds"
  )
  found <- candidates[file.exists(candidates)]
  audit_rds <- if (length(found)) found[[1]] else ""
}
run_live <- identical(
  tolower(Sys.getenv("REPLICATE_AUDIT_LIVE", unset = "")),
  "true"
)

## ----eval = FALSE-------------------------------------------------------------
# library(replicateEverything)
# 
# # Point at a local monorepo checkout (optional)
# options(
#   replicateEverything.registry_root = "/path/to/replicate_everything/registry",
#   replicateEverything.study_folders_root = "/path/to/replicate_everything",
#   replicateEverything.use_sibling_packages = TRUE
# )
# 
# audit <- audit_everything(patience = 20)
# print(audit)

## ----eval = FALSE-------------------------------------------------------------
# # Light refresh (no live engines)
# refresh_registry("registry")
# 
# # Light refresh + full live audit
# refresh_registry("registry", audit = TRUE, patience = 20)
# 
# # Light refresh + subset live audit
# refresh_registry("registry", audit = "10.1257/aer.91.5.1369")
# 
# # Read-only console / dataframe view
# audit_report("registry")

## ----eval = FALSE-------------------------------------------------------------
# # Full registry (every index row)
# audit <- audit_everything(patience = 20)
# 
# # Add or refresh only these DOIs / collections (upsert; others kept)
# audit <- audit_everything(patience = 30, dois = "10.1257/aer.91.5.1369")
# audit <- audit_everything(patience = 20, collections = "APSR")

## ----eval = FALSE-------------------------------------------------------------
# file.copy(
#   file.path(getOption("replicateEverything.registry_root"), "audit_latest.rds"),
#   "inst/vignette-data/audit_latest.rds",
#   overwrite = TRUE
# )

## ----eval = FALSE-------------------------------------------------------------
# # Live audit from R; store write recompiles the HTML
# audit <- audit_everything(patience = 20)
# 
# # HTML only, from saved jobs / RDS (no live run).
# # From the registry root. Do not use --output-dir docs: Quarto recreates
# # that folder and deletes docs/index.html. Render beside the qmd, then
# # copy into docs/ (GitHub Pages publishes docs/ at the site root).
# #   quarto render audit_everything.qmd -P refresh:false
# #   copy audit_everything.html docs/audit_everything.html
# quarto::quarto_render(
#   audit_everything_qmd(),
#   execute_params = list(refresh = FALSE)
# )

## ----load-audit---------------------------------------------------------------
audit <- if (run_live) {
  tryCatch({
    monorepo <- Sys.getenv("REPLICATE_MONOREPO", unset = "")
    if (!nzchar(monorepo)) {
      parent <- normalizePath(
        file.path(find.package("replicateEverything"), "..", ".."),
        mustWork = FALSE
      )
      if (file.exists(file.path(parent, "registry", "index.csv"))) {
        monorepo <- parent
      }
    }
    if (nzchar(monorepo)) {
      options(
        replicateEverything.registry_root = file.path(monorepo, "registry"),
        replicateEverything.study_folders_root = monorepo,
        replicateEverything.use_sibling_packages = TRUE
      )
    }
    audit_everything(patience = 20, verbose = FALSE)
  }, error = function(e) {
    message("Live audit skipped: ", conditionMessage(e))
    NULL
  })
} else {
  NULL
}

if (is.null(audit) && nzchar(audit_rds) && file.exists(audit_rds)) {
  audit <- readRDS(audit_rds)
}
if (is.null(audit)) {
  stop("No audit results available.")
}
sm <- audit$summary
results <- audit$results

## ----pass-rate----------------------------------------------------------------
attempted <- sm$runs - (sm$skipped %|na|% 0L)
if (attempted > 0) {
  pct <- round(100 * sm$success / attempted, 1)
  cat(sprintf("**Pass rate (excluding skipped):** %s%%\n", pct))
}

## ----by-study, results = "asis"-----------------------------------------------
if (!"skipped" %in% names(results)) {
  results$skipped <- FALSE
}
studies <- unique(results$title)
for (study in studies) {
  cat("\n\n#### ", study, "\n\n", sep = "")
  sub <- results[results$title == study, , drop = FALSE]
  sub$status <- replicateEverything:::audit_result_status(
    sub$success, sub$timed_out, sub$skipped
  )
  sub$seconds <- ifelse(is.na(sub$seconds), NA, round(sub$seconds, 2))
  show <- sub[, c(
    "object_label", "object", "engine", "status", "seconds", "error_snippet"
  )]
  names(show) <- c("Object", "ID", "Engine", "Status", "Seconds", "Error")
  print(knitr::kable(show, row.names = FALSE))
}

## ----failures-----------------------------------------------------------------
if (!"skipped" %in% names(results)) {
  results$skipped <- FALSE
}
fails <- results[results$success %in% FALSE & !results$skipped %in% TRUE, , drop = FALSE]
if (nrow(fails) == 0) {
  cat("All recorded runnable jobs succeeded (or were skipped).\n")
} else {
  fails$seconds <- ifelse(is.na(fails$seconds), NA, round(fails$seconds, 2))
  fails$status <- replicateEverything:::audit_result_status(
    fails$success, fails$timed_out, fails$skipped
  )
  show <- fails[, c(
    "title", "object_label", "object", "engine",
    "status", "seconds", "error_snippet"
  )]
  names(show) <- c(
    "Study", "Object", "ID", "Engine", "Status", "Seconds", "Error"
  )
  knitr::kable(show, row.names = FALSE)
}

## ----skips--------------------------------------------------------------------
if (!"skipped" %in% names(results)) {
  results$skipped <- FALSE
}
skips <- results[results$skipped %in% TRUE, , drop = FALSE]
if (nrow(skips) == 0) {
  cat("No steps were skipped as incomplete / unavailable.\n")
} else {
  skips$status <- "Skipped"
  show <- skips[, c(
    "title", "object_label", "object", "engine", "status", "error_snippet"
  )]
  names(show) <- c(
    "Study", "Object", "ID", "Engine", "Status", "Reason"
  )
  knitr::kable(show, row.names = FALSE)
}

## ----eval = FALSE-------------------------------------------------------------
# Sys.setenv(REPLICATE_AUDIT_LIVE = "true")
# options(
#   replicateEverything.registry_root = "/path/to/replicate_everything/registry",
#   replicateEverything.study_folders_root = "/path/to/replicate_everything",
#   replicateEverything.use_sibling_packages = TRUE
# )
# audit <- audit_everything(patience = 20)
# # Prefer the registry portfolio RDS (derived from audit_jobs.csv), not a
# # filtered in-memory return value:
# file.copy(
#   file.path(getOption("replicateEverything.registry_root"), "audit_latest.rds"),
#   "inst/vignette-data/audit_latest.rds",
#   overwrite = TRUE
# )
# 
# # Full HTML report: quarto render audit_everything.qmd (in the registry repo)

## ----eval = FALSE-------------------------------------------------------------
# refresh_registry("../registry")                      # light
# refresh_registry("../registry", audit = TRUE, patience = 20)
# audit_report("../registry")

