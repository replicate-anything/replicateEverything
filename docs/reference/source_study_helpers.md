# Source study helper scripts named by the default path or yaml

Default: `code/helpers.R` when that file exists. If helpers live
elsewhere, `replication.yml` must list them under `helpers:`. Missing
yaml paths error; the runner does not search the tree.

## Usage

``` r
source_study_helpers(meta, ctx, env, install_deps = FALSE)
```
