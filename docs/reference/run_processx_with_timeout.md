# Run a command with processx and kill the child on timeout

Falls back to [`system2()`](https://rdrr.io/r/base/system2.html) when
processx is missing (no kill).

## Usage

``` r
run_processx_with_timeout(
  command,
  args,
  timeout = 900,
  stdout = "|",
  stderr = "|",
  wd = NULL,
  env = NULL,
  label = "Process"
)
```

## Arguments

- command:

  Executable.

- args:

  Character vector of arguments.

- timeout:

  Seconds; `0` or negative means no limit.

- stdout, stderr:

  processx / system2 destinations.

- wd:

  Working directory.

- env:

  Named environment vector; secrets should already be stripped.

- label:

  Engine label for the timeout error.

## Value

Integer exit status.
