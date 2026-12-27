# Latest last_checked_at for a study or one job (read-only)

Reads `audit_jobs.csv` when possible. A failed or partial CSV read
returns `""` rather than erroring (Shiny-safe).

## Usage

``` r
registry_job_last_checked_at(
  doi,
  object = NULL,
  engine = NULL,
  registry_root = NULL
)
```
