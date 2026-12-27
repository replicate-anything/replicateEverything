# Declared remote inputs that are absent or empty under `study_root`

GitHub clones often omit gitignored `original/` (and similar) even when
a tracked producer sink such as `outputs/deposit.csv` is present.

## Usage

``` r
missing_declared_data_paths(meta, study_root)
```

## Arguments

- meta:

  Parsed replication metadata.

- study_root:

  Local study repository root.

## Value

Character vector of missing relative paths (possibly empty).
