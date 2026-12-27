# Call a make\_\* / analysis function with optional loaded data

Passes `data` only when the function has a `data` formal or `...`.
Transform steps often list `inputs:` for DAG / docs while defining
`make_*()` with no data argument (e.g. sourcing author scripts that read
paths themselves). Blindly calling `fn(data)` then fails with
`unused argument (data)`.

## Usage

``` r
call_analysis_function(fn, data = NULL)
```

## Arguments

- fn:

  Analysis function.

- data:

  Loaded replication data (or `NULL`).
