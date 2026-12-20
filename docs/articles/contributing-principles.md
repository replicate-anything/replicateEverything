# Contributing principles

<style>
.task-list { list-style: none; padding-left: 0.25rem; margin: 0.75rem 0 1.25rem; }
.task-list li { margin: 0.45rem 0; display: flex; align-items: flex-start; gap: 0.5rem; }
.task-list input[type="checkbox"] { margin-top: 0.35rem; flex-shrink: 0; }
.task-list label { margin: 0; font-weight: normal; cursor: pointer; }
</style>

**replicateEverything does not replace** long-term structured
repositories such as ICPSR and Dataverse. It is an **access point**. We
are not there yet, but an aim is for it to read those repositories
directly.

For preparing a deposit, follow the [AEA Data Editor
guidance](https://replicate-anything.github.io/replicateEverything/articles/https://aeadataeditor.github.io/aea-de-guidance/preparing-for-data-deposit.md)
and the [Data and Code Availability
Standard](https://datacodestandard.org/) (data–code separation and
related rules). Beyond those, we ask for two things: a `replication.yml`
file, and data/analysis packaged into **consumable steps**. Field-level
detail stays in the checklist linked below.

Heart of contributing a study under **Contributing replications**. Gold
shape:
[`rep-template`](https://github.com/replicate-anything/rep-template) —
its README leads with `run_replication("local", "tab_1")`. Detail lives
in the [folder replication checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md)
— use this page as the order of work and the principles gate. There is
one study path: root `replication.yml`.

## Walkthrough: four steps

### 1. First write the yaml (wiring)

Create `replication.yml` before filling the repo with materials. Declare
paper metadata, `maintainer:`, `collections:`, `languages:`, and a
unified `steps:` DAG that points at originals (URLs, Dataverse file ids,
`engine: dataverse`) rather than shipping binaries.

Field-level contract and examples: [Folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md). Stata engines: [Stata
replications](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md). Canonical folders are `code/`,
`data/`, `outputs/`, `truth/`, and `tests/`; yaml names any remapped
path. Non-CRAN R packages must declare `github:` or `url:` — do not
invent a source.

### 2. Then make `code/` and `data/` (if any)

Add step scripts under `code/` (thin runners; pure `make_*` /
`format_*`). Add `data/` only when files must live in-repo. If scripts
or data live elsewhere, point yaml at those paths. Prefer package fetch
helpers over study-local download scripts — see **Wire, do not ship**
below.

### 3. Then bake (creates `outputs/`)

From the study root:

``` r
library(replicateEverything)
list_replications("local")
describe_study_dag("local")
check_and_bake_study(".", build_artifacts = TRUE)
```

That validates the yaml DAG and writes display products under `outputs/`
(plus `manifest.json`). Do not invent a parallel bake path in the study.

Optional but valued: published-value checks under `truth/` +
`tests/substantive/` (partial coverage OK). See [Folder replication
checklist — Substantive
checks](folder-replication-checklist.html#substantive-published-value-checks).

### 4. Then share

Push a **public** study repo so Shiny can fetch root `replication.yml`.
Contributor stops at a green bake; a registry **maintainer** syncs the
stub — no study-local `registry/` folder. See the [folder replication
checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md) for `register_study()` /
`refresh_registry()`.

------------------------------------------------------------------------

## Principles checklist

Tick as you go. Details that belong in the folder, Stata, or Dataverse
articles are linked rather than repeated. Package-style trees (for
example PLOS ONE `rep-10.1371-journal.pone.0278337`) stay on this same
path: yaml maps `R/` and other remapped files.

### Wire, do not ship

Keep study repos **light**. Yaml points at originals; do not ship
wholesale deposits or invent download helpers.

<ul class="task-list">
<li><input type="checkbox" id="w1"><label for="w1">Prefer <strong>yaml wiring</strong> (declared URLs / file ids / <code>engine: dataverse</code>) over shipping raw deposits</label></li>
<li><input type="checkbox" id="w2"><label for="w2">Prefer package helpers (<code>engine: dataverse</code>, declared <code>dataverse.files</code>, <code>run_replication()</code>) over study-local <code>httr::GET</code> / <code>download.file</code> / unzip utilities</label></li>
<li><input type="checkbox" id="w3"><label for="w3">Thin runners and pure <code>make_*</code> / <code>format_*</code> only — do not reimplement package verbs in the study</label></li>
<li><input type="checkbox" id="w4"><label for="w4">Do not copy wholesale archives into the study when a deposit API can serve the files you need</label></li>
</ul>

### Call original data (Dataverse / ICPSR)

When the replication lives on **Harvard Dataverse** or **ICPSR /
OpenICPSR**, fetch from there.

<ul class="task-list">
<li><input type="checkbox" id="d1"><label for="d1">Resolve dataset / file ids from the deposit (or paper DOI → deposit link)</label></li>
<li><input type="checkbox" id="d2"><label for="d2"><strong>Surgical pulls:</strong> <code>api/access/datafile/&lt;id&gt;?format=original</code> (or ICPSR equivalent) for <strong>only</strong> files analysis needs</label></li>
<li><input type="checkbox" id="d3"><label for="d3"><strong>Pattern B (default)</strong> when the fetch is a claimed step: <code>access_*</code> → <code>outputs/…</code>; later steps <code>parents:</code> that step</label></li>
<li><input type="checkbox" id="d4"><label for="d4"><strong>Pattern A (exception):</strong> silent <code>dataverse.files</code> / <code>data_files:</code> materialize → <code>data/</code> when fetch is <em>not</em> a replication product</label></li>
<li><input type="checkbox" id="d5"><label for="d5">No full-dataset zip / <code>archive_original</code> unless Pattern C is justified (author scripts need that tree)</label></li>
<li><input type="checkbox" id="d6"><label for="d6">Document direct-download URLs once file ids are known (README or yaml comments)</label></li>
</ul>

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
yaml; do not pretend they succeed in audit.

| Situation | Yaml | Effect |
|----|----|----|
| Missing Mathematica / MATLAB / similar | `incomplete: true` + `requires_engine:` + `blocked_reason:` | Shiny greys Display/Run; “not available” vs “not reproducible”; study partial-replication popup; audit **skips** |
| Proprietary / restricted data | `incomplete: true` + `data_unavailable: proprietary` + `blocked_reason:` | Distinct icon + popup; DAG mark; audit **skips** (unavailable ≠ success/failure) |

Search the deposit for precomputed gold before marking unavailable. Put
a step in the DAG only if it is a **replication claim** (Display /
audit); proprietary prep or other blocked stages off that path belong in
README / study popup — not as orphan Unavailable nodes. Detail: folder
checklist and package skills (`folder_replication.md`,
`openicpsr_to_replicateEverything.md`).

If data lives **elsewhere** (author site, OSF, journal supplement):

<ul class="task-list">
<li><input type="checkbox" id="e1"><label for="e1">Make files <strong>directly accessible</strong> (stable HTTPS URL to the file itself)</label></li>
<li><input type="checkbox" id="e2"><label for="e2">Do not rely on “download the zip and dig inside” as the only path — document a direct file URL once you have it</label></li>
</ul>

### Public study repos

Shiny and registry enrichment fetch the study’s root `replication.yml`
over HTTP.

<ul class="task-list">
<li><input type="checkbox" id="p1"><label for="p1">Study repo is <strong>public</strong> (or otherwise fetchable by the Shiny host)</label></li>
<li><input type="checkbox" id="p2"><label for="p2"><code>repo:</code> / <code>paper.study_repo</code> points at the correct GitHub slug</label></li>
<li><input type="checkbox" id="p3"><label for="p3">Raw <code>replication.yml</code> is reachable (no private-only tree for that path)</label></li>
</ul>

### Lean materials and registry handoff

<ul class="task-list">
<li><input type="checkbox" id="l1"><label for="l1">No ethics / instruments / appendix-only blobs unless a declared step needs them</label></li>
<li><input type="checkbox" id="l2"><label for="l2">No empty placeholder data trees; no scratch / <code>outputs/deposit/</code> / staging committed</label></li>
<li><input type="checkbox" id="l3"><label for="l3">No study-local <code>registry/</code> folder — contributor runs <code>check_and_bake_study(".")</code>; maintainer syncs stubs</label></li>
<li><input type="checkbox" id="l4"><label for="l4">Every table/figure step has a display sink under <code>outputs/</code> (<code>.html</code> / <code>.png</code>) when Display should show it</label></li>
<li><input type="checkbox" id="l5"><label for="l5">Do not commit exhibit TOC under the study repo — audit writes <code>registry/exhibit_toc/&lt;folder&gt;.json</code></label></li>
</ul>

Yaml DAG rules (`steps:`, `outputs:`, `parents:`, format children): see
[Folder replication checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md) — do
not re-learn them here.

------------------------------------------------------------------------

## Next

- [Folder replication checklist](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md)
- [Stata replications](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md)
- [Reanalysis and extension studies](https://replicate-anything.github.io/replicateEverything/articles/reanalysis-studies.md)
