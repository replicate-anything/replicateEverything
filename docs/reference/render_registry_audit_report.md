# Recompile the user-facing registry audit HTML from saved jobs / RDS

Uses Quarto with `refresh: false` so this never starts a live audit.
Missing Quarto is a warning; the audit write itself still succeeds.

## Usage

``` r
render_registry_audit_report(registry_root = NULL, verbose = FALSE)
```

## Arguments

- registry_root:

  Registry repository root.

- verbose:

  Print progress.

## Value

Invisibly, the HTML path or `""`.
