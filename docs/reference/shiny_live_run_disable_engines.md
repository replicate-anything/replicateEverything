# Engines with Live Run disabled in this Shiny deployment

Reads `options(replicate_shiny.live_run_disable_engines)`. Default is no
engine-specific disable (`character(0)`). Tokens are normalized with
[`normalize_shiny_live_run_engine()`](https://replicate-anything.github.io/replicateEverything/reference/normalize_shiny_live_run_engine.md).
Typical WZB server config:
`options(replicate_shiny.live_run_disable_engines = c("stata", "python"))`
with `replicate_shiny.live_run = TRUE` so R steps remain runnable.

## Usage

``` r
shiny_live_run_disable_engines()
```

## Value

Character vector of disabled engine tokens.

## See also

[`shiny_live_run_for_engine()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_for_engine.md),
[`write_shiny_deploy_options()`](https://replicate-anything.github.io/replicateEverything/reference/write_shiny_deploy_options.md)
