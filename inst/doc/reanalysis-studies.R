## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>")

## ----eval = FALSE-------------------------------------------------------------
# library(replicateEverything)
# configure_local_monorepo()
# 
# # Base study (once)
# run_replication("10.1017/S0003055403000534", "analysis_data", given = "nothing")
# 
# # Reanalysis (uses base analysis_data outputs)
# run_replication(
#   "rep-10.1017-S0003055403000534--alt-1",
#   "tab_1",
#   given = "parents"
# )

## ----eval = FALSE-------------------------------------------------------------
# run_replication("rep-10.1017-S0003055403000534--alt-1", "tab_1")

## ----eval = FALSE-------------------------------------------------------------
# check_and_bake_study("rep-10.1017-S0003055403000534--alt-1")

