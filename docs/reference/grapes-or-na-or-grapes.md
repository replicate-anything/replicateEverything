# NA-aware null-coalescing infix

Returns `b` when `a` is `NULL` or a scalar `NA`, and otherwise returns
`a`. Distinct from base R `%||%`, which only treats `NULL` as missing.

## Usage

``` r
a %|na|% b
```

## Arguments

- a:

  Left-hand value.

- b:

  Fallback used when `a` is missing.
