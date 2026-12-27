## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(collapse = TRUE, comment = "#>")
# pkgdown only copies images under vignettes/ or man/figures/. Prefer that path;
# fall back to inst/vignette-data/ for dev installs and CRAN vignette builds.
fig_candidates <- c(
  "figures/jiang_fig_4.png",
  "../inst/vignette-data/jiang_fig_4.png",
  "inst/vignette-data/jiang_fig_4.png",
  system.file("vignette-data", "jiang_fig_4.png", package = "replicateEverything")
)
fig_candidates <- fig_candidates[nzchar(fig_candidates) & file.exists(fig_candidates)]
fig_snapshot <- if (length(fig_candidates)) fig_candidates[[1]] else ""

## ----tldr-code, eval=FALSE----------------------------------------------------
# # Figure 4 from Jiang and Yang (2026)
# replicateEverything::run_replication(
#   doi = "10.1017/s0003055426101749",
#   what = "fig_4"
# )

## ----tldr-fig, echo=FALSE, fig.height=4.5, fig.width=10, fig.align='left', message=FALSE----
knitr::include_graphics(fig_snapshot)

## ----index-head, eval=FALSE---------------------------------------------------
# library(replicateEverything)
# head(load_index()[, c("doi", "title", "year")])

## ----basic-run, eval=FALSE----------------------------------------------------
# library(replicateEverything)
# 
# # Replicate table 1 assuming any parent steps have already been run
# run_replication(
#   doi = "10.1017/S0003055403000534",
#   what = "tab_1"
# )
# 
# # Replicate table 1 assuming no parent steps have been run
# run_replication(
#   doi = "10.1017/S0003055403000534",
#   what = "tab_1",
#   given = "nothing"
#  )
# 
# # Running step: analysis_data
# # Running step: tab_1
# 

## ----list-reps, eval=FALSE----------------------------------------------------
# list_replications("10.1017/S0003055403000534")
# # Replications: Ethnicity, Insurgency, and Civil War [10.1017/s0003055403000534]
# # id          type   engine  label
# # tab_1       table  r       Table 1
# # tab_1_stata table  stata   Table 1

## ----everything, eval=FALSE---------------------------------------------------
# run_replication("10.1017/S0003055403000534", what = "everything")

## ----get-code, eval=FALSE-----------------------------------------------------
# get_code("10.1017/S0003055403000534", "tab_1")

## ----dag, eval=FALSE----------------------------------------------------------
# describe_study_dag("10.1017/S0003055403000534")

## ----eval = FALSE-------------------------------------------------------------
# # Stata when both engines exist:
# run_replication(
#   doi = "10.1257/aer.91.5.1369",
#   what = "tab_2",
#   language = "stata"
# )

## ----audit-collection, eval=FALSE---------------------------------------------
# audit_everything(patience = 20, collections = "APSR")

## ----ai-skills, eval=FALSE----------------------------------------------------
# ai_skills()
# # folder-replication       — generic study repo (yaml maps remapped paths)
# # dataverse-to-replicate-everything — Harvard Dataverse replication deposits

