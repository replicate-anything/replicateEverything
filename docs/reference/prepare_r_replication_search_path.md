# Keep dplyr verbs visible when a previous study attached plyr

Portfolio audits share one R session. A study that attaches plyr masks
[`dplyr::count()`](https://dplyr.tidyverse.org/reference/count.html),
`summarise()`, and related verbs for later studies. Detach plyr unless
the current study declares it. When both are declared, reattach dplyr in
front of plyr.

## Usage

``` r
prepare_r_replication_search_path(declared = character(0))
```

## Arguments

- declared:

  Character vector of package names declared by the study.
