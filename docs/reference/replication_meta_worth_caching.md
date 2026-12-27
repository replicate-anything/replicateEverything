# Whether parsed replication meta is complete enough to memoize

Folder-backed registry stubs omit `steps:`; caching them after a failed
GitHub fetch leaves Shiny stuck on "replication.yml must declare a
non-empty steps: block" even after the study repo becomes public.

## Usage

``` r
replication_meta_worth_caching(meta)
```

## Arguments

- meta:

  Parsed replication metadata.

## Value

Logical.
