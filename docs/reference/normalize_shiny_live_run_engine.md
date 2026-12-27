# Normalize a Live Run engine token

Normalize a Live Run engine token

## Usage

``` r
normalize_shiny_live_run_engine(engine = NULL)
```

## Arguments

- engine:

  Engine / language token (e.g. `"Stata"`, `"py"`).

## Value

Lowercase token: `"r"`, `"stata"`, `"python"`, `"mathematica"`, or
another trimmed token. Empty input becomes `"r"`.
