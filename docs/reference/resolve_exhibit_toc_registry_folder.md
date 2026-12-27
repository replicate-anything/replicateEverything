# Registry folder key for an exhibit TOC filename

Prefer DOI -\>
[`doi_to_registry_folder()`](https://replicate-anything.github.io/replicateEverything/reference/doi_to_registry_folder.md)
(same stem as `studies/<folder>.yml`). Fall back to an explicit registry
`folder` / handle when no DOI is available.

## Usage

``` r
resolve_exhibit_toc_registry_folder(doi = NULL, folder = NULL)
```

## Arguments

- doi:

  Optional DOI.

- folder:

  Optional registry folder / handle.

## Value

Character folder key (no extension).
