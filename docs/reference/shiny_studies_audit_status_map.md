# Build a DOI/handle-keyed audit status map from registry audit jobs

Build a DOI/handle-keyed audit status map from registry audit jobs

## Usage

``` r
shiny_studies_audit_status_map(jobs)
```

## Arguments

- jobs:

  Data frame from
  [`read_registry_audit_jobs()`](https://replicate-anything.github.io/replicateEverything/reference/read_registry_audit_jobs.md)
  (or equivalent).

## Value

Named list of
[`shiny_study_audit_status()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_study_audit_status.md)
payloads.
