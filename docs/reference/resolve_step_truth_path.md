# Resolve a step's machine-readable truth table path

Lookup:

1.  If the step yaml sets `truth:`, that path only

2.  Otherwise the default `truth/<what>.csv`

If the CSV is not at the default, yaml must name it. The runner does not
search the tree and does not fall back to `ground_truth/` unless yaml
names that file.

## Usage

``` r
resolve_step_truth_path(study_root, what, meta = NULL)
```

## Arguments

- study_root:

  Study repository root.

- what:

  Replication step id.

- meta:

  Optional parsed `replication.yml` list (avoids a re-read).

## Value

Normalized path, or `""` when none found.
