# Resolve a yaml-declared data/code path against a study root

Absolute paths and `~/...` stay outside the study tree. Relative paths
join `study_root`.

## Usage

``` r
resolve_declared_path(path, study_root)
```

## Arguments

- path:

  Declared path from yaml `inputs:` / `data:`.

- study_root:

  Study repository root.

## Value

Normalized path.
