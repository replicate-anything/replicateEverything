# Load a saved table/figure artifact from the exhibit TOC when possible

Returns loaded Display content, or `NULL` when the TOC path cannot serve
the request (prep steps, missing TOC, missing files).

## Usage

``` r
load_display_artifact_from_exhibit_toc(
  doi,
  what,
  language = NULL,
  repo = NULL,
  folder = NULL
)
```
