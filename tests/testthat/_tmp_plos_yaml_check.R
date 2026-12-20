pkg <- "C:/WZB Dropbox/Macartan Humphreys/5_github/replicate_everything/replicateEverything"
study <- "C:/WZB Dropbox/Macartan Humphreys/5_github/replicate_everything/rep-10.1371-journal.pone.0278337"
registry <- "C:/WZB Dropbox/Macartan Humphreys/5_github/replicate_everything/registry"
suppressPackageStartupMessages(devtools::load_all(pkg, quiet = TRUE))
options(
  replicateEverything.registry_root = registry,
  replicateEverything.study_folders_root = dirname(study)
)

built <- tryCatch(
  build_study_outputs(study, install_deps = FALSE, force_prep = TRUE),
  error = function(e) e
)
if (inherits(built, "error")) {
  cat("bake=ERROR ", conditionMessage(built), "\n", sep = "")
} else {
  cat("bake=OK\n")
}

chk <- check_and_bake_study(
  study,
  build_artifacts = FALSE,
  install_deps = FALSE,
  full_replication = FALSE
)
cat("check_ok=", isTRUE(chk$ok), "\n", sep = "")
fails <- chk$checks[!chk$checks$passed, , drop = FALSE]
if (nrow(fails)) {
  cat("failed_checks=", paste(fails$check, collapse = ", "), "\n", sep = "")
  cat(paste(fails$check, fails$message, sep = ": ", collapse = "\n"), "\n")
} else {
  cat("failed_checks=none\n")
}
cat("prep_rds=", file.exists(file.path(study, "outputs", "prep_data_tab_2.rds")), "\n", sep = "")
