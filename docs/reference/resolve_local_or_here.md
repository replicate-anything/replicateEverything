# Map `"local"` / `"here"` to `getwd()`; otherwise return `x`

Map `"local"` / `"here"` to
[`getwd()`](https://rdrr.io/r/base/getwd.html); otherwise return `x`

## Usage

``` r
resolve_local_or_here(x)
```

## Arguments

- x:

  Path or local-study token.

## Value

Character path: [`getwd()`](https://rdrr.io/r/base/getwd.html) for
local/here tokens, otherwise the trimmed unwrapped input (possibly
empty).
