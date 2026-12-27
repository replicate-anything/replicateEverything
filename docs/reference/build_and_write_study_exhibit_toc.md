# Build and write the exhibit TOC into the registry

Builds from a local study yaml, merges `audit_jobs.csv` when available,
and writes `registry/exhibit_toc/<folder>.json`. Studies without a
registry TOC still load via yaml in Shiny (fallback).

## Usage

``` r
build_and_write_study_exhibit_toc(location = ".", registry_root = NULL)
```

## Arguments

- location:

  Study root (default `"."` / `"local"` / `"here"`).

- registry_root:

  Optional registry root for write + audit merge.

## Value

Invisibly, a list with `toc`, `path`.
