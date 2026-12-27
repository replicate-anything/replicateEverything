# Check that all steps in given set have outputs ready

`force` is ignored here (same as
[`assert_parents_ready()`](https://replicate-anything.github.io/replicateEverything/reference/assert_parents_ready.md)):
assumed `given` steps must already have outputs on disk.

## Usage

``` r
assert_given_outputs_ready(given_ids, graph, ctx, meta, force = FALSE)
```
