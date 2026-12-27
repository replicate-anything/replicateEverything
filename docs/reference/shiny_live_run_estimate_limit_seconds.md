# Default interactive Live Run estimate limit (seconds)

Reads `options(replicate_shiny.wzb_live_run_max_seconds)` (default 600).
On WZB this is a hard gate; elsewhere it is a soft warning threshold.

## Usage

``` r
shiny_live_run_estimate_limit_seconds()
```

## Value

Finite positive seconds, or `Inf` when disabled.
