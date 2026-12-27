# Prebuilt study exhibit TOC (Shiny list load)

Compact table-of-contents artifact for fast Shiny sidebar / list paint.
Distinct from
[`check_and_bake_toc()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_toc.md)
(contributor checklist summary) – this file lists display + prep steps
the UI needs without parsing the full study `replication.yml`.

## Details

**Registry path:** `registry/exhibit_toc/<folder>.json`, where
`<folder>` matches the registry stub stem
(`doi_to_registry_folder(doi)`, same as `studies/<folder>.yml`). Built
from study yaml structure + `audit_jobs.csv` status; rewritten by
[`audit_everything()`](https://replicate-anything.github.io/replicateEverything/reference/audit_everything.md).
Studies do **not** ship or commit this file under `outputs/`. Schema v2
steps may include per-exhibit audit fields: `build_ok`, `verified`,
`runtime_seconds`, `timed_out`, `runtime_label`.
