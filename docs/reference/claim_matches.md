# Whether a replicated number matches a published claim

Uses `tolerance` when finite; otherwise rounds both sides to `digits`
when that is a non-negative integer; otherwise uses a tight numeric
equality.

## Usage

``` r
claim_matches(got, expected, digits = NA, tolerance = NA)
```

## Arguments

- got:

  Replicated value.

- expected:

  Published (or corrected) value.

- digits:

  Optional printed decimal places.

- tolerance:

  Optional absolute tolerance.

## Value

Logical scalar.
