# True when `x` is the local-study synonym `"local"` or `"here"`

Case-insensitive; leading/trailing whitespace and wrapping quotes are
ignored (see
[`unwrap_quoted_study_input()`](https://replicate-anything.github.io/replicateEverything/reference/unwrap_quoted_study_input.md)).
Both tokens mean the study in the current working directory
([`getwd()`](https://rdrr.io/r/base/getwd.html)).

## Usage

``` r
is_local_study_token(x)
```

## Arguments

- x:

  Character scalar (or `NULL`).

## Value

Logical scalar.
