# Compare extracted estimates to a truth table

Stops with claim ids on mismatch. Partial tables are allowed: only the
rows in `truth_df` are checked.

## Usage

``` r
compare_truth_claims(
  truth_df,
  extracted,
  truth = c("published", "corrected"),
  label = "Published benchmark"
)
```

## Arguments

- truth_df:

  Truth table from
  [`load_step_truth()`](https://replicate-anything.github.io/replicateEverything/reference/load_step_truth.md).

- extracted:

  Numeric vector aligned with rows of `truth_df`.

- truth:

  `"published"` (default) or `"corrected"`.

- label:

  Short label used in the error message.

## Value

Invisibly `TRUE` on success.
