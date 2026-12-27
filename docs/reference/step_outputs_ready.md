# Whether all declared outputs for a step exist locally

A tracked producer sink is not enough when yaml-declared remote inputs
(for example gitignored `original/` files) are absent: the producer step
is then not ready, so audit / bake / ancestor skip re-run it.

## Usage

``` r
step_outputs_ready(step, ctx, meta = NULL)
```
