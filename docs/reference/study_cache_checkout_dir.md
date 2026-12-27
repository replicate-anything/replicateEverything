# Cache directory for a folder-backed GitHub study

Verified checkouts use `repo@sha`. When the remote SHA cannot be
resolved, the cache lives under an `unverified-` prefix.

## Usage

``` r
study_cache_checkout_dir(
  repo,
  sha = NA_character_,
  ref = "main",
  cache_root = NULL
)
```
