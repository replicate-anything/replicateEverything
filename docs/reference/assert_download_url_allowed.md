# Reject a URL that is not safe to fetch

Reject a URL that is not safe to fetch

## Usage

``` r
assert_download_url_allowed(url, extra_hosts = NULL)
```

## Arguments

- url:

  Candidate URL.

- extra_hosts:

  Optional extra allowlisted hosts.

## Value

Invisibly `url`, or stops.
