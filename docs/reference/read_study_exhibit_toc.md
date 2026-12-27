# Read exhibit TOC from a local JSON path

Read exhibit TOC from a local JSON path

## Usage

``` r
read_study_exhibit_toc(path_or_root, folder = NULL)
```

## Arguments

- path_or_root:

  Path to an exhibit TOC JSON file. For convenience, a registry root may
  be passed together with `folder` (see
  [`load_study_exhibit_toc()`](https://replicate-anything.github.io/replicateEverything/reference/load_study_exhibit_toc.md)).

- folder:

  Optional registry folder key when `path_or_root` is a registry root
  directory.

## Value

TOC list, or `NULL` when missing / invalid.
