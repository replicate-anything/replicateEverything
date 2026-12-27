# Whether the Shiny app allows live replication runs

Reads `options(replicate_shiny.live_run)`; default `TRUE` for local
[`run_shiny_app()`](https://replicate-anything.github.io/replicateEverything/reference/run_shiny_app.md)
sessions. Public
[`save_local_shiny()`](https://replicate-anything.github.io/replicateEverything/reference/save_local_shiny.md)
deploys write `live_run = FALSE` unless the host opts in. This is the
global switch. Prefer
[`shiny_live_run_for_engine()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_for_engine.md)
when deciding whether a specific step's Run control should be active –
deployments can leave Live Run on for R while disabling Stata/Python via
`options(replicate_shiny.live_run_disable_engines = c("stata", "python"))`.

## Usage

``` r
shiny_live_run_enabled()
```

## Value

Logical scalar.

## See also

[`shiny_live_run_for_engine()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_for_engine.md),
[`shiny_live_run_disable_engines()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_disable_engines.md)
