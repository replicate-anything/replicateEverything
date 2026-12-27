# Choose the expected-value column for dual or single truth tables

Canonical tables use `value_published`. Add `value_corrected` only when
an erratum exists. Default mode is `published`. A legacy `value` column
is accepted when `value_published` is absent.

## Usage

``` r
truth_expected_column(truth_df, truth = c("published", "corrected"))
```

## Arguments

- truth_df:

  Truth table data frame.

- truth:

  `"published"` (default) or `"corrected"`.

## Value

Column name (character scalar).
