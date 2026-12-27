# Why replicateEverything?

**replicateEverything** is a prototype system that:

- structures replication code as a connected pipeline
- fetches and runs that code from a DOI (or registry handle)
- checks that the code still works, for one study or for a whole journal
  at once
- links base replications to downstream re-analyses without copying
  files

You can use it from `R` or your
[browser](https://shiny.wzb.eu/replicate/).

Start with one figure

``` r

# Figure 4 from Jiang and Yang (2026)
replicateEverything::run_replication(
  doi = "10.1017/s0003055426101749",
  what = "fig_4"
)
```

![](figures/jiang_fig_4.png)

## Why bother?

Computational replication has never been easier. Archives remain hard to
reuse. Their structure is often *ad hoc*. Paths shift. Dependencies
drift. Each new reader has to reorganize the files downloaded from
Dataverse or OSF. There is also no standing guarantee that the archive
still runs today.

`replicateEverything` proposes a format that makes code quickly
accessible and runnable.

If an AI can rewrite the analysis from a paper on the fly, why keep an
authoritative codebase? The code is a *record* of analytic choices. When
results disagree, readers need a shared object to inspect, not a fresh
reimplementation. That case is stronger as models get better at
improvising. This package is an attempt to keep humans in the loop.

Relation with existing repositories

**replicateEverything does not replace** long-term structured
repositories such as ICPSR, OSI, and Dataverse. It is a **portal**. An
aim is for it to read those repositories directly.

For preparing a deposit, follow the [AEA Data Editor
guidance](https://aeadataeditor.github.io/aea-de-guidance/preparing-for-data-deposit.html)
and the [Data and Code Availability
Standard](https://datacodestandard.org/) (data–code separation and
related rules). In addition, studies need a common, machine-readable
layout that is also legible to humans. We ask for two things: data and
analysis packaged into human-consumable steps, and a `replication.yml`
that provides a machine-readable roadmap.

The sections that follow describe the registry, how to run a result, and
how study repositories are organized.

## The registry (what is in there so far)

The [registry](https://github.com/replicate-anything/registry) indexes
studies with lightweight stubs. Code and data live in linked study
repos. The index is still small. You can browse what is there:

``` r

library(replicateEverything)
head(load_index()[, c("doi", "title", "year")])
```

Example output:

    #>  doi                         title                                   year
    #>  10.1177/00491241211036161   Bounding Causes of Effects ...          2022
    #>  10.1017/S0003055403000534   Ethnicity, Insurgency, and Civil War    2003 
    #>  10.1017/s0003055426101749   ...                                     2026 

Each study in the registry has a designated maintainer. At present that
is us. We hope that others will add studies and commit to maintaining
them.

## Run one result, from the top or from the middle

Pass a DOI and a step id (`fig_1`, `tab_1`, …):

``` r

library(replicateEverything)

# Replicate table 1 assuming any parent steps have already been run
run_replication(
  doi = "10.1017/S0003055403000534",
  what = "tab_1"
)

# Replicate table 1 assuming no parent steps have been run 
run_replication(
  doi = "10.1017/S0003055403000534",
  what = "tab_1", 
  given = "nothing"
 )

# Running step: analysis_data
# Running step: tab_1
```

[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md)
shows what you can run from a given study:

``` r

list_replications("10.1017/S0003055403000534")
# Replications: Ethnicity, Insurgency, and Civil War [10.1017/s0003055403000534]
# id          type   engine  label
# tab_1       table  r       Table 1
# tab_1_stata table  stata   Table 1
```

Run from top to bottom to get a list of all objects created, including
all intermediate datasets.

``` r

run_replication("10.1017/S0003055403000534", what = "everything")
```

For `what = "everything"`, upstream prep runs automatically (`given`
defaults to `"nothing"`). Each shared ancestor runs once. For a single
table or figure, the default is `"parents"`. That setting uses existing
intermediate outputs when they are already on disk. Display,
[`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md),
[`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md),
and
[`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
do not install missing study packages. Maintainers use
[`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md).

Pass `format = TRUE` for display-ready HTML or formatted plots. The
default returns raw analysis objects (models, `ggplot`s, and so on).

## Inspect code

You can pull the script any time:

``` r

get_code("10.1017/S0003055403000534", "tab_1")
```

## Repo structures

### The yaml file is the main request

The main ask of repository contributors is a `yaml` file that
accompanies the repository.

The `yaml` file is a text file that maps the archive. Once
`replicateEverything` has access to this file, it knows which objects
are produced, where the code that makes them lives, how the objects
relate, what their dependencies are, which languages they use, and where
outputs are saved. From there it can run the pipeline, produce display
output, and expose code on demand.

Each study has a `replication.yml` at the study root. Default folders
are `code/`, `data/`, `outputs/`, `truth/`, and `tests/`. If a study
keeps another structure, yaml names those paths. The package reads those
paths and does not scan the rest of the tree.

A basic yaml is easy to write. The
[template](https://github.com/replicate-anything/rep-template/blob/main/replication.yml)
is a small example. From the template folder, the README opens with
`run_replication("local", "tab_1")`.

### Replication archives are DAGs

A replication archive specifies a set of steps from raw data to
publication-ready outputs. Those steps form a directed acyclic graph
(DAG). `replicateEverything` reads that graph from `replication.yml`, so
a reader can start from prepared data or from scratch.

``` r

describe_study_dag("10.1017/S0003055403000534")
```

See *Reanalysis and extension studies* for downstream repos that inherit
upstream steps without duplicating code.

## Wrinkles and features

### Reanalysis without redundancy

A reader may want to reanalyze a study with minimal alterations.
Extension studies set `paper.extends` and `inherit:` steps. Inherited
prep runs in the base repo. New analysis reads base `outputs/`. Details
are in
[`vignette("reanalysis-studies")`](https://replicate-anything.github.io/replicateEverything/articles/reanalysis-studies.md).

### Many languages, one entry point

Studies may mix R, Stata, and Python. Pick the engine with `language =`
when both exist. If `language` is omitted, the package infers the step
engine, so an R table still runs when Stata is absent. See
[`vignette("stata-replications")`](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md).

``` r

# Stata when both engines exist:
run_replication(
  doi = "10.1257/aer.91.5.1369",
  what = "tab_2",
  language = "stata"
)
```

### Code exposure

When you prepare a replication repository you have some discretion in
how much code you expose and how much you keep out of view. Hiding code
can make a script easier to read. It can also reduce transparency.
`replicateEverything` uses two approaches. First, the DAG can separate
discrete steps, such as data preparation, that do not need to be rerun
often but that users may still want to inspect, from analysis steps.
Second, when the Shiny app displays code that sources other files
(`source(...)`), those sourcing lines are clickable and open the nested
files.

### Collections

The registry rows carry `collections` tags (`APSR`, `PED`, `IPI`,
`World Bank`, …) for filtering in the Shiny bibliography. To audit every
study in a collection:

``` r

audit_everything(patience = 20, collections = "APSR")
```

A researcher could keep a collection of all of their own studies. A
journal could keep a collection of its own studies. You can run an
instance of the Shiny app restricted to studies in that collection.

## Using AI to prep your archive

An agent with the package **skills** can take a messy delivery to a
registry-ready study. The skills are markdown workflow guides shipped in
`inst/ai/skills/`:

``` r

ai_skills()
# folder-replication       — generic study repo (yaml maps remapped paths)
# dataverse-to-replicate-everything — Harvard Dataverse replication deposits
```

Point Cursor (or another agent) at the skill, give it your replication
folder, and ask it to produce `replication.yml` with a `steps:` DAG,
`outputs/` paths, and tests. A registry maintainer syncs the stub after
[`check_and_bake_study()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_study.md).
The skills spell out layout, dependency probing, substantive tests, and
validation.

Practical tips without an agent:

1.  **Start from the published code**, not a rewrite. Discover the
    pipeline (what reads what) before you write the yaml.
2.  **One script per step.** Declare inputs, outputs, and parents in
    `steps:`.
3.  **Run**
    [`check_and_bake_study()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_study.md)
    before opening a registry PR.
4.  **Add substantive checks** (`truth/<step_id>.csv` + thin
    `tests/substantive/<step_id>.R`) — see the folder checklist guide.

Skill files live at
`system.file("ai/skills", package = "replicateEverything")` after
install.

## Where to go next

| If you want to… | Read |
|----|----|
| Tour every main function | [`vignette("meet-the-functions")`](https://replicate-anything.github.io/replicateEverything/articles/meet-the-functions.md) |
| Run examples from code | [`vignette("replication-example")`](https://replicate-anything.github.io/replicateEverything/articles/replication-example.md) |
| Build or migrate a study | [`vignette("folder-replication-checklist")`](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md) |
| Onboard a Harvard Dataverse deposit | skill `dataverse-to-replicate-everything` |
| Add a reanalysis repo | [`vignette("reanalysis-studies")`](https://replicate-anything.github.io/replicateEverything/articles/reanalysis-studies.md) |
| Use Stata (or bilingual R/Stata) | [`vignette("stata-replications")`](https://replicate-anything.github.io/replicateEverything/articles/stata-replications.md) |
| Browse and run in the browser | [`vignette("shiny-app")`](https://replicate-anything.github.io/replicateEverything/articles/shiny-app.md) |
| Audit the whole registry | [`vignette("audit")`](https://replicate-anything.github.io/replicateEverything/articles/audit.md) |
| Install dependencies on a server | [`vignette("maintainer-setup")`](https://replicate-anything.github.io/replicateEverything/articles/maintainer-setup.md) |

Live app: [shiny.wzb.eu/replicate/](https://shiny.wzb.eu/replicate/).
Registry:
[github.com/replicate-anything/registry](https://github.com/replicate-anything/registry).
