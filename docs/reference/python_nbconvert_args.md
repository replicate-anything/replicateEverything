# Build `python -m jupyter nbconvert --execute` argv

Always appends a non-empty notebook path ending in `.ipynb`. Paths are
shell-quoted for [`system2()`](https://rdrr.io/r/base/system2.html)
(which pastes args into a shell command line).

## Usage

``` r
python_nbconvert_args(notebook_path, output_basename, output_dir)
```

## Arguments

- notebook_path:

  Absolute path to the `.ipynb` to execute.

- output_basename:

  Output notebook filename (no directory).

- output_dir:

  Directory for the executed notebook.

## Value

Character vector of arguments following the Python executable.
