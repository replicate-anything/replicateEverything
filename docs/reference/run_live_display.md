# Live Run for Shiny / prefer=live: leaf-only (given = parents)

Same semantics as
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
with `given = "parents"`, `force = TRUE`, and formatting applied for
display. Does **not** call
[`ensure_study_ancestor_steps()`](https://replicate-anything.github.io/replicateEverything/reference/ensure_study_ancestor_steps.md);
missing parent sinks fail clearly.

## Usage

``` r
run_live_display(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
)
```
