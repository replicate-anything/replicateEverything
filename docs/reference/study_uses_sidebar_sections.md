# Whether exhibit sidebar should use explicit section mode

Section mode when the study declares root `sidebar:` exhibit labels
(ignoring the reserved `Steps` token) and/or any display step declares
`family:`. Otherwise Shiny keeps legacy type-run-length headings
(`Figures` / `Tables`).

## Usage

``` r
study_uses_sidebar_sections(meta = NULL, reps = NULL)
```

## Arguments

- meta:

  Parsed study metadata (list), or `NULL`.

- reps:

  List of step entries and/or a replications data.frame with an optional
  `family` column.

## Value

Logical scalar.
