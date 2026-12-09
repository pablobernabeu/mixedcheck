# Canonical bytes of a value

Serialises an R value as JSON by RFC 8785, the JSON Canonicalization
Scheme, and returns its UTF-8 bytes. Members are sorted by their keys,
strings carry the minimal escapes and no white space is written. Numbers
are written as ECMAScript writes them, as the shortest decimal that
converts back to the same double. The value is checked against the rules
of the profile first.

## Usage

``` r
canonical_bytes(x, profile = c("data", "hashable", "plain"))
```

## Arguments

- x:

  The value to write.

- profile:

  The profile: `"data"`, `"hashable"` or `"plain"`.

## Value

A raw vector with the canonical bytes.

## Details

A named list is an object and an unnamed list an array, a character
string a string, a double or integer a number and a logical value a
boolean. Vectors must have length 1. `NULL` and `NA` of any type are
null, which only the data profile and the plain mode accept. In the data
profile and the plain mode, `NaN`, `Inf` and `-Inf` are written as the
strings 'NaN', 'Infinity' and '-Infinity'. Strings must be ASCII or
marked UTF-8 or latin1, in every locale, since the encoding of an
unmarked string with other bytes cannot be known. The value that
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
returns holds marked strings.

## Errors

A value that cannot be written is signalled as an error of class
`mixedcheck_error`, whose element `issues` holds one issue with the
`code` of the shared error catalogue, the rendered `message` and the
JSON Pointer of the value as `pointer`.

## Examples

``` r
bytes <- canonical_bytes(list(b = list(1.5, TRUE), a = "x"), "hashable")
rawToChar(bytes)
#> [1] "{\"a\":\"x\",\"b\":[1.5,true]}"
rawToChar(canonical_bytes(list(1e21, 0.1 + 0.2, 1e-7)))
#> [1] "[1e+21,0.30000000000000004,1e-7]"
```
