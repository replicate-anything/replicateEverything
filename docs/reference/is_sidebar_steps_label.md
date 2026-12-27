# Whether a sidebar label is the reserved Steps token

Matches `"Steps"` / `"steps"` and legacy `"Data steps"`
(case-insensitive). Transform / prep rows do not need `family: Steps`;
the token only positions the data block in root `sidebar:`.

## Usage

``` r
is_sidebar_steps_label(label)
```

## Arguments

- label:

  Character scalar (or length-1 vector).

## Value

Logical scalar.
