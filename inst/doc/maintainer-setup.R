## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>", eval = FALSE)

## -----------------------------------------------------------------------------
# check_study_compatibility("10.1017/S0003055426101749")

## -----------------------------------------------------------------------------
# install_dependencies("10.1017/S0003055426101749")
# install_dependencies("10.1371/journal.pone.0278337")
# install_dependencies("path/to/study-repo")

## -----------------------------------------------------------------------------
# build_study_outputs("path/to/study", install_deps = TRUE)

## -----------------------------------------------------------------------------
# install_dependencies("everywhere")

## -----------------------------------------------------------------------------
# install_dependencies("everywhere", engines = "r")

## -----------------------------------------------------------------------------
# maintainer_dependency_hint("10.1017/S0003055426101749")

## -----------------------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")

## -----------------------------------------------------------------------------
# register_study(
#   "../rep-10.1177-00491241211036161",
#   registry_root = "../registry",
#   audit = TRUE
# )

## -----------------------------------------------------------------------------
# refresh_registry("../registry")

## -----------------------------------------------------------------------------
# refresh_registry("../registry", audit = TRUE, patience = 20)
# refresh_registry("../registry", audit = "10.1177/00491241211036161")

## -----------------------------------------------------------------------------
# validate_outputs(location = "../rep-10.1177-00491241211036161")
# validate_outputs("10.1177/00491241211036161", what = "everything")

## -----------------------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")
# validate_outputs(doi = "everywhere", what = "everything")

