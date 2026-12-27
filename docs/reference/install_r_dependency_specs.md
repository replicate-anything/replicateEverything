# Install missing packages from structured R dependency specs

CRAN strings install via
[`utils::install.packages()`](https://rdrr.io/r/utils/install.packages.html).
Declared `github:`/`url:` sources ask for confirmation when interactive.
Bare names that are not on CRAN stop with a contributor-facing message.

## Usage

``` r
install_r_dependency_specs(specs, ask = NULL)
```

## Arguments

- specs:

  List of specs from
  [`parse_r_dependency_specs()`](https://replicate-anything.github.io/replicateEverything/reference/parse_r_dependency_specs.md).

- ask:

  Passed to
  [`confirm_and_install_non_cran_r()`](https://replicate-anything.github.io/replicateEverything/reference/confirm_and_install_non_cran_r.md);
  `NULL` means
  [`interactive()`](https://rdrr.io/r/base/interactive.html).

## Value

Invisibly `TRUE`.
