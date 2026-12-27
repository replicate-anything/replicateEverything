# Whether a package name is listed on the configured CRAN mirror

Uses
[`utils::available.packages()`](https://rdrr.io/r/utils/available.packages.html)
only – never guesses GitHub from a failed install.

## Usage

``` r
is_cran_package_name(package, available = NULL)
```

## Arguments

- package:

  Package name.

- available:

  Optional precomputed available-packages matrix.
