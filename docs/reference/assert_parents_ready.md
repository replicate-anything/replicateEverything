# Check that immediate parents have outputs (given = parents semantics)

`force` is ignored here: it only controls whether the *target* is
recomputed in
[`execute_study_plan()`](https://replicate-anything.github.io/replicateEverything/reference/execute_study_plan.md),
not whether parent sinks must exist when `given = "parents"`.

## Usage

``` r
assert_parents_ready(target_id, graph, ctx, meta, force = FALSE)
```
