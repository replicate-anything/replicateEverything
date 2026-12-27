# Study-level sidebar section titles (ordered)

Reads optional root `sidebar:` from `replication.yml`. Each entry is a
section heading string (e.g. `"SI Figures"`) or the reserved `"Steps"`
token for the prep/transform block. Empty when omitted – Shiny then uses
legacy type-run-length headings unless steps declare `family:`.

## Usage

``` r
study_sidebar_section_labels(meta)
```

## Arguments

- meta:

  Parsed study metadata (list).

## Value

Character vector of section titles (may be length 0; may include
`"Steps"`).
