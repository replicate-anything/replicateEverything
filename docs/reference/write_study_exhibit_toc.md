# Write `registry/exhibit_toc/<folder>.json`

Write `registry/exhibit_toc/<folder>.json`

## Usage

``` r
write_study_exhibit_toc(toc, registry_root = NULL, folder = NULL)
```

## Arguments

- toc:

  Result of
  [`build_study_exhibit_toc()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_exhibit_toc.md).

- registry_root:

  Registry checkout root. When `NULL`, uses
  `getOption("replicateEverything.registry_root")` /
  [`auto_detect_registry_root()`](https://replicate-anything.github.io/replicateEverything/reference/auto_detect_registry_root.md).

- folder:

  Optional registry folder key; defaults from `toc$doi`.

## Value

Path written (character).
