# Load a step truth table (CSV) when present

Load a step truth table (CSV) when present

## Usage

``` r
load_step_truth(study_root, what, meta = NULL)
```

## Arguments

- study_root:

  Study repository root.

- what:

  Replication step id.

- meta:

  Optional parsed yaml.

## Value

Data frame, or `NULL` when no truth file exists.
