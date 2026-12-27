# Whether Shiny may auto-update replicateEverything from GitHub

Reads `options(replicate_shiny.auto_update_replicate_everything)` or the
alias `options(replicateEverything.shiny_auto_update)`. Default `FALSE`.
Server hosts that want GitHub auto-update must opt in.
[`run_shiny_app()`](https://replicate-anything.github.io/replicateEverything/reference/run_shiny_app.md)
forces the option off. Auto-update, when opted in, runs at app startup,
never from a user request handler.

## Usage

``` r
shiny_auto_update_enabled()
```

## Value

Logical scalar.
