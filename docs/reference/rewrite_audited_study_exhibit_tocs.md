# Rewrite registry exhibit TOCs after a registry audit upserts jobs

For each audited DOI with a discoverable local study root (yaml
structure), rebuilds `registry/exhibit_toc/<folder>.json` from the full
`audit_jobs.csv` so Shiny blue ticks (`verified` / `substantive_ok`)
refresh without a separate bake. Soft-fails per study (missing checkout
-\> skip).

## Usage

``` r
rewrite_audited_study_exhibit_tocs(
  audit,
  registry_root = NULL,
  verbose = FALSE
)
```

## Arguments

- audit:

  An `audit_everything` object (uses `$results`).

- registry_root:

  Registry root for jobs lookup and TOC write.

- verbose:

  If `TRUE`, message each rewrite / skip reason.

## Value

Character vector of TOC paths written (invisible).
