## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>", eval = FALSE)

## ----setup--------------------------------------------------------------------
# library(replicateEverything)

## -----------------------------------------------------------------------------
# idx <- load_index()
# head(idx[, c("doi", "title", "year")])

## -----------------------------------------------------------------------------
# search_papers("insurgency")

## -----------------------------------------------------------------------------
# st <- get_study("10.1017/S0003055403000534")  # Fearon & Laitin
# summary(st)
# # or: summary_study("10.1017/S0003055403000534")
# 
# # Inspect fields / filter programmatically
# st$doi
# st$languages
# st$step_counts
# st$related
# 
# # Pass DOI / handle strings into other verbs (they take character keys)
# list_replications(st$doi)
# describe_study_dag(st$doi)
# 
# # Other registry keys
# get_study("10.1017/S0003055422000284")  # Blair et al. APSR
# get_study("10.1257/aer.91.5.1369")       # Acemoglu et al. AER
# get_study("rep-template")               # handle-only template

## -----------------------------------------------------------------------------
# list_replications("10.1177/00491241211036161")
# list_replications("10.1017/S0003055422000284")

## ----eval = FALSE-------------------------------------------------------------
# setwd("path/to/rep-my-study")
# list_replications("local")

## -----------------------------------------------------------------------------
# list_replications("10.1257/aer.91.5.1369", grouped = TRUE)
# list_replications("10.1257/aer.91.5.1369", grouped = TRUE, language = "stata")

## -----------------------------------------------------------------------------
# list_replications("10.1017/s0003055426101749", include = "pipeline")

## -----------------------------------------------------------------------------
# run_replication("10.1177/00491241211036161", "fig_1")
# 
# run_replication("10.1017/S0003055403000534", "tab_1", format = TRUE)
# 
# # Blair et al. / Acemoglu et al. when both engines or Dataverse wiring matter:
# run_replication("10.1017/S0003055422000284", "tab_1")
# run_replication("10.1257/aer.91.5.1369", "tab_1", language = "stata", format = TRUE)

## -----------------------------------------------------------------------------
# run_replication("10.1177/00491241211036161", "everything")

## -----------------------------------------------------------------------------
# cat(get_code("10.1177/00491241211036161", "fig_1"), sep = "\n")
# cat(get_code("10.1017/S0003055403000534", "tab_1", language = "stata"), sep = "\n")

## -----------------------------------------------------------------------------
# describe_study_dag("10.1017/S0003055403000534")
# describe_study_dag("10.1017/S0003055422000284")

## -----------------------------------------------------------------------------
# run_shiny_app()

## -----------------------------------------------------------------------------
# save_local_shiny("/srv/shiny/replicate")

## -----------------------------------------------------------------------------
# options(
#   replicateEverything.registry_root = "/path/to/replicate_everything/registry",
#   replicateEverything.study_folders_root = "/path/to/replicate_everything",
#   replicateEverything.use_sibling_packages = TRUE
# )

## -----------------------------------------------------------------------------
# check_study_compatibility("10.1017/S0003055426101749")
# install_dependencies("10.1017/S0003055426101749")
# install_dependencies("everywhere")                  # every study in the registry
# install_dependencies("everywhere", engines = "r")   # R packages only

## -----------------------------------------------------------------------------
# build_study_outputs(".", install_deps = TRUE)

## -----------------------------------------------------------------------------
# check_and_bake_study(".", build_artifacts = TRUE)
# check_and_bake_study(".", build_artifacts = FALSE, full_replication = FALSE)

## ----eval = FALSE-------------------------------------------------------------
# list_replications("local")
# describe_study_dag("local")
# run_replication("local", "tab_1")  # one light step
# 
# check_and_bake_study(".", build_artifacts = TRUE)

## -----------------------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")
# register_study("../rep-10.1177-00491241211036161", registry_root = "../registry")
# refresh_registry("../registry")                 # light: index + seed + summary
# refresh_registry("../registry", audit = TRUE)   # also run live audit
# audit_report("../registry")                     # read-only health view

## -----------------------------------------------------------------------------
# validate_outputs(location = "../rep-10.1177-00491241211036161")
# validate_outputs("10.1177/00491241211036161", what = "everything")
# options(replicateEverything.registry_root = "../registry")
# validate_outputs(doi = "everywhere", what = "everything")

## -----------------------------------------------------------------------------
# check_and_bake_study("../rep-10.1371-journal.pone.0278337")
# check_and_bake_study("../rep-10.1371-journal.pone.0278337", full_replication = TRUE)

## -----------------------------------------------------------------------------
# audit <- audit_everything(patience = 20, dois = "10.1177/00491241211036161")
# # audit <- audit_everything(patience = 20, collections = "APSR")
# print(audit)

