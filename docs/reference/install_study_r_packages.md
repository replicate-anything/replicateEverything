# Install R packages declared for a study (CRAN and explicit non-CRAN)

Bare names install from CRAN. Maps with `github:` / `url:` ask for
confirmation when interactive (see
[`install_r_dependency_specs()`](https://replicate-anything.github.io/replicateEverything/reference/install_r_dependency_specs.md)).

## Usage

``` r
install_study_r_packages(meta, ask = NULL)
```
