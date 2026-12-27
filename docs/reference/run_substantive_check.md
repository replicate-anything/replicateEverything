# Run a study substantive check on a replication result

Calls `substantive_check_<what>(object)` (or `substantive_check()`).
When the study function declares a `truth=` formal, the package passes
`truth` if supplied or if the step yaml sets `truth_mode:`. Otherwise
the one-argument call uses the study default. Dual-truth mode is for
errata; the package default is published.

## Usage

``` r
run_substantive_check(
  object,
  doi,
  what,
  study_root = NULL,
  repo = NULL,
  folder = NULL,
  truth = NULL
)
```

## Arguments

- object:

  Analysis object returned by
  [`render_replication()`](https://replicate-anything.github.io/replicateEverything/reference/render_replication.md).

- doi:

  Study DOI or registry handle.

- what:

  Replication step id.

- study_root:

  Optional study repository root. Resolved from `doi` when omitted.

- repo:

  Optional registry repo slug.

- folder:

  Optional registry folder name.

- truth:

  Optional `"corrected"` or `"published"` for checks that accept a
  dual-truth argument.

## Value

List with `checked` (logical), `ok` (logical or `NA`), and `message`
(character).
