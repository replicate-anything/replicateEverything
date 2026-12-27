# Write a small TOC JSON next to study outputs (optional sidecar)

Write a small TOC JSON next to study outputs (optional sidecar)

## Usage

``` r
write_check_and_bake_toc(toc, study_root)
```

## Arguments

- toc:

  Result of
  [`check_and_bake_toc()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_toc.md).

- study_root:

  Study repository root.

## Value

Path written, or `NULL` on skip / failure.
