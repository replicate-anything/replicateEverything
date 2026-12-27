# Shared Shiny Live Run button action

Gates (in order): `shiny_run: false`, engine Live Run policy
(`replicate_shiny.live_run_disable_engines`), padlock/hammer gap, study
compatibility, then long-run estimate. When gates pass and
`execute = TRUE`, runs leaf-only live display (`prefer = "live"`) and
resolves via
[`resolve_replication_display()`](https://replicate-anything.github.io/replicateEverything/reference/resolve_replication_display.md).

## Usage

``` r
shiny_run_action(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL,
  install_deps = FALSE,
  study_root = NULL,
  on_wzb = NULL,
  estimate_limit_seconds = NULL,
  check_compatibility = TRUE,
  execute = TRUE
)
```

## Arguments

- doi:

  Character. DOI of the paper.

- what:

  Replication identifier.

- repo:

  Optional repository slug.

- folder:

  Optional registry folder name.

- install_deps:

  Logical. Passed to live rendering.

- study_root:

  Optional local study root for audit runtime lookup.

- on_wzb:

  Whether this is a WZB Shiny host (hard estimate block). Default:
  [`shiny_running_on_wzb()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_running_on_wzb.md).

- estimate_limit_seconds:

  Interactive estimate limit; default from
  [`shiny_live_run_estimate_limit_seconds()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_estimate_limit_seconds.md).

- check_compatibility:

  Run
  [`check_study_compatibility()`](https://replicate-anything.github.io/replicateEverything/reference/check_study_compatibility.md)
  before live.

- execute:

  When `FALSE`, only evaluate gates / estimate (for Shiny modals +
  progress). When `TRUE`, also run the live replication.

## Value

List with `ok`, `ok_to_execute`, `gate`, `message`, optional live result
fields, and estimate metadata.

## Details

**Estimate gate:** when estimated runtime exceeds
[`shiny_live_run_estimate_limit_seconds()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_estimate_limit_seconds.md),
WZB sessions (`on_wzb = TRUE`) hard-block; local/non-WZB sessions get a
`long_run_warning` but may still run (soft gate).

## See also

[`shiny_display_action()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_display_action.md),
[`load_replication_for_display()`](https://replicate-anything.github.io/replicateEverything/reference/load_replication_for_display.md)
