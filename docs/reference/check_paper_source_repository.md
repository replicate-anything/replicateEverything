# check_replication row for paper.source_repository

check_replication row for paper.source_repository

## Usage

``` r
check_paper_source_repository(paper, required = TRUE)
```

## Arguments

- paper:

  Paper list.

- required:

  If `TRUE` (default), missing `paper.source_repository` is a FAIL. Set
  `FALSE` for unpublished handle-only local folders (no `paper.doi`),
  where the field is recommended before registry registration but not
  required to bake.

## Value

A one-row check result data frame.
