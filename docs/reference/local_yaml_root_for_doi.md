# Local study root that already has replication.yml (no GitHub)

Used so
[`paper_context()`](https://replicate-anything.github.io/replicateEverything/reference/paper_context.md)
can skip remote registry stub fetches for unpublished folders registered
via
[`configure_study_folder()`](https://replicate-anything.github.io/replicateEverything/reference/configure_study_folder.md)
/ `doi = "local"`.

## Usage

``` r
local_yaml_root_for_doi(doi, folder = NULL)
```

## Arguments

- doi:

  Normalized DOI or study handle.

- folder:

  Optional registry folder name.

## Value

Normalized path or `NULL`.
