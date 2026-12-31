# Maintainer setup

**replicateEverything** separates **readers** (browse, Run) from
**maintainers** (onboard a study or server). Display,
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
Live Run, and Shiny **probe** dependencies only — they never install R,
Python, or Stata packages on the host. Maintainers install once during
setup. Study-package GitHub installs use `upgrade = "never"`.

## Check system compatibility (no installs)

Before running tables or figures, confirm the machine matches what
`replication.yml` declares:

``` r

check_study_compatibility("10.1017/S0003055426101749")
```

The returned list includes `ready` (logical), `install_needed`, and
per-engine blocks under `dependencies` (`r`, `python`, `stata`).

In Shiny, use **Check system compatibility** above the tables list. When
something is missing, a dialog shows the same maintainer commands
documented here.

## Install dependencies for one study

Use **one function** for registry studies (R packages, Python pip, Stata
`install_stata_deps.do`):

``` r

install_dependencies("10.1017/S0003055426101749", engines = "r")
install_dependencies("10.1371/journal.pone.0278337", engines = "r")
# install_dependencies("path/to/study-repo")
```

R dependencies in `replication.yml` are CRAN names by default. Non-CRAN
packages must declare an explicit source (no guessing from failed CRAN
installs):

``` yaml
paper:
  dependencies:
    - ggplot2
    - name: excheckr
      github: owner/repo
    # or: url: https://example.com/pkg_1.0.tar.gz
```

