# Load or install a study replication package

Tries, in order: local sibling package (when configured), then an
already installed package. GitHub install/upgrade runs only when
[`allow_study_package_github_install()`](https://replicate-anything.github.io/replicateEverything/reference/allow_study_package_github_install.md)
is true (maintainer
[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
/ `build_study_outputs(install_deps = TRUE)`). Display,
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
and Live Run never install.

## Usage

``` r
ensure_replication_package(package, meta = NULL, ctx = NULL)
```

## Arguments

- package:

  R package name.

- meta:

  Parsed replication.yml contents.

- ctx:

  Paper context from
  [`paper_context()`](https://replicate-anything.github.io/replicateEverything/reference/paper_context.md).
