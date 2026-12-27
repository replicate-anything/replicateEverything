# Engines whose Live Run is currently off

When global Live Run is disabled, every engine the app can run is off
(`r`, `stata`, `python`, `mathematica`, plus any extra tokens in
[`shiny_live_run_disable_engines()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_live_run_disable_engines.md)).
When global Live Run is on, this is the disable-engines list (WZB
typically `c("stata", "python")`).

## Usage

``` r
shiny_live_run_banner_disabled_engines()
```

## Value

Character vector of engine tokens.
