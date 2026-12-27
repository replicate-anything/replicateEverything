## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
`%|na|%` <- getFromNamespace("%|na|%", "replicateEverything")
knitr::opts_chunk$set(collapse = TRUE, comment = "#>")

## ----eval = FALSE-------------------------------------------------------------
# library(replicateEverything)
# 
# find_stata_executable()

## ----eval = FALSE-------------------------------------------------------------
# options(replicateEverything.stata_executable = "C:/Program Files/Stata18/StataMP-64.exe")
# # macOS example:
# # options(replicateEverything.stata_executable = "/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp")

## ----eval = FALSE-------------------------------------------------------------
# options(
#   replicateEverything.registry_root = "/path/to/replicate_everything/registry",
#   replicateEverything.study_folders_root = "/path/to/replicate_everything",
#   replicateEverything.use_sibling_packages = TRUE
# )
# 
# # Table 1 in R (default when both engines exist)
# run_replication("10.1257/aer.91.5.1369", "tab_1")
# 
# # Same table in Stata
# run_replication("10.1257/aer.91.5.1369", "tab_1", language = "stata", format = TRUE)
# 
# # Legacy suffixed ids still work
# run_replication("10.1257/aer.91.5.1369", "tab_1_stata", format = TRUE)

## ----eval = FALSE-------------------------------------------------------------
# reps <- list_replications("10.1257/aer.91.5.1369")
# table(vapply(reps, function(x) x$engine %|na|% "r", character(1)))

## ----eval = FALSE-------------------------------------------------------------
# cat(get_code("10.1257/aer.91.5.1369", "tab_1_stata"), sep = "\n")

## ----acemoglu-tab1, eval = FALSE----------------------------------------------
# library(replicateEverything)
# 
# # Optional: local monorepo + Stata path
# options(
#   replicateEverything.registry_root = "c:/path/to/replicate_everything/registry",
#   replicateEverything.study_folders_root = "c:/path/to/replicate_everything",
#   replicateEverything.use_sibling_packages = TRUE,
#   replicateEverything.stata_executable = "C:/Program Files/Stata18/StataMP-64.exe"
# )
# 
# # R translation
# run_replication("10.1257/aer.91.5.1369", "tab_1", format = TRUE)
# 
# # Original Stata (when Stata is installed)
# run_replication("10.1257/aer.91.5.1369", "tab_1_stata", format = TRUE)

