# Strip active content from artifact HTML before Shiny Display

Keeps table markup used by esttab / modelsummary. Removes scripts,
iframes, event handlers, and javascript: URLs so Display cannot inject
active content into the Shiny origin.

## Usage

``` r
sanitize_display_html(html)
```

## Arguments

- html:

  Character HTML string.

## Value

Sanitized HTML.
