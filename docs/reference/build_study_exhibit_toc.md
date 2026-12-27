# Build an in-memory exhibit TOC from study metadata

Build an in-memory exhibit TOC from study metadata

## Usage

``` r
build_study_exhibit_toc(meta, audit_jobs = NULL)
```

## Arguments

- meta:

  Parsed `replication.yml` (list).

- audit_jobs:

  Optional audit jobs data frame (rows for this study). When supplied,
  each step receives `build_ok`, `verified`, `runtime_seconds` / timeout
  fields for fast Shiny list paint.

## Value

List with class `study_exhibit_toc`.
