# Follow HTTPS redirects while re-checking the allowlist

Follow HTTPS redirects while re-checking the allowlist

## Usage

``` r
safe_http_get(
  url,
  dest = NULL,
  timeout = 20,
  extra_hosts = NULL,
  max_redirects = 5L,
  accept = NULL
)
```
