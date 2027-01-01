---
name: folder-replication
description: >-
  Set up a replication study repo for replicate-anything (canonical data/,
  code/, outputs/, replication.yml with a steps DAG), register a registry stub,
  and validate with replicateEverything and testthat. Use when migrating a classic
  registry paper to an external study repo, onboarding a delivered code/data folder,
  or when the user mentions folder-backed replication, study repo, rep-* DOI repos,
  steps DAG, or step inheritance. Yaml names any path that is not the default.
---

# Folder-backed replication study

Turn delivered analysis materials into a **study repository** wired to the [replicate-anything registry](https://github.com/replicate-anything/registry) and [replicateEverything](https://github.com/replicate-anything/replicateEverything).

**One path:** root `replication.yml` is the contract. Canonical folders are `code/`, `data/`, `outputs/`, `truth/`, `tests/`. If a study keeps another structure (`R/`, `maintained/`, generated `steps.R`), yaml must name those paths. The package uses the default location, else the yaml pointer. It does not search the tree.

**Gold example:** [`rep-template`](https://github.com/replicate-anything/rep-template) — minimal `replication.yml`, pure `make_*`/`format_*`, no script footers, registry stub via maintainer sync.

## Architecture (current)

| Rule | Detail |
|------|--------|
| **Yaml is the execute recipe** | `replication.yml` + [run_replication()] are the one verb to run a step. Scripts only define helpers. |
| **Light repo / wiring-not-shipping** | Keep the study **as light as possible**. **Default Pattern B:** surgical access step → `outputs/` via file ids (`?format=original`). Exception Pattern A: silent materialize → `data/` only when fetch is **not** a claimed step. Never full DVN zip unless Pattern C justified. **OpenICPSR:** usually no public file API → commit **needed** inputs under `data/`, still yaml-declare; do not ship unused deposit bulk (`openicpsr_to_replicateEverything.md`). Thin runners; package helpers only. See Step 5. |
| **Minimal step yaml** | Declare `outputs:` (not deprecated `artifact:`). **Omit** empty `parents: []`. Format children: no unused `label:`. Use `description:` for Shiny hover + Display title (`label_full`). If `label:` is omitted, the left menu uses the start of `description:`. |
| **Sidebar sections (optional)** | Root `sidebar:` is one ordered list for exhibit headings **and** the prep/transform block. Include reserved token `Steps` where the data block should appear (e.g. Figures → Key numbers → SI Figures → SI Tables → Steps). Per display step `family:` assigns exhibits; transforms do not need `family: Steps`. Omit `sidebar:` / `family:` for legacy type-run-length Figures/Tables with **Data steps** on top. Do not reuse `group:` (dual-engine paths). Deprecated: `sidebar_data:`. |
| **Pure helpers** | `make_<id>()` / `format_<id>()` only — **no required** `sys.nframe()` footers. Prefer replicateEverything / established packages over study-local utilities. |
| **Readable analysis** | Exhibit scripts are human-readable. Write outcomes, controls, and the estimator in the step script. Prefer no study helper. A helper used by only one step stays in that step. A repeated primary helper lives in a named file such as `code/helper_relogit.R`. See Step 6. |
| **Know your objects** | After prep, names, classes, and keys are known. Write the analysis against that known schema. In general, `stop()` makes sense if things are not as they should be; for these replications, things ought to be as they should be. If Stata uses aliases, replace them with the proper variable names. See Step 6. |
| **Established packages** | Prefer `estimatr`, `margins`, `broom`, `tidyverse`, and similar packages over hand-rolled equivalents. Use `estimatr::lm_robust(..., se_type = "stata")` and `estimatr::tidy()` for linear models with robust or clustered standard errors. Use `sandwich` only when the model is outside what `estimatr` covers. |
| **M studies and R translations** | Apply the know-your-objects, alias, and `lm_robust` + `estimatr::tidy()` rules to M studies (Macartan / Humphreys) and to R translations in general. If importing other people's code, change it minimally. |
| **Code tips** | [get_code()] defaults to `mode = "definitions"`; `mode = "run"` appends the yaml-implied load → make → format recipe from the shared R step plan. Tips are engine-aware (R / Stata / Python). |
| **Two execute paths** | [run_replication()] is the DAG engine. Printed `mode = "run"` is a reader script. Do not make Live Run eval `get_code()`. Both-ways checks compare display fingerprints under the rules in Step 10. |
| **Registry stub** | Maintainer runs [register_study()] (or [refresh_registry()] after batch) from study root yaml — **no** study-local `registry/` handoff folder. |
| **Public maintainer API** | [register_study()], [refresh_registry()], [audit_everything()], [audit_report()]. Contribute: [check_and_bake_study()], [build_study_outputs()]. |

## Target layout (canonical default)

```
rep-<doi-with-hyphens>/
  replication.yml      # full metadata + unified steps: DAG
  README.md
  code/                # one script per step (transform / table / figure / format)
                       # optional named helpers: code/helper_<name>.R
  data/                # raw inputs only; paths relative to repo root
  outputs/             # flat step products: analysis_data.rds, tab_1.html, …
  truth/               # optional published-value CSVs
  notes/
    mismatches.md      # optional memo: explained and unexplained deviations
  tests/
    testthat.R
    testthat/
      test-<id>.R
    substantive/
      helpers.R         # optional shared check helpers (default)
      <step_id>.R
```

Remapped files stay valid when yaml points at them (`code: R/make_fig_1.R`, `helpers: [R/helpers.R]`, `outputs: …`). Do not ask the package to hunt for objects.

`replication.yml` must declare a non-empty **`steps:`** block and write products
under **`outputs/`**. `prep:` / `replications:` (and `requires:` / `depends_on:` /
`artifact:` / `output:` / `stata_output:`) are a **hard error** as of
replicateEverything 0.7 — there is no legacy fallback.

Registry keeps **stub only**:

```
registry/studies/<folder>.yml   # lightweight stub (DOI, title, study_repo link)
```

## Naming conventions

| Item | Rule | Example |
|------|------|---------|
| Registry `folder` | From `index.csv`; often DOI with `/` → `_` | `10.1177_00491241211036161` |
| Study repo name | `rep-` + DOI with `/` → `-` | `rep-10.1177-00491241211036161` |
| GitHub slug | `replicate-anything/<study-repo-name>` | `replicate-anything/rep-10.1177-00491241211036161` |
| Replication ids | `tab_1`, `fig_1`, … | Match `replication.yml` |

## Workflow checklist

Copy and track progress:

**Every study repo must declare `maintainer:` (name + email) and should declare
`collections:` (APSR, PED, World Bank, IPI, M, rE, AER, …) in root `replication.yml`.**
These fields copy into the registry stub and `index.csv` (via [refresh_registry()] /
[register_study()]) for the Studies tab filter and maintainer link.

**Also declare `paper.source_repository`:** URL of the original data / materials
deposit (Dataverse, OpenICPSR, World Bank catalog, GitHub analysis repo, personal
archive, etc.). May be a **yaml list** when there are multiple official sources
(first entry is primary for single-field consumers; Shiny shows an icon per
source). Distinct from `paper.study_url` (this study’s GitHub materials
repo); for a template with no external deposit they may be the same URL. Shiny
shows **Source repository** with a kind icon inferred from the URL (Dataverse,
OSF, World Bank, ICPSR/OpenICPSR, Git, replicateEverything); other http(s) URLs
fall back to **personal**. Legacy aliases `source_url` / `source_repo` are still
read. [check_and_bake_study()] FAILs when the field is missing on **DOI**
studies; handle-only / unpublished local scaffolds may omit it (PASS with a
registry-prep reminder). [audit_everything()] / [audit_report()] surface
source-repository gaps in the registry.


```
- [ ] 1. Inventory delivered materials (scripts, data, outputs)
- [ ] 2. **Reconstruct the step DAG from the original repo** (README order, file I/O, shared prep) — Step 1b
- [ ] 3. Create GitHub study repo (empty) + local clone as monorepo sibling
- [ ] 4a. **Search all code** for R, Stata, and Python dependencies (Step 4a)
- [ ] 4b. **Write `replication.yml`** — languages, deps, **steps:** DAG, **maintainer**, **collections** (Step 4b)
- [ ] 5. Structure repo: code/, data/, outputs/; **prefer remote data wiring** (Step 5); add Stata install/probe helpers if needed
- [ ] 5b. **Light-repo pass** — no study-local download R; document fetch URLs; Pattern B commit only when no API (Step 5)
- [ ] 6. Refactor code into one script per step; make_<id>() + format_<id>() where needed. Analysis stays explicit and readable (Step 6).
- [ ] 6b. **Verify code file links** — `source()` / `do` paths resolve, and `get_code(mode = "run")` runs from the study root (Step 6b)
- [ ] 7. Build outputs; write outputs/manifest.json
- [ ] 8. Add testthat tests (run_replication + output match)
- [ ] 8b. Add published-value checks: `truth/<step_id>.csv` (`claim_id`, locators, `value_published`, `digits`/`tolerance`, `source`; `value_corrected` only with an erratum) + thin `tests/substantive/<step_id>.R`. Yaml `truth:` only when the CSV is not at the default. Partial coverage OK. Record `digits` as printed in the paper. Counts use `digits = 0` and `tolerance = 0`. Tolerance is one unit in the last printed place, or a larger recorded slack. See **Published-value tolerances** and **Display colors** below and vignette *Folder replication checklist* § Substantive checks. Gold: `rep-template`.
- [ ] 9. Maintainer: **`register_study()`** (no study-local `registry/`); **`refresh_registry()`** so `index.csv` has repo, **collections**, **maintainer**, **languages**
- [ ] 10. Remove code/data from registry study folder (if migrating)
- [ ] 11. Verify replicateEverything + Shiny (Display + Run + system compatibility check)
- [ ] 11b. **Parents + Shiny Live Run** — parent `outputs:` sinks baked+committed (or leaf self-contained with tracked inputs); see section below
- [ ] 12. Commit and push study repo + registry
```

## Step 1 — Inventory

For each table/figure identify:

- **id** (`tab_1`, `fig_1`, `analysis_data`, …)
- **type** (`transform` | `table` | `figure` | `format`)
- **parents** — which upstream step outputs (or raw `data/` files) this step reads
- **data** / **inputs** paths (raw roots under `data/` or prior `outputs/…`)
- **outputs** — files this step writes under `outputs/`
- **analysis** logic → `make_<id>(data)` in the step script
- **display** logic → `format_<id>(object)` when yaml lists `format:` (often a separate `type: format` child)
- **engine** (`r`, `stata`, `python`) — from file extension or author README
- **dependencies** — note any `library()`, `ssc install`, `import` (full list comes in Step 4a)

## Step 1b — Reconstruct the step DAG from the original repo

**The DAG is not invented in yaml — it is recovered from the author delivery.**

replicateEverything runs steps in dependency order (`parents:` edges). Getting the
graph wrong breaks live Run, Shiny pipeline display, and extension studies that
`inherit:` upstream steps. Before writing `replication.yml`, trace the **actual**
author pipeline.

### Sources to read (in order)

| Source | What to extract |
|--------|-----------------|
| **README.txt / author guide** | Numbered pipeline (step 0 = merge data, step 1 = tables, …) |
| **Master `.do` / driver scripts** | `use`, `merge`, `save`, `esttab using …` — file I/O chain |
| **Per-table/figure scripts** | Which processed `.dta` or CSV each output reads |
| **Notebooks / `(RCODE)_*.R`** | Inputs loaded from `data/raw` vs `data/processed` |
| **Existing outputs in the zip** | Intermediate files authors expect to exist |

### Agent workflow

1. **List raw roots** — files under `data/` that no script in the repo produces (only consumed). These have **no parent step**; cite them in downstream `inputs:` / `data:`.
2. **Walk README order** — each numbered author step becomes one or more `type: transform` steps (or a table/figure if it only produces a display output).
3. **Follow writes** — every `save`, `export`, `write.csv`, `ggsave` becomes an `outputs:` path. Use flat `outputs/<step_id>.<ext>` for transform steps (e.g. `outputs/analysis_data.rds`); display sinks use `outputs/<id>.html` or `.png`.
4. **Split shared prep** — if three tables all `use` the same constructed `.dta`, declare **one** transform step and set `parents: [that_step]` on each table (do not duplicate prep inside every table script).
5. **Wrapper granularity** — prefer author wrappers / master scripts as DAG nodes (e.g. one batch transform feeding many thin tables), **not** one node per policy or micro-script when the README runs them in batch. OpenICPSR AER packages often have ~100 policy `.do` files feeding a handful of wrappers — map README tables, then collapse.
6. **Parallel engines** — when authors ship both Stata and R for the same table, use **separate step ids** (`tab_1`, `tab_1_stata`) with optional `group: tab_1`. They may read different inputs (raw vs cleaned) if that matches the author code. For **multi-language paths** (one claim that needs two engines together, e.g. Stata+R vs Stata+Mathematica), see **Multi-language path alternatives** below.
7. **Format children** — when Display needs HTML/PNG but analysis returns a model or temp file, add `type: format` with `parent: <table_or_figure_id>` (or rely on auto-generated `<id>_format` from legacy migration).
8. **Blocked / unavailable steps** — before marking unavailable, search deposit + study for **precomputed** outputs. Then declare `incomplete: true` plus a structured class (see **Blocked steps** below). **Put a step in the DAG only if it is a replication claim** (Display/audit); proprietary prep or other blocked stages that are *not* on the path to a claimed output belong in README / study popup — not as orphan Unavailable nodes in `steps:`.
9. **Draw the graph** — sanity-check: every non-root input is either under `data/` or produced by a listed parent; no cycles; `given = "parents"` on a table only requires immediate parents' `outputs/` to exist.

### Multi-language path alternatives

When one claim has alternative **engine paths** (not classic bilingual “R *or* Stata”
for the same table, but paths that each use multiple languages — e.g. Stata
orchestrator + R kernel vs Stata + Mathematica kernel):

```yaml
  - id: compute_mvpf_main
    group: compute_mvpf_main
    languages: [stata, r]          # path label → [Stata / R]
    engine: stata                  # dispatch engine for run_replication
    code: code/compute_mvpf_main.do
    outputs: [outputs/compute_mvpf_main/compiled.dta]
    # description: note R is a translation of Mathematica when relevant

  - id: compute_mvpf_main_mathematica
    group: compute_mvpf_main
    languages: [stata, mathematica]  # → [Stata / Mathematica]
    engine: stata
    code: code/compute_mvpf_main_mathematica.do
    outputs: [outputs/compute_mvpf_main_mathematica/compiled.dta]
    incomplete: true
    requires_engine: mathematica
```

- Reuse existing `group:` (same claim). Each sibling keeps its own `id`,
  `engine`, `code`, `outputs`, and gap fields.
- Per-path `languages:` drives Shiny **path boxes** (paired language icons
  inside a bordered control; tooltips / a11y use `[Stata / R]` |
  `[Stata / Mathematica]`). Selection drives Display / Run / Code.
  Multi-path transform groups stay under **Data steps** in yaml / DAG order
  (not promoted ahead of ordinary prep).
- Gap paths reuse `incomplete:` + `requires_engine:` — wrench in Run slot;
  [shiny_step_show_display()] omits Display when there is no sink; Code stays
  available.
- Select in R with `language = "r"` or `language = "mathematica"` (matches the
  distinguishing path language, even when `engine: stata`).
- Prefer one language per *path role*; label translations in `description`
  (e.g. R cost-curve = translation of Mathematica).

Classic bilingual tables (single language per sibling, different `engine:`) keep
the icon-pill UI — do not add multi-item `languages:` unless you want path boxes.

Example (Fearon & Laitin):

```
data/repdata.dta  →  analysis_data  →  tab_1 (R, reads outputs/analysis_data.rds)
                └────────────────→  tab_1_stata (Stata, reads raw data/repdata.dta)
```

Reference repos: `rep-10.1017-S0003055403000534`, `rep-10.1017-s0003055426101749`.

### Step types (0.6+)

| `type` | Role | Shiny sidebar |
|--------|------|---------------|
| `transform` (aliases: `prep`, `pipeline`, `step`) | Build intermediate datasets | Data steps (sidebar) |
| `table` / `figure` | Analysis + display sink | Tables / Figures |
| `format` | Format parent output for Display | Hidden (runs with `format = TRUE`) |

**Labels** name the **output** (`Table 1`, `Analysis dataset`). Put methodology in `description`
(Shiny hover tooltip and Display title via `label_full`; also prep captions and DAG tips).

**Format children** need `type: format` + `parent:` in unified `steps:` yaml (not auto-inferred
from `make_*`/`format_*` alone). Omit `label:` on format steps — they are hidden from the
sidebar and labels are unused there.

**Common step fields**

| Field | Purpose |
|-------|---------|
| `id` | Stable key for code (`make_<id>`), DAG, Run, tests, inheritance |
| `type` | `table` / `figure` / `transform` / `format` — sidebar + run behavior |
| `label` | Short Display / DAG name (skip on format children) |
| `description` | Longer caption: Shiny hover + Display title; prep caption parenthetical (keep short; truncated in UI) |
| `path_note` | Optional short path-box caption (e.g. “R is a translation of Mathematica”); also preferred in prep Display captions |
| `parents` | Upstream step ids (default none); raw `data/` files go in `inputs:` / `data:` |
| `engine` | `r` (default), `stata`, or `python` |
| `code` | Script path defining `make_*` / `format_*` |
| `format` | `format_*` name or helper `.R` path (on the table/figure parent) |
| `data` / `inputs` | Files loaded or declared as inputs |
| `outputs` | Files written under `outputs/` (first displayable path is used for Shiny Display) |
| `products` / `display_products` | Optional real data products for Display when `outputs:` is a `.done` marker |
| `dependencies` | Step-level R packages (unioned with `paper.dependencies`) |
| `incomplete` | `true` when the step cannot be produced here — **audit skips** (not success/fail) |
| `requires_engine` | System engine token when missing engine is the block (`mathematica`, `matlab`, …) |
| `data_unavailable` | Data-access class when proprietary/restricted/missing data is the block (`proprietary`, …) |
| `blocked_reason` | Human text for Shiny hover / tooltips on `incomplete:` / engine / data gaps |
| `shiny_run` | `false` to disable **Shiny Live Run only** (greyed Run; fixed label `[live run not available on shiny]`). Display / Code / package `run_replication()` / bake / audit are unchanged. Prefer this over `incomplete:` when the step still runs from R. Default `true` (omit when runnable). |
| `group` | Logical claim id when siblings are alternatives (classic bilingual or multi-language paths) |
| `languages` (step) | Languages on this **path** (e.g. `[stata, r]`) — Shiny path-box label when grouped |
| `languages` (root) | Study engines for registry / system checks |

### Blocked steps (`incomplete:` / engines / proprietary data)

Three **distinct** classes — do not conflate them with audit fail/timeout:

| Class | Declare | Messages / UX | Audit |
|-------|---------|---------------|-------|
| Missing system engine | `incomplete: true` + `requires_engine: mathematica` (+ `blocked_reason:`) | “`{output} not available because of missing {Engine} engine`” vs “`… not reproducible …`” when baked; Shiny **hammer** in Run slot; Mathematica (etc.) icon; study **partial-replication** popup | Skipped |
| Proprietary / restricted data | `incomplete: true` + `data_unavailable: proprietary` (+ `blocked_reason:`) | **Padlock** in Run slot + study popup; DAG mark | Skipped (unavailable ≠ success/failure) |
| Other incomplete | `incomplete: true` + `blocked_reason:` | Generic not available / not reproducible | Skipped |
| Shiny Live Run off (step still package-runnable) | `shiny_run: false` | Greyed **Run** + `[live run not available on shiny]`; Display + Code unchanged | **Runs** (not a gap) |

**Do not** use `incomplete: true` merely to hide a heavy step from Shiny Live Run — that also skips package bake / `run_replication()` / audit. Use `shiny_run: false` for Shiny-only disable.

**Rule of thumb — DAG membership:** put a step in `steps:` **only if it is a
replication claim** (something you want in Display / audit). Proprietary prep
(or other blocked pipeline stages) that is **not** on the path to a claimed
output belongs in documentation / study popup / README — **not** as orphan
Unavailable nodes in the DAG.

**Before** concluding unavailable: grep the deposit and study for precomputed gold
(`outputs/`, results folders, paper supplements). Empty OpenICPSR placeholders ≠
“no gold exists.” Prefer fail-fast helpers (`step_blocked_reason()`,
`missing_engine_message()`, `study_partial_replication_notice()`) over silent
disappearance.

Partial-replication study popup is driven by yaml `incomplete:` /
`requires_engine:` / `data_unavailable:` and may be enriched from the latest
registry audit snapshot (failures/timeouts) — see Shiny + `run_replication.R`.
For **unavailable claimed** steps in Shiny with `data_unavailable:`: still show
Code; replace Run with a **padlock** (click → availability message); no separate
Unavailable badge or strikethrough needed. Engine gaps (`requires_engine` /
audit missing-engine skip): same pattern with a **hammer/tool** in the Run slot
(`check_study_submission.md`). Studies list shows padlock/hammer beside languages.

**Edges:** `parents: [step_a, step_b]` only — `requires:` / `depends_on:` are a hard error. Raw files are not parents — list them under `inputs:`.

**Running:**

```r
run_replication(doi, "tab_1", given = "parents")   # default: live run; parent outputs must exist
run_replication(doi, "tab_1", given = "nothing") # run full upstream pipeline first
run_replication(doi, "tab_1", given = "prep_data") # assume prep_data done; run rest
run_replication(doi, "tab_1", force = FALSE)       # reuse existing upstream outputs/ if present
```

Display uses precomputed `outputs/`; [run_replication()] defaults to `force = TRUE` (live Run).

See `inst/docs/step-dag-design.md` in the package for `given` downward-closure rules.

### Parents + Shiny Live Run (study authors)

**Shiny Live Run runs the selected leaf only.** It does **not** re-execute DAG
parents. Same as [run_replication()] with `given = "parents"` and `force = TRUE`:
`force` recomputes the **target** only; missing parent sinks are **not**
auto-rebuilt — the leaf fails with a clear bake/commit message if its inputs
are not already on disk in the study clone (or resolvable from shared `data/`).

Before registry sync, **verify that every parent `outputs:` sink a
Shiny-runnable display step needs is git-tracked** (or that the leaf is
self-contained with tracked inputs, or that oversized root `.dta` resolve from
shared `data/<study_folder>/` — see **Shiny Server (large files)** below).
Local `run_replication` can look fine because `materialize_declared_data`
fetches Dataverse — **that is not proof Shiny Live Run will work** on a thin
server clone.

#### Rules

1. **Bake + commit parent sinks** under `outputs/` for every parent a
   Shiny-runnable table/figure needs, **or** make the leaf self-contained with
   **tracked** inputs (no undeclared fetch at Live Run time).
2. **Pattern A / Dataverse:** if a figure reads `data/raw/foo.csv` with **no
   parent step**, that file must stay **git-tracked** (or Live Run breaks after
   thin clone). Prefer a parent `access_*` / transform that writes
   `outputs/…`, then bake + commit that sink.
3. **Large gitignored root data** — multi-hundred-MB `.dta` may stay out of
   study git. Place basenames under monorepo/server
   `data/<study_folder>/`. [ensure_study_data_files()] links/copies into the
   study tree at run time. Prefer committing sinks ≤ ~50 MB under `outputs/`.
4. **`shiny_run: false`** — escape hatch when Live Run cannot be made
   offline-safe; Display can still show baked artifacts. Prefer this over
   `incomplete: true` when the step should still run from R / bake / audit.
5. **Do not** treat a green local `run_replication` (with materialize) as
   evidence that Shiny Live Run will succeed.

Motivating shape (e.g. a figure that once read a Pattern-A CSV): add
`access_*` → committed `outputs/…`, set `parents: [access_*]` on the figure,
bake the parent sink — then Live Run only needs the leaf.

#### Anti-patterns

| Avoid | Do instead |
|-------|------------|
| Declare `parents:` but do not commit parent sinks | Bake + commit every parent `outputs:` the leaf reads |
| Gitignore the only input the leaf reads (no parent bake) | Track the input, or add a parent access/transform → committed `outputs/` |
| Rely on Pattern A materialize for Shiny Live Run | Prefer Pattern B access → baked `outputs/`, or commit the raw root |
| Commit multi-GB junk into study git | Stage under shared `data/<study_folder>/` (app-sibling on server) |
| Assume local Run proves server Live Run | Test against a thin clone / missing-cache state |

Cross-links: `dataverse_to_replicateEverything.md` (Pattern A vs B),
`include_study_in_registry.md` (pre-sync check), `check_study_submission.md` § C.

### Extension / reanalysis studies

When a repo reuses another study's prep but replaces analysis:

```yaml
paper:
  extends:
    repo: replicate-anything/rep-10.1017-S0003055403000534
    ref: main
    doi: 10.1017/S0003055403000534
steps:
  - inherit: prep_data
  - id: tab_1
    type: table
    parents: [prep_data]
    code: code/tab_1.R
  - inherit: tab_1_format
    code: code/format_ext.R   # only when path differs from base; same-path code/tab_1.R is auto-detected
```

Only declare steps the extension **uses** (`inherit:` or local `id:`) — not every step from the base repo. Inherited format steps source **extension** code when the inherited `code:` path exists locally (same path as base is enough). Inherited steps run in the **base** checkout; extension steps read base `outputs/`. See vignette `reanalysis-studies` and `inst/docs/step-inheritance.md`.

## Step 2 — Create the study repository

**GitHub:** create an empty repo under `replicate-anything` (no README if you will push an existing tree).

**This machine:** `gh` may be unavailable. Alternatives:

- GitHub web UI → New repository
- Or after local `git init`, add remote and push once the empty repo exists

```bash
cd rep-<doi-hyphenated>
git init -b main
git remote add origin https://github.com/replicate-anything/rep-<doi-hyphenated>.git
```

Place the folder as a **sibling** of `registry/` and `replicateEverything/` in the monorepo for local dev.

## Step 4 — `replication.yml` (dependency search + construction)

**`replication.yml` is the contract** between the study repo and replicateEverything. Shiny, live Run, and **Check system compatibility** read only what you declare here — they do not guess study-specific packages or pipeline order. **Infer the step DAG from the original repo (Step 1b), search the code for dependencies (Step 4a), then write yaml (Step 4b).**

### Step 4a — Search for all libraries and dependencies

Before drafting yaml, **search the entire study tree** (delivered folder and/or refactored `code/`) and collect every external dependency. Do not rely on memory or a single main script.

**Agent rule:** run ripgrep (or equivalent) across `code/`, `data/`, notebooks, and the author README; deduplicate; map each hit to the correct yaml field (R vs Stata vs Python). Re-run the search after refactoring — new `library()` / `import` calls often appear when scripts are split.

| Engine | Search patterns (examples) | Yaml destination |
|--------|---------------------------|------------------|
| **R** | `library(`, `require(`, `requireNamespace(`, `::` on package names | `paper.dependencies:` (study-wide; CRAN strings or maps with `github:`/`url:`) |
| **Stata** | `ssc install`, `net install`, `ado install`, `github install`; commands like `reghdfe`, `esttab`, `eststo`, `ftools`, `ivreg2`, `outreg2` | `stata_packages:` (study-wide SSC ado names) |
| **Python** | `^import `, `^from ` in `.py`; notebook `pip install`; `requirements.txt` | `python_dependencies:` (study-wide PyPI names) |
| **All** | Author README / `README.txt` “Requirements”, “Software”, numbered install steps | Cross-check; README often lists Stata SSC stacks authors forgot to script |

Example searches (adjust paths to the study):

```bash
# R packages
rg -n "library\\(|require\\(|requireNamespace\\(" code/ --glob "*.{R,r}"

# Stata user-written commands and installs
rg -n "ssc install|net install|ado install|github install" code/ --glob "*.do"
rg -n "\\b(reghdfe|esttab|eststo|ftools|ivreg2|outreg2|reghdfe|xttabond)\\b" code/ --glob "*.do"

# Python
rg -n "^(import |from )" code/ --glob "*.py"
rg -n "pip install|!pip" code/ --glob "*.{py,ipynb}"
```

**Also check:** `DESCRIPTION` (if migrating from an R package), `requirements.txt`, `renv.lock`, `environment.yml`, and `install_*.do` / `install_*.R` the authors shipped.

**Deduplicate into three lists:**

1. **R** — CRAN package names as bare strings. Non-CRAN packages must use an explicit map (`name:` + `github: owner/repo` or `url:`); never leave a bare name that is not on CRAN (replicateEverything will not invent a GitHub URL).
2. **Stata (SSC)** — ado command names for `stata_packages:` (e.g. `reghdfe`, `estout`, `ftools`). When **`reghdfe` appears anywhere in `.do` files, also list `require`** — SSC `reghdfe` 6.x depends on it and tables fail at runtime without it even when `help reghdfe` works. replicateEverything auto-installs from SSC and auto-probes (`which` + `help`; refreshes the `ftools` / `reghdfe` / `require` stack when needed).
3. **Python (PyPI)** — distribution names (`scikit-learn`, not `sklearn`).

**Do not** put Stata ado names in `paper.dependencies` or R `dependencies:`.

### Step 4b — Construct `replication.yml`

Use the inventory from Step 4a and the DAG from Step 1b. **Declare languages explicitly** so Shiny system compatibility knows what to probe.

**Minimal full study (unified `steps:` block):**

```yaml
paper:
  doi: https://doi.org/10.1177/00491241211036161
  title: "..."
  journal: "..."
  year: 2022
  author: "Family, Given and Family, Given"
  study_folder: rep-10.1177-00491241211036161
  source_repository: https://macartan.github.io/code/2022_markov.html
  dependencies:
    - ggplot2
    - haven
    # Non-CRAN only with an explicit source (never invent a GitHub URL):
    # - name: somepkg
    #   github: owner/repo

repo: replicate-anything/rep-10.1177-00491241211036161

maintainer:
  name: Jane Maintainer
  email: maintainer@example.org

collections:
  - M

languages:
  - r
  - stata

python_dependencies:
  - pandas

stata_packages:
  - reghdfe
  - require
  - estout

steps:
  - id: build_data
    type: transform
    label: Build analysis dataset
    # omit parents when root (no empty parents: [])
    inputs:
      - data/raw/survey.dta
    outputs:
      - outputs/build_data/analysis.dta
    engine: stata
    code: code/steps/build_data.do

  - id: fig_1
    type: figure
    label: Figure 1
    description: Short caption for Shiny hover / Display title
    parents:
      - build_data
    engine: r
    inputs:
      - outputs/build_data/analysis.dta
    code: code/fig_1.R
    format: format_fig_1
    outputs:
      - outputs/fig_1.png

  - id: fig_1_format
    type: format
    # no label: on format children (unused / hidden from sidebar)
    parent: fig_1
    code: code/fig_1.R

  - id: tab_1
    type: table
    label: Table 1
    parents:
      - build_data
    engine: stata
    inputs:
      - outputs/build_data/analysis.dta
    code: code/tables/tab_1.do
    format: code/helpers/format_stata.R
    outputs:
      - outputs/tab_1.html
```

**Gold minimal R table:** copy field comments and layout from `rep-template/replication.yml` (root step omits `parents:`; `outputs:` only; format child without `label:`).

There is no legacy loader — `prep:` + `replications:` + `artifacts/` yaml raises a
hard error (`normalize_study_steps()`). Every study must ship a `steps:` DAG and
write products under `outputs/`.

**Construction rules:**

| Yaml field | Source |
|------------|--------|
| `steps:` | **Step 1b** — DAG from original repo (parents, inputs, outputs) |
| `languages:` | Union of engines across all steps |
| `paper.dependencies` | All unique CRAN packages from R scripts and format helpers |
| `python_dependencies:` | All unique PyPI names from Python scripts/notebooks |
| `stata_packages:` | User-written ado names from `.do` files — include **`require`** whenever **`reghdfe`** is listed |
| `maintainer:` | **Required** — name + email |
| `collections:` | Tags copied to registry `index.csv` |
| `steps[].parents` | Immediate upstream steps (omit when none — do not write `parents: []`) |
| `steps[].outputs` | Files this step produces under `outputs/` (first displayable html/png/rds/svg is what Shiny Display reads). `outputs:` only — `artifact:` / `output:` / `stata_output:` hard-error. |
| `steps[].description` | Longer caption: Shiny hover + Display title |
| `steps[].engine` | `r`, `stata`, or `python` — must match `code:` extension |
| `steps[].dependencies` | **R only** — extra CRAN packages for that step |

**Step inputs:** Prefer `inputs:` (list of paths this step reads). Optional
`data:` is an older alias for the same execute paths — `replication_data_paths()`
prefers `data:` when both are set; for simple studies list the file once under
`inputs:` only (do not duplicate the same path under both).

**Shiny Server / monorepo (large files):** place basenames at
`data/<study_folder>/<basename>` beside the Shiny app (or under the monorepo
root locally). Use the study repo folder name (`paper.study_folder` or
`rep-<doi-with-hyphens>`), not the registry stub folder (`10.x_y`).
[ensure_study_data_files()] resolves study checkout → sibling monorepo study →
`<study_data_root>/data/<study_folder>/`. On the WZB host the app root is
typically `/wzb/samba/user/ipi/ShinyApps/replicate` with sibling `data/`.
Set `options(replicateEverything.study_data_root = …)` only when the app cwd
is not that root. Prefer baking ≤ ~50 MB parent sinks into study `outputs/`
git; keep multi-hundred-MB `.dta` in shared `data/` only.

**Tables without format step:** omit `format:`; declare the `.html` product under `outputs:`.

**Validate yaml before moving on:**

```r
yaml::read_yaml("replication.yml")
replicateEverything::describe_study_dag(meta)  # after parsing — sanity-check graph
replicateEverything::check_study_compatibility("<doi>")
replicateEverything::install_dependencies("<doi>")
```

From the study repo root, `describe_study_dag("local")` /
`list_replications("local")` work the same way without a parsed `meta`
object or any registry — no DOI required.

### Step 4c — replicateEverything conventions (no package hardcoding)

The **replicateEverything** package reads study metadata only — it does not embed study-specific package names or install commands. Every folder-backed study must declare what the package needs in **replication.yml** and helper scripts under **code/helpers/**.

### Required for all folder-backed studies

| Item | Location | Purpose |
|------|----------|---------|
| Full `replication.yml` | repo root | `paper:`, **`steps:`** DAG, `repo:` slug |
| `languages:` | top-level (recommended) | `r`, `stata`, `python` — used by system compatibility check |
| `code:` per step | `code/<id>.R` or `.do` | Live Run executes this |
| `outputs:` per step | `outputs/<id>.{html,png,…}` | Shiny Display tab |
| Registry stub | `registry/studies/<folder>.yml` | Points to study repo; not the full yaml |

If `languages:` is omitted, engines are inferred from `engine:` / `code:` extensions on steps.

**System compatibility** (Shiny button or `study_system_compatibility()`) reads only yaml declarations and probes this machine — no installs. Declare everything explicitly:

```yaml
languages:
  - r
  - stata
  - python

paper:
  dependencies:
    - ggplot2
    - haven

python_dependencies:
  - pandas

stata_packages:
  - reghdfe
  - estout

stata_deps_probe: code/helpers/probe_stata_deps.do   # optional
stata_dependencies:
  - code/helpers/install_stata_deps.do              # optional
```

### Maintainer API

Studies use the **same maintainer functions** for dependency setup:

| Task | Function |
|------|----------|
| Probe machine | `check_study_compatibility(doi)` |
| Install deps | `install_dependencies(doi)` |
| Registry bulk install | `install_dependencies("everywhere")` |
| Artifact root | `study_output_dir(meta, ctx)` — default **`outputs/`**; yaml `outputs:` may remap |

**Build** uses [build_study_outputs()]. Declare yaml fields (`languages:`, `paper.dependencies`, `python_dependencies:`, `stata_*`).

### Stata studies — declare packages in yaml (default)

**Most studies only need a list:**

```yaml
languages:
  - stata

stata_packages:
  - reghdfe
  - require
  - estout
  - ftools
```

replicateEverything **auto-generates** maintainer install and compatibility probe from this list:
- `ssc install <pkg>, replace` for each package (`estout` → probes `eststo`)
- `ftools, compile` when `ftools` or `reghdfe` is listed
- Installs **`require`** when `reghdfe` is listed (SSC 6.x dependency)
- Refreshes broken GitHub `reghdfe` 6.x stacks on shared servers

Maintainers: `install_dependencies(doi)` once. Live Run and Shiny probe only.

| Field | When to use |
|-------|-------------|
| `stata_packages:` | **Default** — SSC ado command names from your `.do` files |
| `stata_deps_probe:` | Optional custom check-only `.do` (rare; e.g. non-SSC probes) |
| `stata_dependencies:` | Optional custom install `.do` (rare; GitHub-only stacks, exotic pins) |

**Do not** call install scripts from table/prep runners or `init_study_paths.do`.

### R / Python replications

| Field | Example | Purpose |
|-------|---------|-------------|
| `languages:` | `[r, python]` | Engines for system compatibility check |
| `dependencies:` (paper) | `[ggplot2]` or `{name: pkg, github: owner/repo}` | R packages (CRAN string, or explicit `github:`/`url:`) |
| `python_dependencies:` | `[pandas]` | Pip packages (study-wide; preferred over per-entry lists) |
| `code:` ending in `.py` / `.ipynb` | `code/fig_1.py` | Python engine |
| `format:` | `format_fig_1` or `code/helpers/format_stata.R` | Display step when artifact is HTML/PNG |

### Outputs and data (summary)

- **`outputs:`** — canonical step products; the first displayable path (html/png/rds/svg) is what Shiny Display reads.
- **Data (light repo, default Pattern B)** — surgical access → `outputs/`; gitignore fetched binaries; document URLs.
- **Pattern A** — `dataverse.files` materialize → `data/` when fetch is not a claimed product.
- **Commit fallback only when no fetch API** — ≤50 MB under `data/`; larger → registry data area.

### Checklist before opening a PR

```
- [ ] Step 1b: DAG traced from author README / scripts; parents match real file I/O
- [ ] Step 4a: dependency search re-run after final code layout
- [ ] Step 5 / light-repo: remote wiring preferred; no study-local download helpers; URLs documented
- [ ] replication.yml: languages + deps + steps: complete; each code:/inputs:/outputs: path exists
- [ ] describe_study_dag() / Shiny pipeline view looks correct
- [ ] check_study_compatibility() passes (or documents expected gaps)
- [ ] outputs/ committed; manifest if used
- [ ] Parent sinks for Shiny-runnable leaves are **git-tracked** (or leaf self-contained with tracked inputs) — see **Parents + Shiny Live Run**
- [ ] Registry stub + index.csv repo column updated
- [ ] study tests: testthat::test_dir("tests/testthat")
- [ ] audit_everything() or package tests pass with fixture study
```

## Step 5 — Data files (light repo: wire first, commit only when needed)

Live replication (Shiny **Run**, fresh clone) needs inputs on disk at run time.
Prefer **fetching from the original deposit** into a local cache over shipping
binaries in git. Keep the study repo **as light as possible**.

### Decision order

| Situation | Action |
|-----------|--------|
| Public Dataverse/ICPSR file id(s) known | **Pattern B (default):** surgical `access_*` step (`engine: dataverse`) → `outputs/…`. Document `api/access/datafile/<id>?format=original`. Gitignore fetched binaries. Later steps `parents:` the access step. |
| Many raw roots; fetch is **not** a claimed product | **Pattern A (exception):** declare under `dataverse.files` / `data_files:` → package materialize into `data/` (internal helper; prefer yaml declaration + bake). |
| Author scripts need deposit layout | **Pattern C:** manifest with **file ids** (surgical per-file into `outputs/deposit/`). Use `fetch: archive_original` **only** when file ids cannot reconstruct the needed tree — document why. |
| No usable fetch API (private / offline / **OpenICPSR** typical) | **Commit fallback:** download once to `original_studies/`; commit **only needed** inputs ≤50 MB under `data/`; yaml-declare; do not ship unused deposit bulk. Else registry data area. See `openicpsr_to_replicateEverything.md`. |

```yaml
# Pattern B — surgical access step (preferred)
dataverse:
  doi: https://doi.org/10.7910/DVN/…
  server: dataverse.harvard.edu
  dataset: "10.7910/DVN/…"
  file_id: "12345678"
  original: true

steps:
  - id: access_data
    type: transform
    engine: dataverse
    file_id: "12345678"
    original: true
    outputs:
      - outputs/data.dta
```

**Surgical pull:** download **only** needed file ids — never the whole Dataverse
dataset zip “just in case”. **Do not** invent study-local download R.

**Do not** blanket-gitignore `data/` when using the commit fallback — that silently
drops committed inputs. For Pattern A/B, gitignore **named** fetched binaries only.

Recommended `.gitignore` fragments:

```gitignore
.Rproj.user/
*.log
outputs/staging/

# Pattern A — list each fetched binary by name (examples):
# data/raw/analysis.dta
# outputs/data.dta

# Pattern B — only exclude inputs too large for git (>50 MB), by name
```

### Size rules (when you must commit — Pattern B)

| File size | Handling |
|-----------|----------|
| **≤ 50 MB** | Commit under `data/` so clones work offline. |
| **> 50 MB** | Keep out of git. Stage under `registry/data/<folder>/` for server deploy; document source in `data/raw/README.md`; rely on precomputed `outputs/` for Display. |

### Functions / helpers

Studies provide **wiring and thin runners**, not duplicated fetch utilities.
Prefer `engine: dataverse` and package Dataverse helpers over study-local
`httr::GET` / `download.file`. Grep for accidental study-local downloads before
submit (see `check_study_submission.md` § B).

Full Dataverse patterns (B default / A / C): skill
`dataverse_to_replicateEverything.md`.

## Step 6 — Code scripts (`code/<id>.R` or `.do`)

Each **table/figure** script defines `make_<id>()` and, where needed,
`format_<id>()`. Yaml + [run_replication()] are the execute path — no
interactive footer required.

The printed script is what a reader runs. Write the analysis so that reader
can see the outcomes, the controls, and the estimator without opening another
file. Prefer no study helper. Keep nested functions limited: a short loop over
an explicit list is fine; a chain of local wrappers that hide the model is not.

**Know your objects. Avoid unnecessarily defensive code.** After prep, names,
classes, and keys are known. Write `make_<id>()` and `format_<id>()` against
that known schema. Use the stored names directly. In general, `stop()` makes
sense if things are not as they should be. For these replications, things
ought to be as they should be, so analysis and prep should not add `stop()`
schema checks, missing-column guards, alias fallbacks, or blanket class
conversions. Keep a conversion only when the shipped object actually needs it
(for example `haven_labelled` still present).

**If Stata uses aliases, replace them with the proper variable names.** Stata
may abbreviate a stored name (`Faction_R` for `Faction_Rand`, `FCHemb` for
`FCHembedded`). Write the R analysis against the stored names. Keep extra
alias copies and fallbacks out of the code.

**M studies and R translations.** Apply these coding rules to M studies
(Macartan / Humphreys) and to R translations in general. If importing other
people's code, change it minimally.

```r
make_tab_4 <- function(data) {
  outcomes <- c("DELINKED", "EMPLOY", "DEMBELIEF", "ACCEPTED")
  controls <- c(
    "DISTRUST", "DISSATISFIED", "age", "gender", "MENDE", "EDUCATE", "POOR",
    ...
  )
  lapply(outcomes, function(y) {
    fit <- stats::glm(..., family = stats::binomial(link = "probit"))
    margins::margins(fit, vcov = ...)
  })
}
```

Prefer established packages over hand-rolled calculations:

- `estimatr::lm_robust(..., se_type = "stata")` and `estimatr::tidy()` for linear models with robust or clustered standard errors. Avoid hand-rolled `lm` + `sandwich` extraction. Use `sandwich` only when the model is not one `estimatr` fits, for example a probit whose cluster covariance `margins` still needs as a `vcov` matrix.
- `margins` for marginal effects, including effects at means and discrete changes, rather than a local delta-method calculation.
- `estimatr::tidy()` to collect coefficients, standard errors, and t statistics from `lm_robust` fits.
- `tidyverse` and similar packages for data manipulation and plots, with the model call still visible in the step script.

Declare every such package in `replication.yml`.

A call such as `lapply(jcr_outcomes(), function(y) jcr_dprobit(data, y, jcr_controls()))`
hides the analysis. Write the lists and the model in the step script.

Helpers, if needed, need to be findable:

- **Object-specific helpers stay with their objects.** If a key helper is used
  by only one step, define it in that step script. Do not park a one-table
  estimator, recode, or plot helper in a shared file.
- **Repeated primary helpers get a named file.** When several steps share an
  estimator or other primary calculation, put that calculation in a named
  helper such as `code/helper_relogit.R` or `code/helper_mprobit.R`. The
  printed script sources that file directly, so a reader can open the
  estimator without searching a grab-bag `helpers.R`. Shared display
  formatting may live in `code/helper_format.R` when several exhibits use it.
- Put a visible `source("code/helper_relogit.R")` (or the actual helper path)
  in the exhibit script. The printed code is run from the study root, so the
  path must work from there.
- A silent package load of a helper file does not make the helper findable.
- List every shared helper under yaml `helpers:`. The package does not search
  the tree.
- Define a short helper at the top of the step script when the same calculation
  would otherwise be repeated inside that one object and inlining it would be
  hard to read.

1. Header comment with study repo URL
2. Note upstream prep parents / `inputs:` (Display and Live Run assume prep products under `outputs/` already exist or will be built via the DAG)
3. `library(...)` when the script needs a package. `source("code/helper_relogit.R")` only when a repeated helper is required and the path is visible — do **not** start table scripts with deposit/download machinery
4. `make_<id>(data)` — analysis; returns model, data.frame, ggplot, etc.
5. `format_<id>(object)` — in the same file or via yaml `format:` helper

```r
# Table 1 — …
library(estimatr)

make_tab_1 <- function(data) {
  estimatr::lm_robust(Y ~ X, data = data)
}

format_tab_1 <- function(object) {
  # return HTML / display object
  object
}
```

Do **not** add interactive `sys.nframe()` assembly footers. Yaml +
[run_replication()] / [build_study_outputs()] are the execute path.
Prefer documenting `run_replication(doi, "tab_1")` in the README.
[get_code()] defaults to `mode = "definitions"`; use `mode = "run"` for text that
appends the yaml-implied load → make → format recipe. Prep/data loading lives in
upstream DAG steps — show those under Data steps, not as the start of table
display code.

**Split rule:** if Shiny stores **display** files (HTML/PNG), analysis output should be the **object** passed to `format_*`, not the formatted HTML (unless no format step).

Transform steps write to paths declared in `outputs:` (under `outputs/<step_id>/`).

[check_and_bake_study()] flags R table/figure scripts that are missing `make_*`.

Reference: `rep-template/code/tab_1.R`, `rep-10.1017-S0003055403000534/code/tab_1.R`.

### File provenance headers

Every committed code file should carry a short top-of-file comment (2-5 lines,
language-appropriate comment syntax) naming **one** fixed provenance label, so
a reader can tell at a glance whether a file is ours or the authors':

| Label | Meaning |
|-------|---------|
| `connector` | Thin runner/wiring written by replicateEverything to connect author files to the study-repo structure (`code/<id>.do` / `.R`, `init_study_paths.do`, format helpers, …) |
| `author-original` | Unedited file vendored from the author deposit |
| `translation (X -> Y)` | File we wrote translating author logic from one language/tool to another (e.g. `translation (Mathematica -> R)`) |
| `author-edited` | Author file we modified in place (bug fix, portability, …) — say what changed briefly |

Use the language's comment marker (`*` Stata, `#` R/Python, …):

```
* replicateEverything provenance: connector
* Connects author scripts under code/original/ to study-root outputs/ via path globals.
```

```
# replicateEverything provenance: translation (Mathematica -> R)
# R port of code/original/cost_curve/cost_curve_masterfile.wls; see README for validation status.
```

```
* replicateEverything provenance: author-edited
* Stata regex has no {n} interval quantifier; expanded "[0-9]{4}" to four literal "[0-9]" classes.
```

**Large vendored trees:** do not mass-edit hundreds of untouched author files just
to add a header. When a whole directory (typically `code/original/` or an
OpenICPSR/Dataverse deposit mirror) is unedited author code, add **one**
`README.md` at the top of that directory stating all files below are unedited
author-original, vendored from the deposit (name it). Add file-level
`author-edited` headers **only** to files inside that tree that we actually
touch (bug fixes, portability changes) — add the header at the same time as
the edit, not retroactively as a separate sweep.

Reference (Hahn study, `rep-10.1257-aer.20250166`): `code/*.do` + `code/helpers/*.do`
are `connector`; `code/cost_curve/*.R` are `translation (Mathematica -> R)`;
`code/original/README.md` documents the vendored tree; the handful of
`code/original/**/*.do` files with a regex-portability fix carry `author-edited`.

## Step 7 — Build outputs

Build from monorepo:

```r
configure_local_monorepo("path/to/replicate_everything")
build_study_outputs("<doi-or-handle>", install_deps = TRUE)
# Or per step:
run_replication("<doi>", "tab_1", given = "nothing", format = TRUE, install_deps = TRUE)
```

Commit under `outputs/`:

- Figures → `outputs/fig_N.png`
- Formatted tables → `outputs/tab_N.html`
- Intermediates → `outputs/<step_id>/…`
- `outputs/manifest.json` — from `build_study_outputs()` or hand-written

`registry/scripts/build_artifacts.R` **skips** folder-backed papers.

## Published-value tolerances

These rules apply to every study and every audited number.

Write the principle into every onboarding truth table:

1. **Printed digits first.** `digits` is the number of decimal places printed in the paper. A claim has a printed deviation when the replicated value, rounded to those digits, is not the published number.
2. **Counts are exact.** Observation counts and other integers use `digits = 0` and `tolerance = 0`.
3. **Tolerance is one unit in the last printed place.** Digits 3 give `0.001`, digits 2 give `0.01`, and digits 1 give `0.1`. A larger recorded tolerance is kept when a reconstruction can differ by a documented amount. A smaller recorded tolerance is raised to one last-place unit.
4. **The report flags both checks.** Each claim records `printed_match` (agreement after printed rounding) and `within_tolerance` (absolute gap within the effective slack). Default pass is printed digits **or** that slack.
5. **Optional universal zero tolerance.** `options(replicateEverything.zero_tolerance = TRUE)` ignores recorded slack and requires printed-digit agreement for every claim.

## Display colors

Display uses the same rules for every audited table:

* **Black:** not audited.
* **Green:** the printed digits match the paper.
* **Yellow-green:** the printed digits differ, and the gap is within tolerance.
* **Orange:** the gap is past tolerance, and the change is not a red significance change.
* **Red:** significance changes. Stars change at `.10`, `.05`, or `.01` and the sign stays the same, or a significantly positive estimate becomes significantly negative, or the reverse.
* **Grey:** an added analysis that is not in the published table.

Significance is judged from the coefficient and standard error together. A sign change is orange when either side is insignificant. If the coefficient and the standard error both differ and the stars change, both take the same color. An exact printed match stays green. A standard error with no paired coefficient, and other statistics that are not significance tests, use the magnitude colors only.

The exhibit label in Shiny uses the most severe color among the audited numbers in that table. Known deviations keep these colors; the deviation memo is the explanation. Tables that use these colors show a Color key link. The tables themselves are not outlined. The first exhibit mark is the run audit tick; the second mark is the ground-truth check.

After a registry refresh, rewrite `exhibit_toc` from `substantive_ok` so Shiny can show ground-truth ticks, and recompile `docs/audit_everything.html`. A light refresh fills bake `substantive_ok` from baked HTML vs the truth table when every claim locates, and writes coefficient-audit reports with `printed_match` and `within_tolerance`. A live audit still re-runs the steps.

## Deviation memos

When published numbers and the replication disagree, write the explanation in `notes/mismatches.md` in the study repo. Use explained and unexplained sections, each nested into major and minor deviations. Keep every header even when the only content is `None.`:

```
# Explained deviations

## Major deviations

None.

## Minor deviations

Table 5 deviations appear due to ...
- Published GDP max 66.74 matches ...

# Unexplained deviations

## Major deviations

None.

## Minor deviations

- ...
```

Major deviations alter substantive conclusions. Minor deviations do not. Keep the memo at exhibit or sample level. Do not add cell-by-cell notes to the truth table. A refresh copies the memo into `registry/notes/` and `registry/docs/notes/`. The Shiny study header and the registry audit report link to that memo. A memo explains a fail; it does not turn the fail into a pass.

## Step 8 — Registry stub (maintainer)

Do **not** commit a study-local `registry/` handoff. The stub lives only in the
central [registry](https://github.com/replicate-anything/registry) repo.

Maintainer, from a monorepo checkout:

```r
library(replicateEverything)
options(replicateEverything.registry_root = "../registry")
register_study(".", audit = TRUE)   # or path to the study repo
# or batch: refresh_registry("../registry", audit = TRUE)
```

That writes `registry/studies/<folder>.yml` from the study root `replication.yml`
and rebuilds `index.csv` (repo slug, collections, maintainer, languages).

See `include_study_in_registry.md` for the full contributor vs maintainer split.

Delete `code/`, `data/`, `outputs/` under any legacy registry paper folder if migrating.

## Step 9 — Tests (`tests/testthat/`)

Use **explicit** `testthat::` prefixes. Pattern per replication:

```r
DOI <- "10.1177/00491241211036161"
WHAT <- "fig_1"
FOLDER <- "10.1177_00491241211036161"
STUDY_REPO <- "replicate-anything/rep-10.1177-00491241211036161"

# run_replication returns analysis object
replicateEverything::run_replication(DOI, WHAT)

# With format when yaml defines format_*
replicateEverything::run_replication(DOI, WHAT, format = TRUE)

# Compare to committed output: HTML normalize or PNG md5 after ggsave(8,6,150)
replicateEverything::run_replication(DOI, WHAT, given = "parents", format = TRUE)
```

Configure options in tests:

```r
options(
  replicateEverything.registry_root = "<path>/registry",
  replicateEverything.index = local_index,  # row with repo = STUDY_REPO
  replicateEverything.use_sibling_packages = TRUE,
  replicateEverything.study_folders_root = "<monorepo-root>"
)
```

Run: `testthat::test_dir("tests/testthat")` from study repo root.

## Step 6b — Code file links

Replication scripts often call other files via R `source()` / `sys.source()` or Stata
`do` / `run` / `include`. Those references must resolve on disk before submission.

Printed code is evaluated with the study root as the working directory.
Write `source()` paths that work from there, for example
`source("code/helpers/foo.R")`. `./` and `../` are resolved by R from the
working directory, so `source("../helpers/foo.R")` fails when the reader
runs the printed script from the study root.

The Shiny code viewer can still resolve a caller-relative link for display.
That display check is not the run check.

| Path form | Printed-code run | Code viewer |
|-----------|------------------|-------------|
| Study-root relative (`code/helpers/foo.R`) | Study root | Study root |
| `./` or `../` | Working directory (study root) | Directory of the file containing the call |
| Stata `do "code/tables/tab_1.do"` | Study root | Study root |
| Stata globals (`${maindir}/code/tables/tab_1.do`) | Study do-file globals | Parsed `global` assignments |

When onboarding, trace every `source()` / `do` in declared runner scripts and confirm
the target file exists at the resolved path — not only that the runner itself exists.
Then, from the study root, evaluate
`eval(parse(text = get_code("local", id, mode = "run")))` for each R step.
For Stata, run `do "code/....do"` from the study root. For Python, run
`python "path"` from the study root.

[check_and_bake_study()] runs code-link checks automatically and reports errors
like:

```
In code/tables/tab_1.R line 12: cannot resolve source('../helpers/foo.R') → expected code/helpers/foo.R
```

Fix broken links before [check_and_bake_study()]. The code viewer / live Run
uses the same resolution logic, so broken links fail both submission checks and Shiny
navigation.

## Step 10 — Verification checks

Run in order; stop on failure.

| Check | Command / action |
|-------|------------------|
| Yaml parses | `yaml::read_yaml("replication.yml")` |
| Each `code:` file exists | `file.exists()` |
| Code file links resolve | [check_and_bake_study()] (code_links check) |
| Printed code runs from the study root | [check_and_bake_study()] (`printed_<id>` checks) |
| Both-ways (package fixture / optional study smoke) | Printed R recipe and `run_replication()` both succeed. Compare formatted display fingerprints for tables/figures. Compare the declared transform sink after both runs. Stata/Python both-ways only when the engine is installed; `PATH_OK` is a bake skip. |
| Each `data:` file exists | if specified |
| `run_replication` | `replicateEverything::run_replication(doi, id)` |
| Formatted output | `format = TRUE` when `format:` in yaml |
| Artifact load | `load_artifact(doi, id)` with sibling options |
| Live vs artifact | study `testthat` tests |
| Registry stub | `is_folder_study_replication(meta)` TRUE |
| Shiny | load study; Display + Code tabs; Live Run on a thin clone (parent sinks present) |
| Parent sinks tracked | `git ls-files` covers every parent `outputs:` a Shiny-runnable leaf reads |
| build_artifacts skip | folder paper skipped in registry script |

**Manual smoke check (no registry needed):** from the study repo root, every
consumer verb accepts `doi = "local"` for the working-directory study — use
it for a fast sanity check before the full checklist / `check_and_bake_study()`:

```r
list_replications("local")
describe_study_dag("local")
run_replication("local", "<id>")  # one light step
```

```r
replicateEverything::validate_outputs(doi, "fig_1", folder = "<registry-folder>")
replicateEverything::validate_outputs(doi, what = "everything")
replicateEverything::validate_outputs(location = ".")
options(replicateEverything.registry_root = "../registry")
replicateEverything::validate_outputs(doi = "everywhere", what = "everything")
replicateEverything::render_for_display(doi, "fig_1", folder = "<registry-folder>")
```

## Step 11 — Commit and push

Two repositories:

1. **Study repo** — all materials + tests
2. **registry** — stub, `index.csv`, removed materials

```bash
# study repo
git add -A && git commit -m "Add folder-backed replication materials"
git push -u origin main

# registry
git add studies/<folder> index.csv
git commit -m "Point <folder> to folder-backed study repo"
git push origin main
```

## Migrating from classic registry

1. Copy `replication.yml`, `code/`, `data/`, `outputs/` from legacy `registry/papers/<folder>/` (or a materialized study folder) to new study repo
2. Ensure study `replication.yml` is the **full** copy with **`steps:`** DAG, not the registry stub
3. Hand-convert any surviving `prep:`/`replications:` blocks to `steps:` — there is no automated migrator; `normalize_study_steps()` hard-errors on the legacy fields
4. Download any gitignored/large data from GitHub raw if missing locally
5. Follow steps 6–9 above

**Examples:** `rep-10.1017-S0003055403000534` (Fearon & Laitin), `rep-10.1177-00491241211036161` (Bounding Causes).

## replicateEverything routing (for debugging)

- `paper.materials: folder` or `index.csv` `repo` ≠ `replicate-anything/registry` → folder-backed
- Materials resolve from sibling `rep-*` folder or `raw.githubusercontent.com/<study-repo>/main/`
- Registry stub always under `registry/studies/<folder>.yml`

See `registry/guides/folder-replication.md` in the monorepo.

## Registry `index.csv` columns

When merging a study row into [registry/index.csv](https://github.com/replicate-anything/registry/blob/main/index.csv), **`maintainer`**, **`collections`**, and **`languages`** live in the registry stub yaml (`studies/<folder>.yml`) copied from the study repo. Rebuild the full index with [refresh_registry()] — no fetch from individual study repos required.

| Column | Source |
|--------|--------|
| `collections` | Pipe-separated tags from stub `collections:` (`APSR\|PED`) |
| `maintainer_name`, `maintainer_email` | stub `maintainer:` block |
| `languages` | Semicolon-separated engines from stub `languages:` |

[check_and_bake_study()] / [register_study()] copy these fields into
`registry/studies/<folder>.yml`. **Every new contribution must name a maintainer** —
do not leave these blank. Do not write study-local `registry/` handoff folders.

## Common pitfalls

- **Heavy study repo** — committed raw that Dataverse can serve surgically, or shipping unused OpenICPSR bulk; prefer yaml wiring (`check_study_submission.md` § B)
- **Parents declared, sinks uncommitted** — Shiny Live Run runs the leaf only; missing parent `outputs/` fail the leaf (see **Parents + Shiny Live Run**)
- **Gitignored sole leaf input (no parent bake)** — Pattern A / gitignore of `data/raw/…` with no committed parent sink breaks Live Run after thin clone
- **Local Run as Live Run proof** — `materialize_declared_data` can mask missing tracked inputs; thin-clone before claiming Shiny Run works
- **One node per micro-script** — prefer wrapper-granularity DAG from README tables
- **Orphan Unavailable nodes** — proprietary prep (etc.) not on the path to a claimed output → document in README / popup, do **not** add to `steps:`
- **Marking unavailable without searching for precomputed gold** — check deposit/repo `outputs/` first
- **Conflating engine-missing, proprietary-data, and audit fail** — use `requires_engine:` vs `data_unavailable:`; audit **skips** `incomplete:` (not fail)
- **Broken code links** — printed scripts run from the study root, so write `source("code/helpers/foo.R")`. `source("../helpers/foo.R")` does not run from that working directory. Run [check_and_bake_study()] before submit
- **Inventing the DAG without reading the author repo** — wrong `parents:` breaks Run and inheritance; always trace README + file I/O first (Step 1b)
- **Unnecessarily defensive analysis code** — `stop()` schema checks, `if (!"x" %in% names(d))`, alias fallbacks, or blanket class conversions on a known shipped object. In general, `stop()` makes sense if things are not as they should be; for these replications, things ought to be as they should be
- **Stata aliases kept in R** — `Faction_R` / `FCHemb` copies of stored `Faction_Rand` / `FCHembedded`; replace aliases with the proper variable names
- **Hand-rolled OLS extraction in R translations** — use `estimatr::lm_robust(..., se_type = "stata")` and `estimatr::tidy()` for linear models; keep `sandwich` only when `estimatr` does not fit the model
- **Rewriting imported author code for style** — if importing other people's code, change it minimally
- **Skipping Step 4a** — yaml missing `reghdfe`, `require`, `haven`, or `pandas` because only the main script was read
- **`reghdfe` without `require`** — probe can pass while table code fails at runtime with `r(9)` on shared servers
- **No maintainer** — every study repo needs `maintainer:` (name + email)
- **Stata names in `paper.dependencies`** — use `stata_packages:` instead
- Putting the **stub** yaml in the study repo (must be **full** yaml with `steps:`)
- Committing study-local `registry/` handoff — use maintainer [register_study()] instead
- Writing empty `parents: []` — omit the field on root steps
- Using `artifact:` / `output:` / `stata_output:` / `requires:` / `depends_on:` — all hard-error; use `outputs:` and `parents:` only
- Adding unused `label:` on `type: format` children
- Forgetting to update `index.csv` `repo` column (sync/refresh handles this)
- Extension study listing every base step — only `inherit:` / local steps belong in the extension yaml
- Tests without `replicateEverything.index` override for the new `repo` slug
- Using Pattern A / silent materialize when Pattern B access → `outputs/` would make the fetch a claimed step

### Stata / Excel / heavy-pipeline pitfalls

Generic lessons from large OpenICPSR/AER-style Stata pipelines (e.g. Hahn AER
`10.1257/aer.20250166`). No study-specific branching in package code — conventions only.

- **Excel template + `data_export`:** Authors often copy a formatted `TABLE` (or
  similar) sheet from a template and only refresh machine-readable numbers with
  `export excel … sheet("data_export")`. Prefer sheet name **`data_export`** for
  live values when creating that dual-sheet pattern. Display
  (`xlsx_preview_sheet_names`) and substantive tests should read `data_export`
  when present — unrecalculated formula caches on presentation sheets mislead
  `readxl` and can make Display disagree with passing tests. Do **not** invent
  the sheet if authors do not use the pattern.
- **Stata early `exit` + `cap copy`:** Package may report “Expected output not
  found / Stata ran: yes” in a few seconds. Check the Stata log for real `r()`;
  prefer failing loudly. When author code writes timestamped *and* fixed result
  folders, add alias/fallback paths so the declared `outputs:` sink is found.
- **Appendix / result dirs:** `mkdir` (or `cap mkdir`) paths in `init` helpers if
  scripts write there — missing dirs look like mysterious copy failures.
- **Staging → outputs locks (Dropbox):** erase/retry copies; open Excel or sync
  locks surface as Stata `r(693)`. Harden staging helpers; pause sync for long
  bakes when possible.
- **Substantive tests vs Display:** can diverge if they read different Excel
  sheets — keep both on `data_export` (or the same live sheet).
- **Concurrent Stata instances:** overlapping batch runs often exit `-1`. One
  Stata engine at a time per machine/study bake.
- **Audit CSV upsert vs wipe:** light [refresh_registry()] rebuilds index + seeds
  gaps + summary **without** live engines; heavy [audit_everything()] /
  `refresh_registry(audit = TRUE)` runs live jobs. Prefer upsert into
  `audit_jobs.csv` over wiping the portfolio summary.
- **Engine probe ≠ recompute:** a cost-curve / dependency probe only checks the
  shell; figures may re-run full policy batches, not just plot. Do not treat probe
  success as a cheap bake.
- **Temp-file / I/O churn:** hot intermediates on Dropbox-synced trees amplify
  lock waits and CSV round-trips. Prefer local scratch / in-memory frames, write
  one final artifact into synced `outputs/`. See study notes memo when present
  (e.g. monorepo `notes/HAHN_*_suggests.md`) for profiled suspects — keep skills
  generic.