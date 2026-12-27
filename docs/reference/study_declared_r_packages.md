# R packages declared in replication.yml

Uses `paper.dependencies` and optional top-level `r_dependencies:`.
Supports bare CRAN names and maps with `name:` plus `github:` or `url:`
(see
[`parse_r_dependency_item()`](https://replicate-anything.github.io/replicateEverything/reference/parse_r_dependency_item.md)).
Returns package names only for probing; install uses
[`study_declared_r_dependency_specs()`](https://replicate-anything.github.io/replicateEverything/reference/study_declared_r_dependency_specs.md).

## Usage

``` r
study_declared_r_packages(meta)
```

## Arguments

- meta:

  Parsed replication metadata.
