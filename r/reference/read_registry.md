# The registry of checks

Returns the compiled registry of checks installed with the package:
every check that the package runs, with what it reads, its statistics,
thresholds, decision rules, messages, remedies and sources, together
with the parameters of the privacy filter. The Python package's
`mixedcheck.read_registry()` returns the same document from its own
copy. [The checks of an
audit](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.html)
lists the checks with their summaries, remedies and references.

## Usage

``` r
read_registry()
```

## Value

A named list with the members `registry_version`, `entries`, the entries
in ascending order of identifier, and `privacy`, as
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns them.

## Details

The registry is read once per session. Its SHA-256 digest is compared
with the manifest of the vendored files, it is read with the strict
reader in the hashable profile and its version must lie in the line that
this release supports, 0.1.

## Errors

A registry that cannot be loaded gives an error of class
`mixedcheck_error`, with the code E1321 when the file differs from its
manifest, a code of the strict reader when it cannot be read and E1441
when its version is not supported.

## Examples

``` r
registry <- read_registry()
registry$registry_version
#> [1] "0.1.0"
vapply(registry$entries, function(entry) entry$id, "")[1:3]
#> [1] "assignment.constant_within_unit" "assignment.design_df"           
#> [3] "assignment.unit_in_random_part" 
```
