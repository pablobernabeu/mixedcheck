# SHA-256 hashes of bytes and files

`hash_bytes()` hashes bytes held in memory and `hash_file()` the bytes
of a file as stored. Both write the hash as documents write it:
'sha256:' followed by the 64 lower-case hexadecimal digits of the
SHA-256 digest. A character string is never hashed directly, because its
bytes depend on its encoding. Use
[`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
for the hash of a value.

## Usage

``` r
hash_bytes(x)

hash_file(path)
```

## Arguments

- x:

  A raw vector.

- path:

  The path of a file.

## Value

A character string: 'sha256:' followed by the 64 lower-case hexadecimal
digits of the SHA-256 digest of the bytes.

## Errors

`hash_file()` signals an error of class `mixedcheck_error` with the code
E1001 when the file does not exist and E1002 when it cannot be read.

## Examples

``` r
hash_bytes(charToRaw("abc"))
#> [1] "sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

path <- tempfile()
writeBin(charToRaw("abc"), path)
hash_file(path)
#> [1] "sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
unlink(path)
```
