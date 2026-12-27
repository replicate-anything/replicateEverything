# Normalize the [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md) engine filter

`NULL`, empty input, and `"all"` mean every engine this installer
currently handles (`r`, `python`, `stata`). Tokens are case-insensitive.
A single string or a character vector is allowed. Unknown names error.

## Usage

``` r
normalize_install_dependency_engines(engines = NULL)
```

## Arguments

- engines:

  Character vector, `"all"`, or `NULL`.

## Value

Character vector of accepted engine names.
