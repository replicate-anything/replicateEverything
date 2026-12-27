# Extensions Display treats as a saved figure image

When a figure declares one of these, Display returns the image file(s)
and does not load non-image `outputs:` (analysis objects, tabular sinks,
etc.) that would otherwise be stacked as panels or passed to `format_*`.

## Usage

``` r
figure_display_image_ext_regex()
```
