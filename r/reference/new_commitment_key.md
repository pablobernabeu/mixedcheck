# Commitment keys

A commitment key is 32 bytes, written as 64 lower-case hexadecimal
digits. `new_commitment_key()` creates one from a cryptographically
secure source of random bytes, never from R's random number generator,
whose state it leaves unchanged: the operating system's generator
through /dev/urandom on Unix-alikes and, where /dev/urandom does not
exist, as on Windows, or cannot be read,
[`openssl::rand_bytes()`](https://rdrr.io/pkg/openssl/man/rand_bytes.html)
when the package openssl is installed. `commitment_key_id()` returns the
identifier of a key, the first 16 hexadecimal digits of the SHA-256
digest of its 32 bytes, by which a verifier finds the key. Keys belong
in the internal sidecar of a results document and never in a shareable
file.

## Usage

``` r
new_commitment_key()

commitment_key_id(key)
```

## Arguments

- key:

  A commitment key, as 64 lower-case hexadecimal digits.

## Value

`new_commitment_key()` returns a key as the internal sidecar stores it,
a list with the members `created`, the UTC time of creation as a string
of the form YYYY-MM-DDTHH:MM:SSZ, `key`, the key as 64 lower-case
hexadecimal digits, and `key_id`, its identifier. The time is that of
the environment variable MIXEDCHECK_TIME when it is set, as for
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md).
`commitment_key_id()` returns the identifier of the key, a character
string of 16 lower-case hexadecimal digits.

## Errors

A key of another form gives an error of class `mixedcheck_error` with
the code E1311. On Windows, and wherever else /dev/urandom cannot be
read, a new key needs the package openssl. Without it,
`new_commitment_key()` gives the code E1312, and a key must be supplied.
A value of MIXEDCHECK_TIME other than a whole number of seconds gives an
ordinary error.

## Examples

``` r
commitment_key_id(paste(rep("0f", 32), collapse = ""))
#> [1] "9b68d49bb092f712"
key <- tryCatch(new_commitment_key(), mixedcheck_error = function(e) NULL)
if (!is.null(key)) key$key_id
#> [1] "4b9d1278e0cf14c6"
```
