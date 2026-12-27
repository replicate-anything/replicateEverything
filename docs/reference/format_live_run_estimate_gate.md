# User-facing message when a Live Run estimate exceeds the interactive limit

User-facing message when a Live Run estimate exceeds the interactive
limit

## Usage

``` r
format_live_run_estimate_gate(estimate_seconds, limit_seconds, block = FALSE)
```

## Arguments

- estimate_seconds:

  Estimated completion seconds.

- limit_seconds:

  Interactive limit seconds.

- block:

  When `TRUE`, copy asks the user to run locally (WZB). When `FALSE`,
  warns but allows continuing locally.

## Value

Character scalar.
