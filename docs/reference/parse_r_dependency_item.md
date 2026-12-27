# Parse one replication.yml R dependency entry

Strings are CRAN packages. Maps may declare an explicit non-CRAN source:
`name` plus `github:` (`owner/repo` or `owner/repo@ref`) or `url:`.

## Usage

``` r
parse_r_dependency_item(item)
```

## Arguments

- item:

  Character scalar or named list from yaml.

## Value

A list with `name`, `source` (`"cran"`, `"github"`, or `"url"`), and
optionally `github` / `url`.
