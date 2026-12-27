# Summarize one step's audit_jobs row(s) for exhibit TOC / Shiny

Pure helper (no disk I/O). `build_ok` is the structural / run audit
(green tick); `verified` is substantive / ground-truth
(`substantive_ok`, blue tick).

## Usage

``` r
exhibit_step_audit_status(jobs_subset)
```

## Arguments

- jobs_subset:

  Data frame rows for one step id (often a single row).

## Value

List with `build_ok`, `verified`, `runtime_seconds`, `timed_out`,
`timeout_seconds`, `runtime_label`.
