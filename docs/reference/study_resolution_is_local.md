# Whether study resolution is a local unpublished / checkout folder

Hosted cache checkouts and remote materializations are not local.
Absolute and `~/` yaml inputs stay allowed only for local folders.

## Usage

``` r
study_resolution_is_local(study_root = NULL, ctx = NULL)
```

## Arguments

- study_root:

  Resolved study root.

- ctx:

  Optional paper context.

## Value

Logical scalar.
