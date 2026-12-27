# Whether a step is the producer of declared remote inputs

Root pipeline steps (no parents) and steps whose yaml `data:`/`inputs:`
name a declared remote path both count. Coppock-style `deposit` steps
typically omit `data:` and read gitignored `original/` from code.

## Usage

``` r
step_produces_declared_remote_inputs(step, meta)
```
