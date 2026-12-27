# Yaml mapping for remapped study layouts

There is **one** contributor path. A study is a repo with root
`replication.yml`. Canonical folders are `code/`, `data/`, `outputs/`,
`truth/`, and `tests/`. When a study keeps another structure (`R/`,
`maintained/`, generated `steps.R`), yaml names those paths (`code:`,
`data:` / `inputs:`, `outputs:`, `helpers:`, `truth:`). The package uses
the default location, else the yaml pointer. It does not search the
tree.

Package-style repos are handled by that yaml mapping. They are not a
second checklist and not a contributor choice.

Use
[`vignette("folder-replication-checklist", package = "replicateEverything")`](https://replicate-anything.github.io/replicateEverything/articles/folder-replication-checklist.md)
for the checklist, then `check_and_bake_study(".")` and a maintainer
[`register_study()`](https://replicate-anything.github.io/replicateEverything/reference/register_study.md).
From a checked-out study, run `run_replication("local", "tab_1")`.

The PLOS ONE vaccine-solidarity repo
([rep-10.1371-journal.pone.0278337](https://github.com/replicate-anything/rep-10.1371-journal.pone.0278337))
is an example of a remapped layout: analysis files stay in `R/` and
`data/*.rda`, and `replication.yml` points at those files. Store authors
as `paper.author` in BibTeX form; after registry onboarding, display
names come from the registry stub.
