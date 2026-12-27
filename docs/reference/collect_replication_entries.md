# Collect step entries from parsed metadata

Registry stubs omit `steps:`. Load steps from the study
`replication.yml` (or `inst/replication.yml`). Require a non-empty
`steps:` block.

## Usage

``` r
collect_replication_entries(meta)
```

## Arguments

- meta:

  Parsed replication metadata.

## Value

List of non-format step entries.
