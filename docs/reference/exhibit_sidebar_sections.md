# Ordered exhibit sidebar sections for Shiny

Builds `list(list(title = ..., rows = <data.frame>), ...)` for
figure/table rows. Section order follows root `sidebar:` when set
(non-empty sections only; reserved `Steps` token ignored), then any
leftover family labels in first-appearance order among `exhibit`. Within
a section, row order is preserved. Does not build the data block (see
[`sidebar_unified_plan()`](https://replicate-anything.github.io/replicateEverything/reference/sidebar_unified_plan.md)).

## Usage

``` r
exhibit_sidebar_sections(exhibit, sidebar_labels = character(0))
```

## Arguments

- exhibit:

  Data frame of figure/table rows (yaml / sidebar order).

- sidebar_labels:

  Character vector from
  [`study_sidebar_section_labels()`](https://replicate-anything.github.io/replicateEverything/reference/study_sidebar_section_labels.md)
  (Steps tokens are stripped automatically).

## Value

List of sections with `title` and `rows`.
