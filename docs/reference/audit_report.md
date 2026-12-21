# Read-only portfolio view of registry audit health

Loads derived `audit_summary.json` (and optionally `audit_jobs.csv`) and
returns health-bar bucket counts plus an optional per-study table. Does
**not** write files or run live replications. For live audits use
[`audit_everything()`](https://replicate-anything.github.io/replicateEverything/reference/audit_everything.md)
or
[`refresh_registry()`](https://replicate-anything.github.io/replicateEverything/reference/refresh_registry.md)
with `audit = TRUE`.

## Usage

``` r
audit_report(registry_root = NULL, by_study = TRUE)
```

## Arguments

- registry_root:

  Optional registry repository root.

- by_study:

  If `TRUE` (default), include a per-study summary table when job rows
  are available.

## Value

An object of class `audit_report` (a list) with components `summary`,
`progress`, and optional `by_study`.

## Examples

``` r
if (FALSE) { # \dontrun{
audit_report("../registry")
audit_report(by_study = FALSE)
} # }
```
