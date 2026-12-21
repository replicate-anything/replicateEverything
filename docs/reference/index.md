# Package index

## Package

Package overview.

- [`replicateEverything`](https://replicate-anything.github.io/replicateEverything/reference/replicateEverything-package.md)
  [`replicateEverything-package`](https://replicate-anything.github.io/replicateEverything/reference/replicateEverything-package.md)
  : replicateEverything: Reproduce Empirical Research Results

## Run & inspect

Run tables and figures and read the code behind them.

- [`run_replication()`](https://replicate-anything.github.io/replicateEverything/reference/run_replication.md)
  : Run a single replication or all replications for a paper
- [`get_code()`](https://replicate-anything.github.io/replicateEverything/reference/get_code.md)
  : Retrieve replication code for a paper
- [`describe_study_dag()`](https://replicate-anything.github.io/replicateEverything/reference/describe_study_dag.md)
  : Text representation of the study DAG for Shiny / CLI

## Discovery

Find studies and inspect replication metadata.

- [`load_index()`](https://replicate-anything.github.io/replicateEverything/reference/load_index.md)
  : Load the replication registry index
- [`search_papers()`](https://replicate-anything.github.io/replicateEverything/reference/search_papers.md)
  : Search replicated papers
- [`get_study()`](https://replicate-anything.github.io/replicateEverything/reference/get_study.md)
  : Resolve a study handle (metadata once)
- [`summary_study()`](https://replicate-anything.github.io/replicateEverything/reference/summary_study.md)
  : Summarize a study by DOI / handle (constructs then summarizes)
- [`summary(`*`<replicate_study>`*`)`](https://replicate-anything.github.io/replicateEverything/reference/summary.replicate_study.md)
  : Study overview (metadata, steps, related, gaps)
- [`list_replications()`](https://replicate-anything.github.io/replicateEverything/reference/list_replications.md)
  : List available replications for a paper

## Contribute: build & check

Bake precomputed outputs and validate a study repo before registration.

- [`get_started()`](https://replicate-anything.github.io/replicateEverything/reference/get_started.md)
  : Scaffold a local starter study
- [`build_study_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_study_outputs.md)
  : Build display outputs for a study repository
- [`check_and_bake_study()`](https://replicate-anything.github.io/replicateEverything/reference/check_and_bake_study.md)
  : Build outputs and validate a study (contributor)

## Maintainer: registry ops

Register studies, refresh derived registry files, and audit the
portfolio.

- [`register_study()`](https://replicate-anything.github.io/replicateEverything/reference/register_study.md)
  : Validate then sync a study into the registry (maintainer)
- [`refresh_registry()`](https://replicate-anything.github.io/replicateEverything/reference/refresh_registry.md)
  : Refresh registry derived files (maintainer; light by default)
- [`audit_everything()`](https://replicate-anything.github.io/replicateEverything/reference/audit_everything.md)
  : Audit all registry replications
- [`audit_report()`](https://replicate-anything.github.io/replicateEverything/reference/audit_report.md)
  : Read-only portfolio view of registry audit health

## Maintainer: setup & diagnostics

Probe and install study dependencies; local monorepo and deploy
diagnostics.

- [`configure_local_monorepo()`](https://replicate-anything.github.io/replicateEverything/reference/configure_local_monorepo.md)
  : Configure options for a local replicate-anything monorepo
- [`check_study_compatibility()`](https://replicate-anything.github.io/replicateEverything/reference/check_study_compatibility.md)
  : Check yaml-declared dependencies against this machine (no installs)
- [`install_dependencies()`](https://replicate-anything.github.io/replicateEverything/reference/install_dependencies.md)
  : Install declared dependencies for a study, or for the whole registry
- [`maintainer_dependency_hint()`](https://replicate-anything.github.io/replicateEverything/reference/maintainer_dependency_hint.md)
  : Maintainer guidance when dependencies or executables are missing
- [`package_build_info()`](https://replicate-anything.github.io/replicateEverything/reference/package_build_info.md)
  : Package version and build identity
- [`package_deploy_diagnostics()`](https://replicate-anything.github.io/replicateEverything/reference/package_deploy_diagnostics.md)
  : Diagnose Shiny deployment and installed package identity
- [`build_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/build_outputs.md)
  : Build precomputed outputs
- [`validate_outputs()`](https://replicate-anything.github.io/replicateEverything/reference/validate_outputs.md)
  : Validate precomputed outputs

## Shiny app

Launch the bundled Shiny demo locally.

- [`run_shiny_app()`](https://replicate-anything.github.io/replicateEverything/reference/run_shiny_app.md)
  : Run the bundled Shiny demo app
- [`save_local_shiny()`](https://replicate-anything.github.io/replicateEverything/reference/save_local_shiny.md)
  : Copy the bundled Shiny app into a deploy directory

## AI skills

Read bundled AI agent skill files (onboarding, Dataverse, registry
include).

- [`ai_skills()`](https://replicate-anything.github.io/replicateEverything/reference/ai_skills.md)
  : List bundled AI skills
- [`ai_skill()`](https://replicate-anything.github.io/replicateEverything/reference/ai_skill.md)
  : Read a bundled AI skill
- [`ai_skill_path()`](https://replicate-anything.github.io/replicateEverything/reference/ai_skill_path.md)
  : Get the path to a bundled AI skill
