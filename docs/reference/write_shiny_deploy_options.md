# Write deploy-options.R for a Shiny deploy directory

Sets `options(replicate_shiny.live_run = ...)` and feedback options when
the deployed `app.R` starts (always overwritten on deploy, like
`BUNDLE_SHA`). Does **not** require `local.R`; if present, `local.R` is
sourced afterward and may override.

## Usage

``` r
write_shiny_deploy_options(
  dest,
  live_run = FALSE,
  live_run_disable_engines = character(0),
  feedback_enabled = TRUE,
  feedback_file = SHINY_FEEDBACK_DEFAULT_FILE,
  wzb_live_run_max_seconds = 600,
  package = "replicateEverything"
)
```

## Arguments

- dest:

  Deploy directory.

- live_run:

  If `TRUE`, enable Live Run; if `FALSE`, display-only.

- live_run_disable_engines:

  Character vector of engines whose Live Run controls are greyed out
  even when `live_run = TRUE` (e.g. `c("stata", "python")`). Default
  none.

- feedback_enabled:

  If `TRUE`, enable in-app feedback form and server-side CSV logging.

- feedback_file:

  Relative or absolute feedback CSV path.

- wzb_live_run_max_seconds:

  Max estimated live-run duration allowed on the WZB Shiny host before
  the app politely asks users to run locally. Default `600` seconds (10
  minutes). Set `Inf` to disable.

## Value

Invisibly, a list with `live_run`, `feedback_enabled`, and
`feedback_file`.

## Details

For hosts with R but not Stata/Python (e.g. WZB), keep `live_run = TRUE`
and pass `live_run_disable_engines = c("stata", "python")` so R Live Run
stays available. Local full-stack deploys leave
`live_run_disable_engines` empty.
