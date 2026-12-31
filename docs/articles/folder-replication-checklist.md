# Folder replication checklist

See
[`vignette("why-replicateEverything", package = "replicateEverything")`](https://replicate-anything.github.io/replicateEverything/articles/why-replicateEverything.md)
for motivation and a tour of the consumer API.

## One study path

A study is a repository whose root `replication.yml` is the contract.
The registry holds only a stub (`studies/<folder>.yml`) pointing at that
repo.

## Study repo layout (canonical default)

    rep-<doi-slug>/
      replication.yml
      README.md
      code/                 # one script per step; optional code/helpers.R
      data/                 # optional raw inputs
      truth/                # optional published-value tables (CSV)
        <step_id>.csv
      outputs/              # step outputs + display files + manifest.json
                            #   (exhibit TOC lives in registry/exhibit_toc/, not here)
      tests/
        testthat.R
        testthat/
          test-<id>.R
        substantive/          # thin executors for published-value checks
          <step_id>.R

If a file is not at the default location, **yaml must name the path**
(`code:`, `data:` / `inputs:`, `outputs:`, `helpers:`, `truth:`). The
package uses the default location, else the yaml pointer. It does not
search the tree.

Examples of remapped layouts that stay valid when yaml points at them:
code under `R/` or `maintained/`, a generated
`replicate_everything/steps.R`, display files outside `outputs/`.
Package-style trees (for example
[rep-10.1371-journal.pone.0278337](https://github.com/replicate-anything/rep-10.1371-journal.pone.0278337))
use this same mapping.

There is **no study-local `registry/` folder**. A maintainer with a
local registry checkout writes `studies/<folder>.yml` directly from this
repo’s root `replication.yml` via
[`register_study()`](https://replicate-anything.github.io/replicateEverything/reference/register_study.md)
(step 4) — nothing is generated or committed here.

## Required `replication.yml` fields

**Paper metadata**

- `paper.doi` — full DOI URL (or `paper.study_handle` for unpublished
  local scaffolds)
- `paper.title`
- `paper.author` — BibTeX form, `Family, Given and Family, Given`. Do
  not store a duplicate `authors` field. After registry onboarding,
  display and sort read author names from the registry stub / index.
- `paper.source_repository` — URL of the original data / materials
  deposit; **required** for DOI / registry-bound studies. Handle-only
  local scaffolds (\[get_started()\]) may omit it;
  \[check_and_bake_study()\] warns (PASS with reminder) until registry
  registration
- `paper.article_url` — optional publisher landing page when
  `https://doi.org/...` does not resolve (common for older Cambridge
  Core / APSR entries)
- `repo` or `paper.study_repo` — GitHub slug (`org/repo`); inferred from
  folder name when it starts with `rep-`. Optional for unpublished local
  folders until you publish

**Maintainer and collections** (required for registry sync)

- `maintainer.name` and `maintainer.email` — person responsible for
  keeping the study repo and server dependencies current; shown as
  `[maintainer]` on the Studies tab
- `collections` — one or more tags for bibliography filtering (`APSR`,
  `PED`, `World Bank`, `IPI`, …); copied to registry `index.csv`
- `languages` — every engine used in steps (`r`, `stata`, `python`);
  precompiled into `index.csv` for the Studies tab
- `paper.dependencies` — CRAN names as bare strings. Non-CRAN packages
  must declare `github:` or `url:`; do not invent a source. Live Run
  probes and skips when a declared package is missing; maintainers
  install with
  [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
  (interactive confirm for GitHub/URL sources).

``` yaml
maintainer:
  name: Jane Maintainer
  email: maintainer@example.org

collections:
  - APSR

languages:
  - r
  - stata
```

**Steps (required)**

Declare a single **`steps:`** DAG — yaml is the authority for execution
order. Legacy `prep:` / `replications:` blocks are a hard error; there
is no compatibility shim.

``` yaml
steps:
  - id: prep_data
    type: transform
    inputs: [data/myfile.dta]
    outputs: [outputs/prep_data/analysis.rds]
    engine: r
    code: code/steps/prep_data.R

  - id: fig_1
    type: figure
    parents: [prep_data]
    data: outputs/prep_data/analysis.rds
    code: code/fig_1.R
    outputs: [outputs/fig_1.png]

  - id: fig_1_format
    type: format
    parent: fig_1
    code: code/format_fig_1.R
    outputs: [outputs/fig_1_display.png]
    # no label: — format children are sidebar-hidden wiring

  - id: tab_1
    type: table
    parents: [prep_data]
    code: code/tab_1.R
    outputs: [outputs/tab_1.html]
```

Format steps (`type: format`) run when
`run_replication(..., format = TRUE)`. Omit `label:` on format children
(unused in Display).

### Blocked / incomplete steps

When a step cannot be produced here (missing Mathematica, proprietary
data, etc.):

``` yaml
- id: tab_restricted
  type: table
  incomplete: true
  data_unavailable: proprietary   # or requires_engine: mathematica
  blocked_reason: "Proprietary microdata not in the deposit."
  # code: / outputs: optional until unblocked
```

`incomplete: true` excludes the step from baking and from
[`audit_everything()`](https://replicate-anything.github.io/replicateEverything/reference/audit_everything.md)
(neither success nor failure). Prefer structured `requires_engine:` /
`data_unavailable:` so Shiny can show the right icon and
partial-replication popup. Put a step in `steps:` only if it is a
**replication claim**; blocked prep off the claim path stays in README /
popup — not as orphan Unavailable nodes. Recover DAGs at **wrapper
granularity** from author README tables — especially OpenICPSR AER
packages. See [Contributing
principles](https://replicate-anything.github.io/replicateEverything/articles/contributing-principles.md).

### Data patterns (short)

- **Pattern B (default):** surgical Dataverse file-id access →
  `outputs/`.
- **Pattern A:** materialize → `data/` only when fetch is not a claimed
  step.
- **OpenICPSR:** usually commit needed inputs only (no public file API);
  keep the full unzip under monorepo `original_studies/`.

## Workflow from the study repo

### 1. Build display artifacts

Run from the study repository root (or pass its path):

``` r

library(replicateEverything)

options(
  replicateEverything.registry_root = "../registry",
  replicateEverything.use_sibling_packages = TRUE
)

build_study_outputs(
  location = ".",
  install_deps = TRUE
)
```

This runs every table and figure, saves display files under `outputs/`,
and writes `outputs/manifest.json`. A tracked producer sink such as
`outputs/deposit.csv` is **not** treated as ready when yaml
`dataverse.files` / `data_files` inputs are missing.

Confirm outputs exist before handoff:

``` r

validate_outputs(location = ".")
```

### 2. Add tests

Each `tests/testthat/test-<id>.R` should:

- call `replicateEverything::run_replication(doi, id)` (analysis object)
- call `run_replication(..., format = TRUE)` when a format child step
  exists
- compare formatted output to the committed file under `outputs/` (HTML
  normalize or PNG md5)

Run:

``` r

testthat::test_dir("tests/testthat")
```

### 3. Validate (contributor)

Before running the full checklist, a quick **manual smoke check** from
the study repo root confirms the study resolves and runs without any
registry setup — pass `"local"` (the working-directory study) instead of
a DOI:

``` r

library(replicateEverything)

list_replications("local")        # what does this study expose?
describe_study_dag("local")       # sanity-check the parsed step DAG
run_replication("local", "tab_1") # one light step end-to-end
eval(parse(text = get_code("local", "tab_1", mode = "run")))
```

The last line is the reader check: printed code must run with the study
root as the working directory.
[`source()`](https://rdrr.io/r/base/source.html) paths therefore need to
work from the study root, for example `source("code/helpers.R")`.

Then run the full contributor checklist:

``` r

check_and_bake_study(
  location = ".",
  build_artifacts = FALSE   # already built above
)
```

This runs the contributor checklist against your study root
`replication.yml` (via \[check_and_bake_study()\], which uses an
internal checker). It **validates only** — it does not write a registry
stub or any handoff file into the study repo. Commit your study once
checks pass; a registry **maintainer** writes the stub directly from
your yaml (step 4).

### 4. Sync to the central registry (maintainer)

Maintainers work from a local
[registry](https://github.com/replicate-anything/registry) checkout:

``` r

options(replicateEverything.registry_root = "../registry")

register_study(
  "../rep-10.1177-00491241211036161",
  registry_root = "../registry"
)
```

This validates the study, builds a lightweight stub from the study
repo’s root `replication.yml` (`paper.author`, `maintainer`,
`collections`, `languages`, and repo pointers — never the full `steps:`
list), writes it to `registry/studies/<folder>.yml`, and rebuilds
`index.csv`. After this sync, author names for display and sort come
from that registry stub / index.

After registering several studies, light-refresh derived files (and
optionally run a live audit):

``` r

refresh_registry("../registry")
refresh_registry("../registry", audit = TRUE, patience = 20)
```

### 5. Tests (recommended before syncing)

``` r

testthat::test_dir("tests/testthat")
```

Run tests before
[`check_and_bake_study()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_study.md)
so the checklist reflects a merge-ready study.

### Substantive (published-value) checks

Smoke tests confirm that
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
returns an object. **Substantive checks** go further: they compare
replicated estimates to **numbers the paper prints** (coefficients,
means, sample sizes, etc.). Partial coverage is fine — you do not need
every cell of every table.

Copy `rep-template`: one CSV of expectations, one thin script that
compares.

| Layer | Role |
|----|----|
| **`truth/<step_id>.csv`** | Expectations — machine-readable published values |
| **`tests/substantive/<step_id>.R`** | Thin executor — extract cells from `object` and compare |
| **`registry/audit_jobs.csv`** | Last-run results (`run_ok`, `substantive_ok`, timing) |
| **`registry/exhibit_toc/<folder>.json`** | What Shiny paints (green / blue / timing ticks) |

Keep numbers out of yaml. Point at the truth file only when it is
**not** at the default:

``` yaml
- id: tab_1
  type: table
  # ...
  # truth: claims/tab_1.csv     # only if the CSV is not truth/tab_1.csv
  # truth_mode: published       # default; use corrected only with an erratum
```

**Lookup:** default `truth/<id>.csv`. If the CSV lives elsewhere, set
step `truth:` in yaml. The package does not search the tree and does not
fall back to `ground_truth/`. Audit discovers the check by
`tests/substantive/<id>.R`.

Missing substantive checks **fail closed** for table and figure steps
unless yaml sets `substantive_check: skip`. Coppock-style layouts that
ship `tests/substantive/ground_truth.R` keep missing figure checks
unchecked rather than failing the step.

#### CSV columns

Required: `claim_id`, `value_published`, `source`. Add locator columns
as the table needs (`term`, `statistic`, `sample`, `variable`,
`html_row`, `html_col`, …). Add `digits` as printed in the paper. Counts
use `digits = 0` and `tolerance = 0`. Recorded `tolerance` is optional
slack in that statistic’s units. A typical last-digit convention is
`0.001` for three printed decimals, `0.005` for two, and `0.02` for
two-digit t-statistics. The audit report flags both a printed-digit
deviation and a deviation past the recorded tolerance.
`options(replicateEverything.zero_tolerance = TRUE)` requires
printed-digit agreement for every claim. Add `value_corrected` only when
an erratum exists.

``` csv
claim_id,term,statistic,value_published,digits,tolerance,source
t1_x_coef,X,coef,0.50,2,0.00001,Template Table 1
t1_x_se,X,se,0.3535534,7,0.00001,Template Table 1
```

#### Thin script

``` r

# tests/substantive/tab_1.R
substantive_check_tab_1 <- function(object) {
  truth <- load_step_truth()
  got <- vapply(seq_len(nrow(truth)), function(i) {
    model_term_stat(object, term = truth$term[[i]], statistic = truth$statistic[[i]])
  }, numeric(1))
  compare_truth_claims(truth, got, label = "Table 1")
}
```

When the package sources the script it injects `load_step_truth()`,
`compare_truth_claims()`, `claim_matches()`, `model_term_stat()`,
`truth_expected_column()`, `resolve_step_truth_path()`, and
`check_glm_table_benchmark()`. Study-specific extraction stays in the
study repo. Gold files: `rep-template/truth/tab_1.csv` and
`rep-template/tests/substantive/tab_1.R`.

#### Blue tick meaning

On Tables & figures rows:

- **Green** = build / run audit passed (`build_ok`)
- **Blue** = numbers verified (`verified` / `substantive_ok`): at least
  one claim was checked and **all checked claims matched**
- **Muted `—`** = not yet audited, or a Coppock-style layout that leaves
  a missing figure check unchecked
- A missing check on a table or figure **fails** the audit unless yaml
  sets `substantive_check: skip`

Partial truth still earns a blue tick for that exhibit. Uncovered
exhibits stay muted.

#### Dual truth (only with an erratum)

Most studies need only `value_published`. Add `value_corrected` when an
erratum changes a printed number. Default comparison mode is
**published**. Set yaml `truth_mode: corrected` (or pass
`truth = "corrected"`) to audit against the erratum.

#### Audit → Shiny flow

``` r

audit_everything(dois = "10.1257/aer.91.5.1369", substantive = TRUE)
```

1.  Runs each exhibit; when `tests/substantive/<id>.R` exists, compares
    to truth
2.  Upserts `registry/audit_jobs.csv` (`substantive_ok` on checked
    steps)
3.  Rewrites `registry/exhibit_toc/<folder>.json` from yaml structure +
    jobs store (blue / green / timing). Same stem as
    `studies/<folder>.yml` (`doi_to_registry_folder(doi)`).
4.  Shiny reads the **registry** TOC — no live re-audit in the UI; yaml
    on-the-fly if the TOC is missing

Studies do **not** commit exhibit TOC under `outputs/`. Rebuilds happen
on audit (and bake when a registry root is configured).

Also: \[check_and_bake_study()\] with `full_replication = TRUE` runs
defined checks during contributor bake. Call the same
`substantive_check_*` from `tests/testthat/` for local
`testthat::test_dir()`.

### Maintainer shortcut

``` r

options(replicateEverything.registry_root = "../registry")
register_study("../rep-10.1177-00491241211036161", audit = TRUE)
```

## Reference implementations

- [rep-template](https://github.com/replicate-anything/rep-template) —
  README leads with `run_replication("local", "tab_1")`;
  `truth/tab_1.csv` + `tests/substantive/tab_1.R`
- [rep-10.1257-aer.91.5.1369](https://github.com/replicate-anything/rep-10.1257-aer.91.5.1369)
  (Acemoglu, Johnson, Robinson) — partial `truth/` tables
- [rep-10.1177-00491241211036161](https://github.com/replicate-anything/rep-10.1177-00491241211036161)
  (Bounding Causes)

## Remapped layouts

Keep `replication.yml` at the study root. Point `code:`, `data:`,
`outputs:`, `helpers:`, and `truth:` at the files the study actually
uses. Then run the same checks: `check_and_bake_study(".")`. The
template README leads with `run_replication("local", "tab_1")`.
