# Source study helpers into a substantive-check environment

Analysis helpers: yaml `helpers:` when set, otherwise `code/helpers.R`
if that file exists. Shared check helpers: `tests/substantive/helpers.R`
when present. Missing yaml paths error. The loader does not search the
tree.

## Usage

``` r
source_substantive_check_helpers(study_root, env, meta = NULL)
```
