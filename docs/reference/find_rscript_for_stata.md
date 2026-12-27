# Locate Rscript for Stata child PATH / REPLICATE_RSCRIPT injection

Stata batch (Windows System PATH; Linux Shiny service accounts) often
cannot see the same Rscript as the parent R session. Prefer `Sys.which`,
then `R.home("bin")`.

## Usage

``` r
find_rscript_for_stata()
```

## Value

Absolute path (possibly empty).
