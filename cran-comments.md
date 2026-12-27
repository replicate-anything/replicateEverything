## R CMD check results

0 errors | 0 warnings | 2 notes

Local `R CMD check --as-cran` on Windows 11, R 4.6.1, 27 Dec 2026:

* checking CRAN incoming feasibility: NOTE
  * New submission
  * Local `--as-cran` from this machine reported a failed connection to the public Shiny URL then listed in DESCRIPTION. DESCRIPTION and the vignettes now cite `https://shiny.wzb.eu/replicate/`. A connectivity check from this machine could not connect to `shiny.wzb.eu` (DNS resolved; TCP ports 80 and 443 refused).
* checking for detritus in the temp directory: NOTE
  * `'Rscript1cbc29eaf5' 'lastMiKTeXException'` from the local MiKTeX/Rscript environment

## Test environments

* local Windows 11, R 4.6.1, `R CMD check --as-cran`
* local `testthat::test_local()` on the same machine

## Downstream dependencies

There are no downstream dependencies for this package.

## Comments for CRAN

This is the first CRAN submission of replicateEverything.

### Network access

The package is designed to fetch replication materials (metadata, data, code, and artifacts) from a public GitHub registry at runtime. Core functions such as `load_index()`, `list_replications()`, and `run_replication()` may access the network when users invoke them.

* Package examples that require network access are wrapped in `\dontrun{}`.
* The vignette sources live in `vignettes/`; pre-built HTML is shipped in `inst/doc/` for installs that skip vignette builds.
* Tests that require network access or GitHub API calls use `skip_on_cran()`.
* Tests that require a local registry fixture or sibling study packages also skip when those resources are unavailable.

### Optional dependency installation

Replication runs do not install CRAN packages. `install_deps = TRUE` on a run function installs only when a maintainer has also set `options(replicateEverything.install_dependencies = TRUE)` via `install_dependencies()` or `build_study_outputs(install_deps = TRUE)`. This keeps default behavior conservative on CRAN check machines and for end users.

### Suggested packages

* `ggplot2` and `haven` are used optionally at runtime when saving ggplot artifacts or reading Stata `.dta` files.
* `remotes` and `devtools` are used optionally for maintainer installs and local development loads of `replicateEverything` itself. Study execution is YAML-driven and does not install study packages.
* `DiagrammeR`, `knitr`, and `rmarkdown` support the package vignette.
* `estimatr`, `tibble`, `plyr`, `purrr`, and `stringr` are declared for tests and optional study helpers.

The public Shiny URL in DESCRIPTION and the vignettes is `https://shiny.wzb.eu/replicate/`. A connectivity check from this machine could not reach it.
