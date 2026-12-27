# Resolve a DOI or local study query into a canonical DOI

When `doi` is omitted, blank, `"local"`, or `"here"`, searches for
`replication.yml` from the working directory upward (same study
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md)
resolves for those tokens). When `doi` is a filesystem path, searches
that folder (and parents). When a matching local study is found,
registers it via
[`configure_study_folder`](https://replicate-anything.github.io/replicateEverything/reference/configure_study_folder.md).
Missing / local tokens never fall through to the registry: if no local
`replication.yml` is found, resolution errors clearly.

## Usage

``` r
resolve_doi_input(doi = NULL, location = getwd(), allow_local = TRUE)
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

A list with `doi`, `local_root`, and `is_local`.
