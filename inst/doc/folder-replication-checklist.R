## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>")

## ----eval = FALSE-------------------------------------------------------------
# library(replicateEverything)
# 
# options(
#   replicateEverything.registry_root = "../registry",
#   replicateEverything.use_sibling_packages = TRUE
# )
# 
# build_study_outputs(
#   location = ".",
#   install_deps = TRUE
# )

## ----eval = FALSE-------------------------------------------------------------
# validate_outputs(location = ".")

## ----eval = FALSE-------------------------------------------------------------
# testthat::test_dir("tests/testthat")

## ----eval = FALSE-------------------------------------------------------------
# library(replicateEverything)
# 
# list_replications("local")        # what does this study expose?
# describe_study_dag("local")       # sanity-check the parsed step DAG
# run_replication("local", "tab_1") # one light step end-to-end

## ----eval = FALSE-------------------------------------------------------------
# check_and_bake_study(
#   location = ".",
#   build_artifacts = FALSE   # already built above
# )

## ----eval = FALSE-------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")
# 
# register_study(
#   "../rep-10.1177-00491241211036161",
#   registry_root = "../registry"
# )

## ----eval = FALSE-------------------------------------------------------------
# refresh_registry("../registry")
# refresh_registry("../registry", audit = TRUE, patience = 20)

## ----eval = FALSE-------------------------------------------------------------
# testthat::test_dir("tests/testthat")

## ----eval = FALSE-------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")
# register_study("../rep-10.1177-00491241211036161", audit = TRUE)

