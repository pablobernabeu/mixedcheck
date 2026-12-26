# Write a results document and its internal sidecar

Writes the results document of a results object to `path` as its
canonical bytes, the JSON text that RFC 8785 defines, and the internal
sidecar to `sidecar`. The sidecar holds the commitment keys of the run,
the pseudonyms of a shareable document and `results_hash`, the SHA-256
of the bytes written to `path`, so it must stay on the analyst's
machine. Every document of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
commits to its analysis table with a key, so the sidecar is always
written.

## Usage

``` r
write_results(results, path, sidecar)
```

## Arguments

- results:

  A results object, as
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  returns it.

- path:

  The path of the results document, as a character string.

- sidecar:

  The path of the internal sidecar, as a character string, which must
  differ from `path`.

## Value

The results file hash, invisibly: 'sha256:' followed by the 64
lower-case hexadecimal digits of the SHA-256 digest of the bytes written
to `path`.

## Details

File names show which files may be shared: the name of `path` must end
in '.internal.json' exactly when the document is internal, and the name
of `sidecar` must always end in it. No suffix is added, so the caller
sees the name of each file written. Existing files are replaced.

A results object is a list of class 'mixedcheck_results' with the
elements `document`, the results document in the form that
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns, and `sidecar`, the sidecar without `results_hash`. Printing it
shows the banner of its privacy mode, for an internal document of a run
at T1 or T2 with a finding on the analysis sample the rows of the design
sample and of the analysis sample, and one line for each finding.

## Errors

A file name whose suffix does not match gives an error of class
`mixedcheck_error` with the code E7010, and a commitment key found in a
shareable document the code E1315. A document that the writer cannot
write in the data profile gives the writer's code at its JSON Pointer.
Arguments of the wrong type, and a `sidecar` equal to `path`, give an
ordinary error.

## See also

Other results documents:
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)

## Examples

``` r
# Fixture Z01 of the pathology zoo (pathology_zoo()) in internal mode.
fixture <- pathology_zoo("Z01")
key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- audit(fixture$data, fixture$formula, fixture$declaration, privacy = "internal",
                 key = key)

# An internal document is written to a file whose name says so.
path <- file.path(tempdir(), "audit.internal.json")
sidecar <- file.path(tempdir(), "audit.sidecar.internal.json")
write_results(results, path, sidecar)
validate_results(path, sidecar, data = fixture$data,
                 declaration = fixture$declaration)$privacy$mode
#> [1] "internal"

# An internal document cannot be written to a file named as shareable.
problem <- tryCatch(write_results(results, file.path(tempdir(), "audit.json"), sidecar),
                    mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The internal results document must be written to a file whose name ends in '.internal.json'."
unlink(c(path, sidecar))
```
