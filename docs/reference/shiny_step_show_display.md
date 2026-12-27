# Whether a Shiny step has a Display-available object

Used for Display chrome (not for omitting the control): when this
returns `FALSE`, Shiny still shows Display but greys it (still clickable
so users can open Code / see the short unavailable note). When `TRUE`,
Display uses the same filled dark style as enabled Run.

## Usage

``` r
shiny_step_show_display(
  output_exists = FALSE,
  gap_kind = NULL,
  incomplete = FALSE
)
```

## Arguments

- output_exists:

  Whether a declared display artifact is already available.

- gap_kind:

  From
  [`classify_shiny_run_gap()`](https://replicate-anything.github.io/replicateEverything/reference/classify_shiny_run_gap.md)
  (`"padlock"`, `"hammer"`, or `NULL`).

- incomplete:

  Whether the step is marked incomplete.

## Value

Logical.

## Details

Correct enablement (do **not** invert):

- Baked sink present (`output_exists`): available, including engine/data
  gaps that still have a precomputed artifact.

- Engine/data gap or generic incomplete *without* a sink: not available
  (padlock / wrench; grey Display).

- Normal runnable step without a detected sink: still available (prep
  preview / live path may work).

The historical bug was `displayable = output_exists || is_gap`, which
greyd available prep rows without html/png sinks while leaving
Mathematica / data-gap rows clickable.
