# Resolve Display chrome for one step (sink + gap + incomplete)

Resolve Display chrome for one step (sink + gap + incomplete)

## Usage

``` r
shiny_step_display_chrome(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL
)
```

## Arguments

- doi:

  Character. DOI of the paper.

- what:

  Replication identifier.

- repo:

  Optional repository slug.

- folder:

  Optional registry folder name.

## Value

List with `displayable`, `output_exists`, `gap`, `incomplete`, `entry`,
and `message`.
