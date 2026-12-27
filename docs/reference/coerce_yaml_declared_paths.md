# Flatten yaml `inputs:` / `data:` to character paths

Unquoted Windows paths such as `C:/Users/you/file.csv` can parse as a
named list (`C` = `/Users/you/file.csv`). Rebuild those as a single
absolute path.

## Usage

``` r
coerce_yaml_declared_paths(data)
```
