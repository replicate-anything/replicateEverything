# Scaffold a local starter study

Creates a minimal folder-backed study under `path`: `.Rproj`, `data/`,
`code/`, `outputs/`, and `replication.yml`. The layout mirrors the gold
example study, but the handle, title, and metadata are yours so nothing
is named or registered as `rep-template`.

## Usage

``` r
get_started(
  path,
  name = basename(path),
  title = NULL,
  authors = NULL,
  FORCE = FALSE
)
```

## Arguments

- path:

  Directory for the new study. Created if missing; must be empty unless
  `FORCE = TRUE`. Common OS / Dropbox junk files are ignored when
  deciding emptiness (see details above). Use `"here"` or `"local"`
  (case-insensitive synonyms) for the current working directory
  ([`getwd()`](https://rdrr.io/r/base/getwd.html)).

- name:

  Project / study handle. Defaults to `basename(path)` after resolving
  `path` (so `path = "here"` / `"local"` defaults to the basename of the
  working directory). Must not be `"rep-template"` (reserved for the
  published gold template). Used for `paper.study_handle`, the `.Rproj`
  basename, and file headers.

- title:

  Optional paper title. Defaults to a clear local-scaffold label that
  includes `name`.

- authors:

  Optional author string for `paper.authors`.

- FORCE:

  If `TRUE`, allow scaffolding into a non-empty folder and replace
  scaffold files that already exist (`.Rproj`, `replication.yml`,
  `data/data.csv`, `code/tab_1.R`, `README.md`, `.gitignore`). Unrelated
  files are not deleted. Directories are never deleted.

## Value

Invisibly, the normalized study root path.

## Details

`path` must be missing or empty unless `FORCE = TRUE`. When forcing,
only scaffold targets are overwritten; unrelated files in the folder are
left in place. For the empty-folder check, common OS / Dropbox / RStudio
junk is ignored (`desktop.ini`, `Thumbs.db`, `.DS_Store`, `.dropbox`,
`.dropbox.attr`, `.Rproj.user`, `.Rhistory`, `.RData`, `.Ruserdata`);
`.git` and other real project files still count as non-empty.

## Examples

``` r
if (FALSE) { # \dontrun{
get_started("~/my-first-replication", name = "my-first-replication")
get_started("~/my-first-replication", name = "my-first-replication", FORCE = TRUE)
get_started("here")  # scaffold into getwd(); name defaults to basename(getwd())
get_started("local") # same as "here"
} # }
```
