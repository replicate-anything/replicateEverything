# Install declared dependencies for a study, or for the whole registry

Single maintainer entry point for dependency setup. Mirrors the
[`build_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_outputs.md)
/
[`validate_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/validate_outputs.md)
scope pattern: pass a study location to install for one study, or
`what = "everywhere"` to install for every study in the registry index
(see
[`load_index()`](https://replicate-anything.github.io/replicateEverything/reference/load_index.md)).

## Usage

``` r
install_dependencies(
  what = ".",
  registry_root = NULL,
  repo = NULL,
  folder = NULL,
  verbose = TRUE,
  engines = NULL
)
```

## Arguments

- what:

  Study DOI, registry handle, local path, or GitHub slug (default `"."`,
  the current working directory); or `"everywhere"` to install
  dependencies for every study in the registry index.

- registry_root:

  Optional registry checkout for monorepo dev.

- repo, folder:

  Optional registry row hints. Ignored when `what = "everywhere"`.

- verbose:

  Logical. Print progress lines. Only used when `what = "everywhere"`.

- engines:

  Optional character vector of engines to install. Accepts `"r"`,
  `"python"`, `"stata"`, and `"julia"` (case-insensitive). A single
  string or a vector such as `c("r", "stata", "python", "julia")` is
  allowed. `NULL` or `"all"` (the default) installs every engine this
  function currently handles: R, Python, and Stata. `"julia"` is
  accepted but skipped with a message because Julia packages are not
  installed yet. Unknown names error.

## Value

Invisibly `TRUE` for a single study, or (when `what = "everywhere"`) a
named list of per-DOI results (`ok` / `error`).

## Details

R packages in `paper.dependencies` may be bare CRAN names or maps with
`name:` plus `github:` / `url:`. Declared non-CRAN sources require
interactive confirmation; non-interactive sessions fail instead of
silent-installing. Bare names that are not on CRAN must be rewritten
with an explicit source (no GitHub guessing).

## See also

[`check_study_compatibility()`](https://replicate-anything.github.io/replicateEverything/reference/check_study_compatibility.md),
[`build_study_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_outputs.md),
[`build_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_outputs.md),
[`validate_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/validate_outputs.md)

## Examples

``` r
if (FALSE) { # \dontrun{
install_dependencies("10.1017/S0003055403000534")
install_dependencies("10.1017/S0003055422000284")
install_dependencies("10.1257/aer.91.5.1369")
install_dependencies("rep-template")
install_dependencies("path/to/study-repo")
options(replicateEverything.registry_root = "../registry")
install_dependencies("everywhere")
install_dependencies("everywhere", engines = "r")
install_dependencies("10.1017/S0003055403000534", engines = c("r", "python"))
install_dependencies(
  "everywhere",
  engines = c("r", "stata", "python", "julia")
)
} # }
```
