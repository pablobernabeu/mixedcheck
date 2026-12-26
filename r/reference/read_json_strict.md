# Read JSON text with the strict reader

Reads a JSON document under one of the two profiles of mixedcheck, or in
the plain mode without a profile, and reports the first problem it finds
as an error with a stable code. The reader refuses a byte-order mark,
invalid UTF-8, duplicate keys, empty keys, unpaired surrogate escapes,
U+0000, NaN and the infinities, numbers that a double cannot hold and
containers nested more than 64 levels deep. The hashable profile also
refuses null, keys outside the Basic Multilingual Plane, integers beyond
9007199254740991 in magnitude, non-integers with more than 15
significant digits or below 1e-307 in magnitude, and strings that are
not in Unicode normalisation form C or hold a code point that Unicode
14.0 does not assign. The data profile also refuses keys outside the
Basic Multilingual Plane.

## Usage

``` r
read_json_strict(source, profile = c("data", "hashable", "plain"))
```

## Arguments

- source:

  A file path, as a character string, or the bytes of the input, as a
  raw vector.

- profile:

  The profile: `"data"`, `"hashable"` or `"plain"`.

## Value

The value read: objects as named lists, with members in the order of the
input, arrays as unnamed lists, strings as character strings marked
UTF-8, numbers as doubles, booleans as logical values and null as
`NULL`. An empty object is `setNames(list(), character(0))`.

## Details

Numbers are converted to the nearest double with correct rounding,
through jsonlite's parser, never with
[`as.numeric()`](https://rdrr.io/r/base/numeric.html).

## Errors

A problem is signalled as an error of class `mixedcheck_error`, whose
element `issues` holds one issue: a list with the `code` of the shared
error catalogue, the rendered `message` and the byte `offset` at which
the problem lies, counted from 0, when the code has a location.

## Examples

``` r
read_json_strict(charToRaw('{"b": [1.50, true], "a": "x"}'), "hashable")
#> $b
#> $b[[1]]
#> [1] 1.5
#> 
#> $b[[2]]
#> [1] TRUE
#> 
#> 
#> $a
#> [1] "x"
#> 

path <- tempfile(fileext = ".json")
writeBin(charToRaw('{"a": 1, "a": 2}'), path)
problem <- tryCatch(read_json_strict(path), mixedcheck_error = function(e) e)
problem$issues[[1]]$code
#> [1] "E1029"
unlink(path)
```
