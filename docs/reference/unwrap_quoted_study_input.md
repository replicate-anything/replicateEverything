# Strip wrapping quotes from a DOI / local / path string

Shiny's placeholder shows `"local"`; people often paste that including
the quotes (also R-style `'local'` or curly quotes). Quoted filesystem
paths such as `"C:/study"` are unwrapped the same way.

## Usage

``` r
unwrap_quoted_study_input(x)
```

## Arguments

- x:

  Character scalar.

## Value

Character scalar with matching wrapping quotes removed.
