# Compact TOC summary from a check_and_bake / checklist result

Pure helper over `result$checks`: pass/fail counts and failed check
names. Suitable for console paste or a small JSON sidecar.

## Usage

``` r
check_and_bake_toc(result)
```

## Arguments

- result:

  Checklist result (`replication_check` list with `ok` / `checks`).

## Value

List of class `check_and_bake_toc`.
