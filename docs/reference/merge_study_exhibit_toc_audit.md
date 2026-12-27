# Attach per-step audit status fields onto exhibit TOC steps

Matches `audit_jobs$object` (or `id`) to each TOC step `id`.

## Usage

``` r
merge_study_exhibit_toc_audit(toc, jobs = NULL)
```

## Arguments

- toc:

  A
  [`build_study_exhibit_toc()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_exhibit_toc.md)
  result.

- jobs:

  Optional audit jobs data frame for this study.

## Value

TOC with audit fields on each step.
