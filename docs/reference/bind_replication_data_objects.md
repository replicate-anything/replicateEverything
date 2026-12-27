# Bind yaml-loaded objects into the step environment by file stem

Lets analysis functions keep default arguments named after the data
files (`data/wave2_survey.rda` -\> `wave2_survey`) without searching the
tree.

## Usage

``` r
bind_replication_data_objects(env, data, data_paths)
```
