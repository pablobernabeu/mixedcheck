# Hash of the canonical bytes of a value

Hashes the canonical bytes of a value and writes the hash as documents
write it: 'sha256:' followed by the 64 lower-case hexadecimal digits of
the SHA-256 digest.

## Usage

``` r
canonical_hash(x, profile = c("data", "hashable", "plain"))
```

## Arguments

- x:

  The value to write.

- profile:

  The profile: `"data"`, `"hashable"` or `"plain"`.

## Value

A character string: 'sha256:' followed by the 64 lower-case hexadecimal
digits of the SHA-256 digest of the canonical bytes.

## Errors

A value that cannot be written is signalled as an error of class
`mixedcheck_error`, whose element `issues` holds one issue with the
`code` of the shared error catalogue, the rendered `message` and the
JSON Pointer of the value as `pointer`.

## Examples

``` r
canonical_hash(list(title = "study", n = list(1, 2.5)), "hashable")
#> [1] "sha256:a5af24013cc40a028e709a636ce1f1ef9bf66262ca8310f2f5266c6ed3603e1b"
```
