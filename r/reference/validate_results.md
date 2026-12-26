# Validate a results document and verify its sidecar

Validates a results document in the five stages of the [results
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#results-document)
and stops after the first stage that finds a problem: reading in the
data profile, the version at `/results_version`, the structure against
the results schema, the rules on findings and the access log, with the
invariants of a shareable document, and the rules that compare each
finding with the registry entry of its check. A document produced with
another registry is reported with the warning W7090, and its findings
are not compared with registry entries.

## Usage

``` r
validate_results(document, sidecar = NULL, data = NULL, declaration = NULL)
```

## Arguments

- document:

  A results document: the path of a file, the value that
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  returns or a results object, as
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  returns it. A document in memory is first written in the data profile,
  and the hash of its canonical bytes stands for the hash of the file.

- sidecar:

  `NULL`, or the internal sidecar of the document: the path of a file or
  the value that
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  returns.

- data:

  `NULL`, or the data of the run that produced the document: the path of
  its CSV file, or a data frame, as
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  accepts them. A document that commits to a data file needs its path.
  The commitments are recomputed from the data, so `data` needs the keys
  of a sidecar.

- declaration:

  `NULL`, or the declaration of the run, as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  accepts it, when the run had one. It is used only with `data`.

## Value

The document, invisibly: the value read from a file, in the form that
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns, or the document given in memory.

## Details

With a sidecar, the sidecar is then read in the data profile and its
version, structure and rules are checked, and it is verified against the
document: the hash of the results file, the keys that the commitments of
the document name and, with `data`, every commitment to the data file,
the analysis table and an outcome column, recomputed from the data with
the keys of the sidecar. A results object without `sidecar` is verified
against the sidecar it holds, without the check of the results file
hash, which it does not hold.

## Errors

A document that is not valid gives an error of class `mixedcheck_error`,
whose element `issues` lists the problems of the first stage that finds
any, each with the `code` of the shared error catalogue, the rendered
`message` and its location. Reading reports one problem, located by the
byte `offset` in the file or, for a document in memory, by the JSON
Pointer of the value that cannot be written. The later stages report
every problem they find, located by JSON Pointer as `pointer`, sorted by
pointer, code and message and capped at 100. A document whose registry
hash differs from that of the registry of this release gives a warning
of class `mixedcheck_warning` with the code W7090 alone. A sidecar that
is not valid, or that does not agree with the document, gives an error
with the issues of the first stage that finds any:

- One issue from reading.

- E1441 for its version.

- The structural issues.

- The issues of its rules (E1321, E7060 and E7061).

- The issues of verification, in this order: E1321 at `/results_hash`,
  E1313 for each key that the sidecar lacks, E1321 at
  `/inputs/declaration/hash` when the declaration given with the data is
  not that of the run or the run had none, and E1314 at each commitment
  that the data do not match.

A declaration that is not valid, or data that cannot be read, give the
error of
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
or
[`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md),
and a data frame with a value outside the declared categories of its
field gives E5012, as in
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md).
Arguments of the wrong type, `data` without a sidecar and `declaration`
without `data` give an ordinary error.

## See also

Other results documents:
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)

## Examples

``` r
# The shareable document of an audit of fixture Z01 of the pathology zoo
# (pathology_zoo()), validated with its sidecar, data and declaration.
fixture <- pathology_zoo("Z01")
key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- audit(fixture$data, fixture$formula, fixture$declaration, key = key)
path <- file.path(tempdir(), "audit.json")
sidecar <- file.path(tempdir(), "audit.sidecar.internal.json")
write_results(results, path, sidecar)
value <- validate_results(path, sidecar, data = fixture$data,
                          declaration = fixture$declaration)
value$privacy$mode
#> [1] "shareable"

# A document of another registry: its findings are not compared with
# registry entries, and a warning says so.
document <- read_json_strict(path, "data")
other <- document
other$inputs$registry_hash <- paste0("sha256:", strrep("0", 64))
found <- tryCatch(validate_results(other), mixedcheck_warning = function(w) w)
found$issues[[1]]$code
#> [1] "W7090"

# A finding of a check that the registry does not have.
document$findings[[length(document$findings)]]$check <- "structure.no_such_check"
problem <- tryCatch(validate_results(document), mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The check 'structure.no_such_check' at /findings/20/check is not in the registry."
unlink(c(path, sidecar))
```
