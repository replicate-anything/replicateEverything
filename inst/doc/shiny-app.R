## ----include = FALSE----------------------------------------------------------
library(replicateEverything)
knitr::opts_chunk$set(eval = FALSE)

## -----------------------------------------------------------------------------
# # install.packages("remotes")
# remotes::install_github("replicate-anything/replicateEverything")

## -----------------------------------------------------------------------------
# install.packages(c("shiny", "bslib", "shinyWidgets"))

## -----------------------------------------------------------------------------
# library(replicateEverything)
# run_shiny_app()

## -----------------------------------------------------------------------------
# options(
#   replicateEverything.registry_root = "/path/to/registry",
#   replicate_shiny.auto_update_replicate_everything = FALSE
# )

## -----------------------------------------------------------------------------
# library(replicateEverything)
# save_local_shiny("/srv/shiny/replicate")

## -----------------------------------------------------------------------------
# save_local_shiny("/srv/shiny/replicate")
# # same as:
# save_local_shiny("/srv/shiny/replicate", live_run = FALSE)

## -----------------------------------------------------------------------------
# save_local_shiny("/srv/shiny/replicate", live_run = TRUE)

## -----------------------------------------------------------------------------
# save_local_shiny(
#   "/srv/shiny/replicate",
#   live_run = TRUE,
#   live_run_disable_engines = c("stata", "python")
# )

## -----------------------------------------------------------------------------
# # 1. Install into the library Shiny actually uses
# .libPaths()
# remotes::install_github(
#   "replicate-anything/replicateEverything",
#   upgrade = "never",
#   force = TRUE
# )
# library(replicateEverything)
# 
# # 2. Verify the installed build before copying app.R
# package_deploy_diagnostics()  # or pass your deploy path explicitly
# 
# # 3. Materialize app.R + www/ + BUNDLE_SHA + deploy-options.R
# save_local_shiny("/srv/shiny/replicate")
# 
# # 4. Confirm bundle matches package
# package_deploy_diagnostics("/srv/shiny/replicate")

## -----------------------------------------------------------------------------
# replicateEverything::package_deploy_diagnostics("/srv/shiny/replicate")

## -----------------------------------------------------------------------------
# options(
#   replicateEverything.registry_root = "/path/to/registry",
#   replicate_shiny.auto_update_replicate_everything = FALSE,
#   replicate_shiny.auto_install_study_packages = FALSE
# )

