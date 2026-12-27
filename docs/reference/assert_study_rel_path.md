# Reject yaml paths that escape the study root

Reject yaml paths that escape the study root

## Usage

``` r
assert_study_rel_path(rel, study_root, allow_absolute = FALSE)
```

## Arguments

- rel:

  Declared relative path.

- study_root:

  Study root.

- allow_absolute:

  Keep absolute / `~/` paths for local unpublished folders.

## Value

Normalized path.
