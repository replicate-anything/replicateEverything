# Sanitize a Jupyter notebook so nbformat validation accepts it

Older or hand-edited notebooks sometimes omit required stream-output
fields (notably `name`: `stdout`/`stderr`). Current `nbconvert`
validates the input notebook before execute and fails with
`NotebookValidationError: 'name' is a required property`. Writes a
sanitized copy and returns its path.

## Usage

``` r
sanitize_notebook_for_nbconvert(notebook_path, dest_path = NULL)
```

## Arguments

- notebook_path:

  Path to the source `.ipynb`.

- dest_path:

  Optional destination path. Defaults to a temp file.

## Value

Character path to the sanitized notebook.
