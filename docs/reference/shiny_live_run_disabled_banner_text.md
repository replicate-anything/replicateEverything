# Grey banner text naming engines with Live Run disabled

Returns `NULL` when Live Run is fully enabled. Otherwise a grey-banner
string such as
`"Live Run on this server is deactivated for Stata and Python steps."`
or, when global Live Run is off,
`"Live Run on this server is deactivated for R, Stata, Python, and Mathematica steps."`.
Display of baked artifacts is unaffected.

## Usage

``` r
shiny_live_run_disabled_banner_text()
```

## Value

Character scalar or `NULL`.
