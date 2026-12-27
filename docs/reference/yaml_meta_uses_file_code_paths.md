# Whether any yaml step `code:` value is a file path

File paths contain `/` or a script extension (`.R`, `.do`, `.py`,
`.ipynb`). Bare function names (legacy package yaml) return `FALSE`.

## Usage

``` r
yaml_meta_uses_file_code_paths(meta)
```
