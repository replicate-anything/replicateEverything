# Prefer a URL-safe registry key for Shiny deep links

Journal DOIs contain `/`, which becomes `%2F` in query strings and can
break on some reverse proxies. Registry `handle`/`folder` values already
use underscores (e.g. `10.1017_s0003055403000534`) or `rep-*` slugs.
Prefer those when present; fall back to the normalized DOI.

## Usage

``` r
shiny_deep_link_study_key(key, index = NULL)
```

## Arguments

- key:

  DOI or handle.

- index:

  Optional registry index data frame. When `NULL`, uses
  [`load_index()`](https://replicate-anything.github.io/replicateEverything/reference/load_index.md)
  if available.

## Value

Character scalar for `?doi=` (no slash when a handle exists).

## Details

Inbound parsing still accepts raw slash DOIs and `%2F`-encoded values.
