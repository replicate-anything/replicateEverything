# Unified sidebar render plan (exhibit sections + optional Steps)

Single root `sidebar:` orders both exhibit families and the
prep/transform block. Reserved token `Steps` (also `steps`, legacy
`Data steps`) marks where the data block appears.

## Usage

``` r
sidebar_unified_plan(
  sidebar_labels = character(0),
  exhibit_sections = list(),
  has_data = FALSE
)
```

## Arguments

- sidebar_labels:

  Full root `sidebar:` labels (may include Steps).

- exhibit_sections:

  List of `list(title=, rows=)` from
  [`exhibit_sidebar_sections()`](https://replicate-anything.github.io/replicateEverything/reference/exhibit_sidebar_sections.md)
  or
  [`exhibit_type_run_sections()`](https://replicate-anything.github.io/replicateEverything/reference/exhibit_type_run_sections.md).

- has_data:

  Logical: whether prep/transform rows exist to show.

## Value

List of items: `list(kind="data", title=...)` or
`list(kind="exhibit", title=..., rows=...)`.

## Details

Behavior:

- `sidebar:` omitted – legacy: data block first with heading **Data
  steps**, then exhibit sections.

- `sidebar:` present with `Steps` – data block at that position, heading
  **Steps**. Empty Steps (no data rows) is omitted.

- `sidebar:` present without `Steps` but data rows exist – prepend data
  block at top (heading **Steps**) so exhibit-only lists keep the old
  default.
