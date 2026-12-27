# Replication Examples Using Code

See
[`vignette("why-replicateEverything", package = "replicateEverything")`](https://replicate-anything.github.io/replicateEverything/articles/why-replicateEverything.md)
for motivation, then
[`vignette("meet-the-functions", package = "replicateEverything")`](https://replicate-anything.github.io/replicateEverything/articles/meet-the-functions.md)
for a tour of every main function.

## Quick start

``` r

# Browse the registry index
head(load_index()[, c("doi", "title", "year")])

# Search by title keyword
search_papers("causes")

# See what can be replicated for a paper
list_replications("10.1177/00491241211036161")

# Run one figure or table
run_replication("10.1177/00491241211036161", "fig_1")

# Reproduce every registered result (shared ancestors run once)
run_replication("10.1177/00491241211036161", "everything")
```

## How it works

The [registry](https://github.com/replicate-anything/registry) indexes
studies with lightweight stub files in `studies/<folder>.yml` and
`index.csv`. Replication materials live in separate study repositories.
They do not live inside the registry.

`replicateEverything` reads the stub, fetches the full `replication.yml`
from the study repo, loads data, sources analysis scripts, and returns
typed result objects. Display,
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
and the default
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
call do not install missing study packages.

    Registry (index only)              Study repository
      studies/<folder>.yml  ───────►    replication.yml
      index.csv                        data/
                                       code/
                                       outputs/
                  ↓
          replicateEverything
                  ↓
          figures & tables in your R session

### Study layout

Each study has a `replication.yml` at the study root. Default folders
are `code/`, `data/`, `outputs/`, `truth/`, and `tests/`:

    rep-<doi-slug>/
      replication.yml
      code/
      data/
      outputs/
      truth/              # optional published-value tables
      tests/
        testthat/
        substantive/      # thin published-value checks

If a file lives elsewhere, the yaml gives its path (`code:`, `data:` /
`inputs:`, `outputs:`, `helpers:`, `truth:`). The package reads those
paths and does not scan the rest of the tree. The registry holds only a
stub (`studies/<folder>.yml`) that points at the study repo. See the
folder replication checklist for the contributor workflow.

### Shiny demo

A [live demo](https://shiny.wzb.eu/replicate/) runs at WZB. The package
also bundles the app in `inst/shiny/`:

``` r

run_shiny_app()
save_local_shiny("/path/to/shiny/replicate")  # public default: display-only
```

See
[`vignette("shiny-app", package = "replicateEverything")`](https://replicate-anything.github.io/replicateEverything/articles/shiny-app.md)
for deployment on Shiny Server.

## System architecture

## Run a single replication

``` r

run_replication("10.1177/00491241211036161", "fig_1")
```

## Replicate an entire paper

``` r

run_replication("10.1177/00491241211036161", "everything")
```
