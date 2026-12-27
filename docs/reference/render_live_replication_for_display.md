# Render one Live Run via prepare/execute (given = parents)

Package-backed studies still use
[`render_for_display()`](https://replicate-anything.github.io/replicateEverything/reference/render_for_display.md).
Folder studies use
[`prepare_study_run()`](https://replicate-anything.github.io/replicateEverything/reference/prepare_study_run.md) +
[`execute_study_plan()`](https://replicate-anything.github.io/replicateEverything/reference/execute_study_plan.md)
so parent readiness is asserted and ancestors are not rebuilt.

## Usage

``` r
render_live_replication_for_display(
  doi,
  what,
  language = NULL,
  install_deps = FALSE,
  repo = NULL,
  folder = NULL
)
```
