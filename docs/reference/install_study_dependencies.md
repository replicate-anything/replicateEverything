# Install dependencies for one folder-backed or registry study

Maintainer setup only. Installs declared R packages (CRAN strings, or
maps with explicit `github:`/`url:`), Python pip packages, and runs
study Stata install scripts (`install_stata_deps.do`) once. Works for
**folder-backed** and **package-backed** registry studies. Does **not**
build display outputs – use
[`build_study_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_outputs.md)
for that.

## Usage

``` r
install_study_dependencies(
  location,
  registry_root = NULL,
  repo = NULL,
  folder = NULL,
  from_registry_index = FALSE,
  engines = NULL
)
```

## Arguments

- location:

  Study DOI, registry handle, local path, or GitHub slug.

- registry_root:

  Optional registry checkout for monorepo dev.

- repo, folder:

  Optional registry row hints.

- from_registry_index:

  Logical. When `TRUE` (set by the registry scope of
  [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)),
  never treat blank input or a sibling folder name in
  [`getwd()`](https://rdrr.io/r/base/getwd.html) as the local study.

- engines:

  Optional engine filter passed from
  [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md).

## Value

Invisibly `TRUE` on success.

## Details

Live Run and Shiny probe dependencies only; call this function (or
[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
with `what = "everywhere"`) when onboarding a machine.

## See also

[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md),
[`check_study_compatibility()`](https://replicate-anything.github.io/replicateEverything/reference/check_study_compatibility.md),
[`build_study_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_outputs.md)
