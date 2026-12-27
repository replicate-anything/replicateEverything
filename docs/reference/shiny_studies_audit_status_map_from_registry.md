# Load a per-study audit status map from registry artifacts (read-only)

Prefer `audit_jobs.csv`; falls back to `audit_latest.rds`\$results.
Never re-runs audits.

## Usage

``` r
shiny_studies_audit_status_map_from_registry(registry_root = NULL)
```

## Arguments

- registry_root:

  Optional registry checkout.

## Value

Named list from
[`shiny_studies_audit_status_map()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_studies_audit_status_map.md).
