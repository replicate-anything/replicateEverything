# Place the Quarto audit HTML in docs/ and drop a root leftover

Quarto writes `audit_everything.html` beside the qmd. GitHub Pages
publishes only `docs/`, so the public file is
`docs/audit_everything.html`. After a successful copy, the root leftover
is removed.

## Usage

``` r
place_registry_audit_html(root, docs_dir)
```
