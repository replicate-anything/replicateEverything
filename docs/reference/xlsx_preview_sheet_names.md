# Choose workbook sheet(s) for Shiny Excel Display preview

Prefers a `data_export` sheet when present. Author pipelines often write
live numbers there and leave a formatted presentation sheet (e.g. TABLE)
with Excel formulas whose cached values stay stale until Excel
recalculates; `readxl` only returns those cached values. Skips
`metadata` / `readme`. When `data_export` is absent, returns remaining
sheets (up to the caller to cap how many to render).

## Usage

``` r
xlsx_preview_sheet_names(sheets)
```

## Arguments

- sheets:

  Character vector of sheet names from
  [`readxl::excel_sheets()`](https://readxl.tidyverse.org/reference/excel_sheets.html).

## Value

Character vector of preferred sheet names (may be empty).
