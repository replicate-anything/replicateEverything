# Whether Shiny Live Run is allowed for a step

Reads yaml `shiny_run:` (default `TRUE`). When `false`, the Shiny app
greys out / disables Live Run for that step only. Display of baked
sinks, the Code tab, and package APIs
([`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md),
bake, audit) are unchanged. Do **not** use `incomplete: true` for this
purpose – that also skips package Run / audit.

## Usage

``` r
step_shiny_run_enabled(entry)
```

## Arguments

- entry:

  Step list (yaml entry or Shiny row fields as a list).

## Value

Logical; `TRUE` when Live Run should be offered.
