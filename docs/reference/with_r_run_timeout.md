# Run an R expression with a wall-time cap

In-process fallback when a child process is not used. `setTimeLimit`
cannot kill a hung native call; Live Run prefers
[`run_live_display_in_child()`](https://replicate-anything.github.io/replicateEverything/reference/run_live_display_in_child.md).

## Usage

``` r
with_r_run_timeout(expr, timeout = r_run_timeout_seconds())
```
