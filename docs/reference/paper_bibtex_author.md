# Normalize paper author metadata to a BibTeX author string

Canonical stored field is `paper.author`. Legacy `paper.authors` is a
fallback only when `author` is missing. Display strings are derived from
the BibTeX value; they are not a second stored source of truth.

## Usage

``` r
paper_bibtex_author(paper)
```
