# Format elapsed audit seconds for the Studies table

Format elapsed audit seconds for the Studies table

## Usage

``` r
shiny_study_audit_runtime_label(
  seconds = NA_real_,
  timed_out = FALSE,
  timeout_seconds = NA_real_
)
```

## Arguments

- seconds:

  Numeric elapsed seconds (possibly NA).

- timed_out:

  Logical; when TRUE, prefer a timeout / max-out label.

- timeout_seconds:

  Optional audit cap used when timed out.

## Value

Character label (`""`, `"12s"`, `"timeout"`, `"timeout (60s)"`).
