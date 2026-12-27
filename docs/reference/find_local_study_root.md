# Find a folder-backed study root containing `replication.yml`

Walks up from `location` (default working directory). When that walk
fails, also tries `getOption("replicateEverything.shiny_launch_wd")` so
[`run_shiny_app()`](https://replicate-anything.github.io/replicateEverything/reference/run_shiny_app.md)
still finds a study after Shiny changes the process working directory to
`inst/shiny`.

## Usage

``` r
find_local_study_root(location = getwd())
```

## Arguments

- location:

  Directory to start from.

## Value

Normalized study root or `NULL`.
