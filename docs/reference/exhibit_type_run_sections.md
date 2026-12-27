# Legacy type-run-length exhibit blocks (Figures / Tables)

Same heading behavior as pre-section-mode Shiny: a heading whenever
consecutive exhibit rows change between figure and table.

## Usage

``` r
exhibit_type_run_sections(exhibit)
```

## Arguments

- exhibit:

  Data frame of figure/table rows.

## Value

List of sections with `title` and `rows`.
