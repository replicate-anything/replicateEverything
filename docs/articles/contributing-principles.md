# Contributing principles

**replicateEverything does not replace** long-term structured
repositories such as ICPSR and Dataverse. It is an **access point**. An
aim is for it to read those repositories directly.

For preparing a deposit, follow the [AEA Data Editor
guidance](https://aeadataeditor.github.io/aea-de-guidance/preparing-for-data-deposit.html)
and the [Data and Code Availability
Standard](https://datacodestandard.org/) (data–code separation and
related rules). Beyond those standards, we ask for two things: a
`replication.yml` file, and data and analysis packaged into **consumable
steps**. Field-level detail stays in the checklist linked below.

This page sets the order of work for contributing a study. Field-level
detail is in the [folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md).
The template study
[`rep-template`](https://github.com/replicate-anything/rep-template) is
a small working example. Its README opens with
`run_replication("local", "tab_1")`. Each study has a `replication.yml`
at the study root.

## Walkthrough: four steps

### 1. First write the yaml

Create `replication.yml` before filling the repo with materials. Declare
paper metadata (`paper.author` in BibTeX `Family, Given` form),
`maintainer:`, `collections:`, `languages:`, and a unified `steps:` DAG
that points at originals (URLs, Dataverse file ids, `engine: dataverse`)
rather than shipping binaries.

Field-level fields and examples are in the [Folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md).
Stata engines are covered in [Stata
replications](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md).
Default folders are `code/`, `data/`, `outputs/`, `truth/`, and
`tests/`. If a file lives elsewhere, the yaml gives its path. Non-CRAN R
packages must declare `github:` or `url:`. Do not invent a source.

### 2. Then make `code/` and `data/` (if any)

Add step scripts under `code/` (thin runners that define `make_*` /
`format_*` only). Add `data/` only when files must live in the
repository. If scripts or data live elsewhere, point yaml at those
paths. Prefer package fetch helpers over study-local download scripts.
See **Wire, do not ship** below.

### 3. Then bake (creates `outputs/`)

From the study root:

``` r

library(replicateEverything)
list_replications("local")
describe_study_dag("local")
check_and_bake_study(".", build_artifacts = TRUE)
```

That call validates the yaml DAG and writes display products under
`outputs/`, plus `manifest.json`. Do not add a second bake procedure in
the study.

Published-value checks under `truth/` and `tests/substantive/` are
optional. Partial coverage is acceptable. A missing check on a table or
figure fails unless yaml sets `substantive_check: skip`. See [Folder
replication checklist — Substantive
checks](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.html#substantive-published-value-checks).

### 4. Then share

Push a **public** study repo so Shiny can fetch the root
`replication.yml`. The contributor stops after a successful bake. A
registry **maintainer** syncs the stub. There is no study-local
`registry/` folder. See the [folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md)
for
[`register_study()`](https://replicate-anything.github.io/replicateEverything/reference/register_study.md)
and
[`refresh_registry()`](https://replicate-anything.github.io/replicateEverything/reference/refresh_registry.md).

------------------------------------------------------------------------

## Principles checklist

Use the lists below as a checklist. Details that belong in the folder,
Stata, or Dataverse articles are linked rather than repeated. A study
may keep files outside the default folders. For example, the
vaccine-solidarity repository `rep-10.1371-journal.pone.0278337` keeps
analysis files in `R/`. Yaml names those files.

### Wire, do not ship

Keep study repos **light**. Yaml points at originals. Do not ship
wholesale deposits or invent download helpers.

Prefer **yaml wiring** (declared URLs / file ids / `engine: dataverse`)
over shipping raw deposits

Prefer package helpers (`engine: dataverse`, declared `dataverse.files`,
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md))
over study-local `httr::GET` / `download.file` / unzip utilities

Thin runners that define `make_*` / `format_*` only. Do not reimplement
package functions in the study

Do not copy wholesale archives into the study when a deposit API can
serve the files you need

### Call original data (Dataverse / ICPSR)

When the replication lives on **Harvard Dataverse** or **ICPSR /
OpenICPSR**, fetch from there.

Resolve dataset / file ids from the deposit (or paper DOI → deposit
link)

**Surgical pulls:** `api/access/datafile/<id>?format=original` (or ICPSR
equivalent) for **only** files analysis needs

**Pattern B (default)** when the fetch is a claimed step: `access_*` →
`outputs/…`; later steps `parents:` that step

**Pattern A (exception):** silent `dataverse.files` / `data_files:`
materialize → `data/` when fetch is *not* a replication product

No full-dataset zip / `archive_original` unless Pattern C is justified
(author scripts need that tree)

Document direct-download URLs once file ids are known (README or yaml
comments)

#### Connecting with Dataverse and ICPSR

| Source | Typical entry | Prefer |
|----|----|----|
| Harvard Dataverse | `doi:10.7910/DVN/…` | File-id URL with `?format=original`; package `engine: dataverse` |
| OpenICPSR / ICPSR | project page (often JS-gated; no public per-file API) | Download once → `original_studies/`; commit **only** yaml-declared inputs ≤50 MB; do not ship unused deposit bulk. See OpenICPSR skill |
| No usable fetch API (private, offline) | — | Same commit fallback; document why; larger → registry data area |

Discover deposits with the R `dataverse` package (`get_dataset()`) when
on Dataverse — a full zip is not required to start. Inspect
`originalFileName` / native format before converting `.tab` files.

### Incomplete / unavailable steps

Some steps cannot be produced in every environment. Declare them in
yaml. Do not mark them as successful in the audit.

| Situation | Yaml | Effect |
|----|----|----|
| Missing Mathematica / MATLAB / similar | `incomplete: true` + `requires_engine:` + `blocked_reason:` | Shiny greys Display/Run; “not available” vs “not reproducible”; study partial-replication popup; audit **skips** |
| Proprietary / restricted data | `incomplete: true` + `data_unavailable: proprietary` + `blocked_reason:` | Distinct icon + popup; DAG mark; audit **skips** (unavailable ≠ success/failure) |

Search the deposit for precomputed published values before marking a
step unavailable. Put a step in the DAG only if it is a **replication
claim** (Display or audit). Proprietary prep or other blocked stages off
that path belong in the README or study popup, not as orphan Unavailable
nodes. Detail is in the folder checklist and the package skills
(`folder_replication.md`, `openicpsr_to_replicateEverything.md`).

If data lives **elsewhere** (author site, OSF, journal supplement):

Make files **directly accessible** (stable HTTPS URL to the file itself)

Do not rely on “download the zip and dig inside” as the only access
method. Document a direct file URL once you have it

### Public study repos

Shiny and registry enrichment fetch the study’s root `replication.yml`
over HTTP.

Study repo is **public** (or otherwise fetchable by the Shiny host)

`repo:` / `paper.study_repo` points at the correct GitHub slug

Raw `replication.yml` is reachable (no private-only tree for that path)

### Lean materials and registry handoff

No ethics / instruments / appendix-only blobs unless a declared step
needs them

No empty placeholder data trees; no scratch / `outputs/deposit/` /
staging committed

No study-local `registry/` folder — contributor runs
`check_and_bake_study(".")`; maintainer syncs stubs

Every table/figure step has a display sink under `outputs/` (`.html` /
`.png`) when Display should show it

Do not commit exhibit TOC under the study repo — audit writes
`registry/exhibit_toc/<folder>.json`

Yaml DAG rules (`steps:`, `outputs:`, `parents:`, format children) are
in the [Folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md).

------------------------------------------------------------------------

## Next

- [Folder replication
  checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md)
- [Stata
  replications](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md)
- [Reanalysis and extension
  studies](https://replicate-anything.github.io/replicateEverything/articles/reanalysis-studies.md)
