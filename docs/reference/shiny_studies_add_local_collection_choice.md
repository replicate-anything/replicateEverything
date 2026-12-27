# Prepend a Local choice onto baked / named collection choices

Prepend a Local choice onto baked / named collection choices

## Usage

``` r
shiny_studies_add_local_collection_choice(choices, available = FALSE)
```

## Arguments

- choices:

  Named character vector (`names` = labels) or list of `value`/`label`
  pairs.

- available:

  Logical; when FALSE, choices are returned unchanged.

## Value

Same shape as `choices`, with Local inserted after All studies when
available.
