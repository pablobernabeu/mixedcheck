# Keyed commitments

A keyed commitment is the HMAC-SHA-256 of a message under a commitment
key. Shareable files carry commitments in place of hashes of
person-level data, because an unkeyed hash of a small data set can be
reversed by trying every possible value. The message for 'data_file' is
the bytes of a raw data file as stored, which
`readBin(path, "raw", file.size(path))` reads. The messages for
'analysis_table' and 'outcome_column' are the canonical JSON bytes that
the [results
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#analysis-table-commitment)
builds from the data, which
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
commits to and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
recomputes.

## Usage

``` r
keyed_commitment(
  message,
  key,
  covers = c("data_file", "analysis_table", "outcome_column")
)
```

## Arguments

- message:

  The bytes committed to, as a raw vector.

- key:

  A commitment key, as 64 lower-case hexadecimal digits.

- covers:

  What the message is: 'data_file', the default, 'analysis_table' or
  'outcome_column'.

## Value

A list with the members `algorithm`, `covers`, `digest` and `key_id`,
the form of a keyed commitment in a results document.

## Errors

A key of another form gives an error of class `mixedcheck_error` with
the code E1311.

## Examples

``` r
# The data file of fixture Z19N of the pathology zoo (pathology_zoo()), as
# installed with the package. With this key, audit() writes the same
# commitment at /inputs/data/data_file when it reads the data from the file.
path <- pathology_zoo("Z19N")$data_file
key <- paste(sprintf("%02x", 0:31), collapse = "")
keyed_commitment(readBin(path, "raw", file.size(path)), key)
#> $algorithm
#> [1] "hmac-sha256"
#> 
#> $covers
#> [1] "data_file"
#> 
#> $digest
#> [1] "ae9d656c2b36786a72285217d271e7003070ed624e10aa16161413a4e3873ed6"
#> 
#> $key_id
#> [1] "630dcd2966c43366"
#> 
```
