# Prepare a DOI for replication API calls

Wrapper around
[`resolve_doi_input`](https://replicate-anything.github.io/replicateEverything/reference/resolve_doi_input.md)
that returns the canonical DOI.

## Usage

``` r
prepare_doi_for_replication(doi, location = getwd(), allow_local = TRUE)
```

## Arguments

- doi:

  Character DOI, DOI URL, study-repo path, `"local"` / `"here"`, or
  blank / `NULL`.

- location:

  Directory to search for a local study (default
  [`getwd()`](https://rdrr.io/r/base/getwd.html)).

- allow_local:

  When `FALSE`, never treat blank/`local`/ `here`/`.` as a
  working-directory study (used by the registry scope of
  [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)).

## Value

Character DOI.
