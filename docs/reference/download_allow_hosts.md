# Hosts allowed for outbound fetches

Includes GitHub, the configured registry repo host, declared Dataverse /
ICPSR hosts, and `options(replicateEverything.download_allow_hosts)`.

## Usage

``` r
download_allow_hosts(extra_hosts = NULL)
```

## Arguments

- extra_hosts:

  Optional extra hostnames (e.g. yaml `dataverse.server`).

## Value

Character vector of lowercase hostnames.
