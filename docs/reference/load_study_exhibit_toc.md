# Resolve a study exhibit TOC for Shiny / list load

Preference order: explicit path -\> local
`registry/exhibit_toc/<folder>.json` -\> remote registry GitHub raw.
Returns `NULL` when absent so callers fall back to yaml-derived lists.
Study-repo `outputs/study_exhibit_toc.json` is **not** consulted.

## Usage

``` r
load_study_exhibit_toc(
  doi = NULL,
  folder = NULL,
  registry_root = NULL,
  registry_repo = DEFAULT_REGISTRY_REPO,
  ref = "main",
  path = NULL,
  study_root = NULL,
  study_repo = NULL
)
```

## Arguments

- doi:

  Optional DOI (preferred key for the registry folder stem).

- folder:

  Optional registry folder / handle.

- registry_root:

  Optional local registry checkout.

- registry_repo:

  Registry GitHub slug for remote fetch.

- ref:

  Git ref (default `"main"`).

- path:

  Optional explicit TOC file path.

- study_root:

  Ignored (kept for call compatibility); study repos no longer store
  exhibit TOCs.

- study_repo:

  Ignored (kept for call compatibility).

## Value

TOC list or `NULL`.
