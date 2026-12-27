# Merge replication entries from a folder-backed study repo into a registry stub

When the registry stub has no `steps:` and the study `replication.yml`
cannot be fetched (missing/private GitHub repo, bad ref/path, or missing
local checkout), raises a clear error naming the URL looked up – instead
of returning the empty stub and letting
[`normalize_study_steps()`](https://replicate-anything.github.io/replicateEverything/reference/normalize_study_steps.md)
report a misleading empty-`steps:` failure.

## Usage

``` r
enrich_folder_study_replication_meta(meta, ctx)
```

## Arguments

- meta:

  Parsed replication metadata.

- ctx:

  Paper context from
  [`paper_context()`](https://replicate-anything.github.io/replicateEverything/reference/paper_context.md).

## Value

Updated metadata list.
