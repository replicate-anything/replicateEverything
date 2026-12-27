# Summarize one study's audit job rows for the Studies panel

Pure helper: no disk I/O. Intended for baking into `shiny_studies.json`
and for unit tests. Missing / empty jobs yield a muted never-audited
payload.

## Usage

``` r
shiny_study_audit_status(jobs_subset)
```

## Arguments

- jobs_subset:

  Data frame of `audit_jobs.csv` rows for one study.

## Value

List with `audited`, `passed`, `ground_truth`, `seconds`, `timed_out`,
`runtime_label`.
