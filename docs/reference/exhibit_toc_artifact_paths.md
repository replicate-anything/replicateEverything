# Resolve saved display artifact paths from a registry exhibit TOC

Prefers local sibling study files, then the study-repo raw URL from
[`paper_context()`](https://replicate-anything.github.io/replicateEverything/reference/paper_context.md).
Returns `character(0)` when the TOC or declared outputs are missing so
callers can fall back to yaml.

## Usage

``` r
exhibit_toc_artifact_paths(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL
)
```
