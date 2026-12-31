## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(eval = FALSE, purl = FALSE)


## ----eval = FALSE-------------------------------------------------------------
# # Browse the registry index
# head(load_index()[, c("doi", "title", "year")])
# 
# # Search by title keyword
# search_papers("causes")
# 
# # See what can be replicated for a paper
# list_replications("10.1177/00491241211036161")
# 
# # Run one figure or table
# run_replication("10.1177/00491241211036161", "fig_1")
# 
# # Reproduce every registered result (shared ancestors run once)
# run_replication("10.1177/00491241211036161", "everything")


## ----eval = FALSE-------------------------------------------------------------
# if (interactive()) {
#   run_shiny_app()
# }
# # save_local_shiny("/path/to/shiny/replicate")  # public default: display-only


## ----fig_1_example, echo=FALSE, fig.width=6, fig.height=4, out.width="70%", fig.align="center", eval = FALSE----
# suppressPackageStartupMessages(library(DiagrammeR))
# DiagrammeR::grViz("
# digraph {
#   Registry -> 'Study repositories'
#   'Study repositories' -> replicateEverything
#   replicateEverything -> Shiny
# }
# ")


## ----eval = FALSE-------------------------------------------------------------
# run_replication("10.1177/00491241211036161", "fig_1")


## ----eval = FALSE-------------------------------------------------------------
# run_replication("10.1177/00491241211036161", "everything")

