# Load a study substantive-check function, if defined

Looks for `tests/substantive/<what>.R` defining
`substantive_check_<what>()` or `substantive_check()`. Injects helpers:
[`check_glm_table_benchmark()`](https://replicate-anything.github.io/replicateEverything/reference/check_glm_table_benchmark.md),
[`load_step_truth()`](https://replicate-anything.github.io/replicateEverything/reference/load_step_truth.md),
[`resolve_step_truth_path()`](https://replicate-anything.github.io/replicateEverything/reference/resolve_step_truth_path.md),
[`truth_expected_column()`](https://replicate-anything.github.io/replicateEverything/reference/truth_expected_column.md),
[`claim_matches()`](https://replicate-anything.github.io/replicateEverything/reference/claim_matches.md),
[`compare_truth_claims()`](https://replicate-anything.github.io/replicateEverything/reference/compare_truth_claims.md),
[`model_term_stat()`](https://replicate-anything.github.io/replicateEverything/reference/model_term_stat.md),
plus `study_root` / `step_id`. Also sources study helpers from yaml
`helpers:` or `code/helpers.R`, and `tests/substantive/helpers.R` when
that default file exists.

## Usage

``` r
load_substantive_check_fn(study_root, what)
```
