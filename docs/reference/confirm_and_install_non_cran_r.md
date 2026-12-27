# Confirm (interactive) then install one declared non-CRAN R dependency

Non-interactive sessions never silent-install: they stop with a message
naming the package and declared source.

## Usage

``` r
confirm_and_install_non_cran_r(spec, ask = NULL)
```

## Arguments

- spec:

  Dependency spec with `source` `"github"` or `"url"`.

- ask:

  Logical. When `NULL`, uses
  [`interactive()`](https://rdrr.io/r/base/interactive.html).
