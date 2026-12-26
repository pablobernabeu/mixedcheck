# Versions of the shared specification

Returns the versions of the registry of checks, the schemas and the
canonicaliser recorded in the copy of the shared specification installed
with the package. The Python package's `mixedcheck.spec_versions()`
returns the same names and values from its own copy.

## Usage

``` r
spec_versions()
```

## Value

A named list with the elements `registry`, `schemas` and
`canonicaliser`. Each element is a version number held as a character
string.

## Examples

``` r
spec_versions()
#> $registry
#> [1] "0.1.0"
#> 
#> $schemas
#> [1] "0.1.0"
#> 
#> $canonicaliser
#> [1] "0.1.0"
#> 
```
