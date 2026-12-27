# Filter / sort studies from the precomputed Shiny cache

Trivial collection filter only – no yaml fetch. The Local sentinel
(`"__local__"` / `"Local"`) keeps rows whose DOI / handle / folder
matches `local_keys`.

## Usage

``` r
studies_table_data(cache, collection = NULL, local_keys = NULL)
```

## Arguments

- cache:

  Result of
  [`load_shiny_studies_cache()`](https://replicate-anything.github.io/replicateEverything/reference/load_shiny_studies_cache.md)
  or
  [`build_shiny_studies_cache()`](https://replicate-anything.github.io/replicateEverything/reference/build_shiny_studies_cache.md).

- collection:

  Optional collection tag, or `NULL` / empty / `"__all_studies__"` for
  all.

- local_keys:

  Optional character vector of local-study keys used when `collection`
  is Local.

## Value

List of study records.
