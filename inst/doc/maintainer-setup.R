## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>", eval = FALSE, purl = FALSE)


## ----eval = FALSE-------------------------------------------------------------
# check_study_compatibility("10.1017/S0003055426101749")


## ----eval = FALSE-------------------------------------------------------------
# install_dependencies("10.1017/S0003055426101749", engines = "r")
# install_dependencies("10.1371/journal.pone.0278337", engines = "r")
# # install_dependencies("path/to/study-repo")


## ----eval = FALSE-------------------------------------------------------------
# # build_study_outputs("path/to/study", install_deps = TRUE)


## ----eval = FALSE-------------------------------------------------------------
# install_dependencies("everywhere", engines = "r")


## ----eval = FALSE-------------------------------------------------------------
# install_dependencies("everywhere", engines = "r")


## ----eval = FALSE-------------------------------------------------------------
# maintainer_dependency_hint("10.1017/S0003055426101749")


## ----eval = FALSE-------------------------------------------------------------
# options(replicateEverything.registry_root = "../registry")


## ----eval = FALSE-------------------------------------------------------------
# # register_study(
# #   "../rep-10.1177-00491241211036161",
# #   registry_root = "../registry",
# #   audit = TRUE
# # )


## ----eval = FALSE-------------------------------------------------------------
# # refresh_registry("../registry")


## ----eval = FALSE-------------------------------------------------------------
# # refresh_registry("../registry", audit = TRUE, patience = 20)
# # refresh_registry("../registry", audit = "10.1177/00491241211036161")


## ----eval = FALSE-------------------------------------------------------------
# # validate_outputs(location = "../rep-10.1177-00491241211036161")
# # validate_outputs("10.1177/00491241211036161", what = "everything")


## ----eval = FALSE-------------------------------------------------------------
# # options(replicateEverything.registry_root = "../registry")
# # validate_outputs(doi = "everywhere", what = "everything")

