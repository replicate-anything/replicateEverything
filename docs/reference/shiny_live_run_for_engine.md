# Whether Live Run is allowed for a given engine

Requires the global
[`shiny_live_run_enabled()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_enabled.md)
switch and that `engine` is not listed in
[`shiny_live_run_disable_engines()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_disable_engines.md).

## Usage

``` r
shiny_live_run_for_engine(engine = NULL)
```

## Arguments

- engine:

  Engine / language token (default `"r"`).

## Value

Logical scalar.
