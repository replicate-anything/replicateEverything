# Shared Shiny Display button action

Prefer precomputed artifact (`fallback_live = FALSE`), then resolve via
[`resolve_replication_display()`](https://replicate-anything.github.io/replicateEverything/reference/resolve_replication_display.md).
When Display would be greyed (`!shiny_step_show_display`),
short-circuits with a clear missing/unavailable result instead of a full
failing artifact load.

## Usage

``` r
shiny_display_action(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL,
  short_circuit_unavailable = TRUE
)
```

## Arguments

- doi:

  Character. DOI of the paper.

- what:

  Replication identifier.

- repo:

  Optional repository slug.

- folder:

  Optional registry folder name.

- short_circuit_unavailable:

  When `TRUE` (default), skip artifact load when Display chrome says the
  object is unavailable.

## Value

List with `ok`, `value`/`raw`, `source`, and optional `error`,
`missing`, `unavailable`, `message`.

## See also

[`shiny_run_action()`](https://replicate-anything.github.io/replicateEverything/reference/shiny_run_action.md),
[`load_replication_for_display()`](https://replicate-anything.github.io/replicateEverything/reference/load_replication_for_display.md)
