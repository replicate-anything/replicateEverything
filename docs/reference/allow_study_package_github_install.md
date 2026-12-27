# Whether study-package GitHub installs are allowed

Display,
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
and Live Run must not install or upgrade study packages from GitHub.
Maintainers opt in via
[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
or `build_study_outputs(install_deps = TRUE)`, which set
`options(replicateEverything.install_dependencies = TRUE)`.

## Usage

``` r
allow_study_package_github_install()
```

## Value

Logical scalar.
