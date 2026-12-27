# Build exhibit TOC from a local study root

When a registry checkout is discoverable, merges per-step audit status
from `audit_jobs.csv` into each exhibit entry.

## Usage

``` r
build_study_exhibit_toc_from_root(
  study_root,
  audit_jobs = NULL,
  registry_root = NULL
)
```

## Arguments

- study_root:

  Path to a folder-backed study with `replication.yml`.

- audit_jobs:

  Optional jobs data frame; when `NULL`, loads from the registry for
  this study's DOI / folder when possible.

- registry_root:

  Optional registry root for audit lookup.

## Value

List with class `study_exhibit_toc`.
