# User-facing reason when Shiny Live Run is disabled for a step

Fixed short label shown on the greyed Shiny **Run** control (tooltip /
gate message) when `shiny_run: false`. Display / Code / package Run are
unchanged. Yaml `blocked_reason:` is not used here (that field remains
for `incomplete:` / engine / data gaps).

## Usage

``` r
step_shiny_run_message(entry)
```

## Arguments

- entry:

  Step list (yaml entry or Shiny row fields as a list). Ignored;
  accepted so call sites can pass the step entry uniformly.

## Value

Character scalar: `"[live run not available on shiny]"`.
