# Clear error when a folder-backed study repo cannot be fetched

Used when the registry stub has no `steps:` and GitHub (or local) lookup
of the study `replication.yml` failed. Prefer this over the generic
empty-`steps:` normalize message.

## Usage

``` r
folder_study_repo_unavailable_message(meta, ctx = NULL)
```

## Arguments

- meta:

  Parsed registry stub or study metadata.

- ctx:

  Optional paper context from
  [`paper_context()`](https://replicate-anything.github.io/replicateEverything/reference/paper_context.md).

## Value

Character scalar.
