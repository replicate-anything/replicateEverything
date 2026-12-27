# Fetch yaml-declared remote roots into the local study tree

Writes into `study_root` (GitHub archive cache or a configured
checkout). Errors are messaged and returned as `FALSE` so callers can
re-run the producer step or fail clearly.

## Usage

``` r
materialize_study_declared_inputs(meta, ctx = NULL, study_root = NULL)
```
