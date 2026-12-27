# Estimate seconds for a Live Run from an audit runtime row

Uses observed elapsed time for that exhibit/engine: registry audit
`seconds` and/or last successful bake. When the audit timed out, prefers
last successful bake duration. The audit patience / `timeout_seconds`
cap is not treated as a completion estimate. Returns `NA_real_` when no
observed runtime is known.

## Usage

``` r
shiny_runtime_estimate_seconds(rt)
```

## Arguments

- rt:

  List from
  [`lookup_replication_audit_runtime()`](https://replicate-anything.github.io/replicateEverything/reference/lookup_replication_audit_runtime.md)
  (or `NULL`).

## Value

Numeric scalar seconds, or `NA_real_`.