[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
prompts before installing declared GitHub/URL sources in an interactive
session; non-interactive sessions fail with a clear message instead of
silent-installing. Display,
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
and Live Run still probe only — they do not install or upgrade study
packages from GitHub.

This does **not** rebuild display artifacts — only dependencies. After
setup, build artifacts with:

``` r

# build_study_outputs("path/to/study", install_deps = TRUE)
```

Display files go to the default `outputs/` unless yaml `outputs:` names
another path.

## Install dependencies for every registry study

On a shared audit or Shiny server, run once:

``` r

install_dependencies("everywhere", engines = "r")
```

`engines = NULL` installs every declared language. This vignette uses
`engines = "r"` so the example can run on a machine without Stata.
Failures are collected per DOI; other studies continue.

On a host with R but not Stata or Python (typical WZB deploy), install
only R packages:

``` r

install_dependencies("everywhere", engines = "r")
```

Pass a vector to install a subset of engines, for example
`engines = c("r", "python")`. `"julia"` is accepted and skipped with a
message until a Julia installer exists.

## Point R at Python and Stata permanently

Session [`options()`](https://rdrr.io/r/base/options.html) are not the
right place for production servers. Set environment variables in
**`~/.Renviron`** and restart R:

``` text
PYTHON=C:/Users/you/AppData/Local/Python/pythoncore-3.14-64/python.exe
STATA=C:/Program Files/Stata17/StataMP-64.exe
```

On Linux or macOS, use the corresponding paths (for example
`/usr/bin/python3` or
`/Applications/Stata/StataMP.app/Contents/MacOS/stata-mp`).

In R you can open the file with `usethis::edit_r_environ()` if you use
**usethis**.

Priority order:

| Engine | Permanent config | Fallback |
|----|----|----|
| Python | `PYTHON` or `RETICULATE_PYTHON` in `.Renviron` | Windows `py -0p` installs, then `PATH` |
| Stata | `STATA` or `REPLICATE_STATA_EXECUTABLE` in `.Renviron` | `options(replicateEverything.stata_executable)`, then common install paths |

## What happens on Run

When a reader calls
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
or Shiny **Run**, the package:

1.  Checks declared dependencies
    (`assert_study_ready_for_replication()`).
2.  Stops with \[maintainer_dependency_hint()\] if anything is missing.
3.  Runs the replication **without** installing packages. Readiness is
    scoped to the engine being run, so a bilingual R step does not
    require Stata.

Maintainers see the same hint text in the console, in Shiny modals, and
via
[`maintainer_dependency_hint()`](https://replicate-anything.github.io/replicateEverything/reference/maintainer_dependency_hint.md):

``` r

maintainer_dependency_hint("10.1017/S0003055426101749")
```

See also *Meet the functions*, the folder replication checklist, and
`inst/ai/skills/include_study_in_registry.md` for contributor vs
maintainer registry workflows.

## Register studies in the central registry (maintainer)

There is **no study-local registry handoff**. Contributors validate with
\[check_and_bake_study()\]; a maintainer with a local checkout of the
[registry repository](https://github.com/replicate-anything/registry)
uses \[register_study()\] to validate then write the stub **directly
from the study’s own `replication.yml`** — nothing is copied from the
study repo.

Point R at your monorepo checkout:

``` r

options(replicateEverything.registry_root = "../registry")
```

**One call, check + sync:** \[register_study()\] validates (and
optionally bakes) then writes `registry/studies/<folder>.yml` and
rebuilds `index.csv`. After onboarding, author names come from the
registry stub / index (`paper.author` in BibTeX `Family, Given` form),
not from the study repo:

``` r

# register_study(
#   "../rep-10.1177-00491241211036161",
#   registry_root = "../registry",
#   audit = TRUE
# )
```

**Light refresh** after a batch of registrations — rebuild `index.csv` +
`shiny_studies.json`, seed audit CSV gaps (no live engines), and rebuild
the health-bar summary:

``` r

# refresh_registry("../registry")
```

**Live audit** when you want engines to run (full portfolio or selected
DOIs):

``` r

# refresh_registry("../registry", audit = TRUE, patience = 20)
# refresh_registry("../registry", audit = "10.1177/00491241211036161")
```

Or call \[audit_everything()\] directly for Quarto / heavy one-off runs.
Read-only portfolio view (no writes): \[audit_report()\].

Audit disk layout: `registry/audit_jobs.csv` is the source of truth
(upsert by doi × object × engine). Derived `audit_summary.json` /
`audit_latest.rds` are rebuilt from the **full** CSV after each write.
After upsert, \[audit_everything()\] (and live \[refresh_registry()\])
rewrite `registry/exhibit_toc/<folder>.json` — exhibit audit status
lives in the **registry**, not in the study repo. Prefer
\[refresh_registry()\] for the light path; commit `audit_jobs.csv`,
`exhibit_toc/`, the derived JSON and RDS, and generated
`docs/audit_everything.html`. A light refresh fills bake
`substantive_ok` from baked HTML vs truth when every claim locates,
rewrites exhibit TOC ticks, and recompiles the HTML from saved jobs. A
live audit still re-runs the steps. See
[`vignette("audit")`](https://replicate-anything.github.io/replicateEverything/articles/audit.md)
and `registry/guides/registry-management.md`.

## Check precomputed outputs

After building display files, confirm every declared table and figure
exists on disk (Shiny **Display** mode). This does **not** run live
replications.

``` r

# validate_outputs(location = "../rep-10.1177-00491241211036161")
# validate_outputs("10.1177/00491241211036161", what = "everything")
```

Registry-wide check from a monorepo checkout:

``` r

# options(replicateEverything.registry_root = "../registry")
# validate_outputs(doi = "everywhere", what = "everything")
```

Or from the registry repo: `Rscript scripts/validate_outputs.R`.

## Summary

| Task | Function |
|----|----|
| Probe this machine | `check_study_compatibility(doi)` |
| Install one study (all kinds, all languages) | `install_dependencies(doi)` |
| Install entire registry | `install_dependencies("everywhere")` |
| Install selected engines (R-only server) | `install_dependencies("everywhere", engines = "r")` |
| Build study outputs | `build_study_outputs(location, install_deps = TRUE)` |
| Validate study | `check_and_bake_study(location)` |
| Check precomputed outputs | `validate_outputs(location)` or `validate_outputs(doi, what = "everything")` |
| Registry-wide output check | `validate_outputs(doi = "everywhere", what = "everything")` |
| Hint text for errors / UI | `maintainer_dependency_hint(doi)` |
| **Contributor:** validate (+ optional bake) | `check_and_bake_study(path)` |
| **Maintainer:** validate then sync | `register_study(path, registry_root = ...)` |
| **Maintainer:** light refresh (index + seed + summary) | `refresh_registry(registry_root)` |
| **Maintainer:** light refresh + live audit | `refresh_registry(registry_root, audit = TRUE)` |
| **Maintainer:** live audit (manual / Quarto) | `audit_everything(...)` |
| **Maintainer:** read-only health view | `audit_report(registry_root)` |

## Package website (pkgdown)

The site is served from **`docs/` on `main`** (GitHub Pages → `/docs`).
CI does **not** build or deploy it.

``` r
# from replicateEverything/
Rscript scripts/build_pkgdown.R
# then: git add docs/ && git commit && git push
```

Commit the **entire** `docs/` tree (`deps/`, `articles/`, `reference/`,
…). Pushing only `index.html` breaks Bootstrap styling on GitHub.

**Windows + Dropbox:** if the repo lives under Dropbox, pkgdown may fail
while writing `docs/articles/*.html` (e.g. `audit.html`) with
`Invalid argument [1515]` / `Error closing file`. Pause Dropbox, exclude
`docs/` from selective sync, or clone and build outside Dropbox.
`scripts/build_pkgdown.R` deletes cached article HTML first when it
detects a Dropbox path.
