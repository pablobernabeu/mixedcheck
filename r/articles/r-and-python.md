# The R and Python packages

mixedcheck is written in R and in Python, as two packages of the same
name that implement one specification. From the same inputs, they give
the same findings, with real-valued statistics that agree within a
stated tolerance, and the same plans. They also compute the same hashes
of the declaration, of the intermediate representation (IR) of each
model and of the design section of each plan. A results document also
records the software that wrote it, and a plan records the language that
wrote it and the engines of that language. The files that the two
packages write therefore differ in these members. This page sets out
what the packages share, how their agreement is tested and where their
results may differ. It then lists the differences that a user meets when
moving from one language to the other or reproducing a result in it. The
[same page on the Python
site](https://pablobernabeu.github.io/mixedcheck/python/r-and-python/)
shows its examples in Python.

## What the packages share

The packages share the artefacts in the table below, each maintained in
one place in the repository.

| Artefact | What it holds |
|----|----|
| The specification | the rules in prose, such as how JSON is read, written and hashed ([conventions.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md)), how a formula becomes the IR of a model ([ir.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md)) and what a plan or a results document holds ([documents.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md)) |
| The registry of checks | each check that [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) runs, with its statistics, thresholds and messages ([registry.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)) |
| The schemas | the JSON Schemas of the documents, among them the declaration, the IR, the plan and the results document |
| The error catalogue | the code and message of every error and warning ([errors.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md)) |
| The conformance corpora | inputs with the outputs that both packages must give for them |
| The pathology zoo | small simulated data sets, each with the findings that [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) is expected to give for it |

A script copies the shared files, among them the compiled registry, the
schemas, the error catalogue and the zoo, into each package byte for
byte, with a manifest of their SHA-256 digests. It copies the corpora
into the tests of each package. Each package compares the registry and
the files of the zoo with the manifest before it reads them. The two
packages also export the same functions, with the same arguments in the
same order and the same defaults. Both take a formula as a string
written as for lme4, with the differences that the [specification of the
formula
grammar](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md#differences-from-r-and-lme4)
lists.

Fixture Z05N of the zoo is a crossed design of subjects and items. The
plan below is built from it. Its design-plan hash covers the design
section of the plan, which both packages compute identically.

``` r

library(mixedcheck)
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
plan$design_plan_hash
```

    [1] "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff"

The same steps in Python print the same hash.

``` python
import mixedcheck as mc

fixture = mc.pathology_zoo("Z05N")
plan = mc.design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
print(plan["design_plan_hash"])
```

Outside its design section, a plan records the language that wrote it
and, in its execution bindings, how each engine installed in that
language would express each rung. A plan written in R names lme4 and
brms, and a plan written in Python names statsmodels, each engine only
when it is installed.

``` r

plan$language
```

    [1] "R"

``` r

vapply(plan$bindings, function(entry) entry$binding$engine$name, "")
```

    [1] "lme4"

[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md),
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md),
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
and
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
take a plan written by either package, and for the same plan the two
packages write the same text and compute the same cells for each plot.
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
also accepts a plan written in the other language. It compares a run
with the plan by the declaration hash and by the IR hashes of the rungs,
which both languages compute alike.

## How their agreement is tested

In CI, each package’s tests run every case of the conformance corpora
from its own copy. The parity harness in
[parity/](https://github.com/pablobernabeu/mixedcheck/blob/main/parity/README.md)
runs both packages on every case and on every directory of the pathology
zoo. It compares each outcome with the outcome of the other language and
with the expected one. R runs twice, in the locales C.UTF-8 and C, since
R’s handling of text that is not ASCII can depend on the locale. The
harness also has both packages read every shared JSON file of the
specification and compares the results byte for byte. It counts as a
mismatch any run that reports a code that the error catalogue reserves
for the other language. For each directory of the zoo, it checks that
the two packages build the same plan with
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
its language, package version and bindings set aside. The
preregistration text and the description of the plan must match, and so
must the cells of both plots and the declaration that
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
drafts.

The differential test in parity/differential/ runs both packages on
inputs for which no corpus states an outcome and requires their outcomes
to agree. Its inputs are the tables on which the simulations in
sim/disclosure/ attack the privacy filter, realistic designs and edge
cases generated from seeds, and every directory of the zoo. Each input
runs in internal and in shareable mode. The workflow
[parity.yaml](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/workflows/parity.yaml)
runs the harness and the differential test with the current release of R
and with Python 3.11, the oldest version that the Python package
supports. It runs on every pull request and every push to main that
changes either package, the shared artefacts or the harness.

## Where results may differ

Most outputs must match exactly, from error codes and the messages and
locations of issues to canonical bytes, hashes, IRs and the design
sections of plans. Every count, ratio, category, name and label of a
finding must match as well. Real-valued statistics are the exception.
They come from sums, determinants, eigenvalues and singular values that
the two languages compute in different orders and with different
linear-algebra libraries, so their last digits can differ. Two values x
and y match when `|x - y| <= 1e-12 + 1e-9 * max(|x|, |y|)`. The [rules
of
comparison](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md#comparison-across-languages)
state wider tolerances, each with its reason, for the variance inflation
factors of design.collinearity, the condition number of
design.scale_disparity and the smallest eigenvalue of
identifiability.gram_rank. The bounds, optimum and margin of
outcome.separation, which the two languages compute with different
solvers, match within a tolerance that the check’s registry entry sets.
A message renders the values of its own finding, so the messages of two
findings whose values match can show those values differently, for
instance as neighbouring roundings.

A finding is marked near_threshold when a real-valued statistic lies
within its tolerance of a threshold that decides the finding. The same
holds when a value that the check compares with a tolerance of its own,
such as an eigenvalue, lies close to that tolerance. Its finding status,
message and threshold_proximity may then differ between the languages,
since the value can fall on either side of the threshold or tolerance.
For such a finding of outcome.separation or identifiability.gram_rank,
some statistics may differ as well. The sequential rule that drops
aliased columns from the fixed-effects matrix X compares the residual of
each column, relative to the column’s norm, with a tolerance of 1e-7. A
count or name that it decides, such as the columns it drops, can differ
for a residual within rounding error of that tolerance. Such inputs lie
outside the parity of the packages, and every residual in the corpora
lies at least a factor of 10 from the tolerance.

Three values in a results document record what wrote it and are never
compared. They are the time of the run in `created`, the version of the
package in `versions` and the member `software`. That member names the
language and its version, the library that normalises Unicode text and
any other package whose results the findings use. The audit below takes
a fixed commitment key, so that its keyed commitments are the same in
every run and in both languages. This key is public, so a real analysis
leaves the key to
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md).

``` r

key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- audit(fixture$data, fixture$formula, fixture$declaration, key = key)
unlist(results$document$software)
```

           language         runtime unicode.library unicode.version 
                "R"         "4.6.2"          "utf8"         "1.2.6" 

Since `software` names the language, two documents written from the same
inputs in different languages have different file hashes even when every
finding agrees. They are compared member by member.

## Differences that a user meets

The packages return the same values in each language’s own types and
report problems in each language’s own way. The tables below list the
differences that a user can meet, by topic.

### Objects and errors

The objects that the functions return and the errors and warnings that
they give take these forms.

|  | R | Python |
|----|----|----|
| Version of the package | `packageVersion("mixedcheck")` | `mixedcheck.__version__` |
| An error with a code of the catalogue | a condition of class `mixedcheck_error`, whose element `issues` lists the codes, messages and locations | `MixedcheckError`, a subclass of `ValueError`, whose attribute `issues` lists them |
| A warning with a code of the catalogue | a condition of class `mixedcheck_warning`, with the element `issues` | `MixedcheckWarning`, a subclass of `UserWarning`, with the attribute `issues` |
| An argument of the wrong type, or outside its choices | an ordinary error | `TypeError` for the type and `ValueError` for the value |
| The results of [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) | a list of class `mixedcheck_results` with the elements `document` and `sidecar`, which prints as the banner of its privacy mode, for an internal run that reads the outcome the rows of the design sample and of the analysis sample, and one line for each finding | a `Results` object with the attributes `document` and `sidecar`, which prints as the banner of its privacy mode, for an internal run that reads the outcome the rows of the design sample and of the analysis sample, and one line for each finding, the lines that its method `Results.lines()` returns |
| Bytes, as [`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md) returns them and [`hash_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md), [`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md) and [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md) take them | a raw vector | a `bytes` object |

In R,
[`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md),
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md),
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md),
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md),
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
return their values invisibly, so the console shows a value only when it
is printed explicitly. Five arguments take one of a set of values, which
the R function lists in its usage: `profile` of
[`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md),
[`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
and
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md),
`covers` of
[`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md)
and `which` of
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md).
The first value in the list is the default, the one that the Python
function declares.

### Documents in memory

Declarations, IRs, plans and results documents are held in each
language’s own containers. The readers return them in these forms.

| JSON | R | Python |
|----|----|----|
| object | a named list, and `setNames(list(), character(0))` when empty | a dict with str keys |
| array | an unnamed list, never simplified to a vector | a list |
| string | a character string, marked UTF-8 when it is not ASCII | a str |
| number | a double, always | an int for a number written without a fraction or an exponent and lying between -9007199254740991 and 9007199254740991, and a float otherwise |
| true, false | `TRUE`, `FALSE` | `True`, `False` |
| null | `NULL` | `None` |

The writers also accept R integers, R’s `NA` in place of null and numpy
scalars. They refuse a value that has no JSON form. In R, an object with
a class, such as a factor, a date or a data frame, gives E1301. An
atomic vector of length other than 1 gives E1302, and a list with
missing, empty or duplicated names gives E1303. In Python, a tuple, a
set, bytes, a key that is not a str and a numpy array give E1301.

### Data, missing values and row numbers

Both packages read a data frame column by column, with the same rules
for numbers, strings, logical values and labels. Missing values follow
each language’s own conventions, and the row numbers that the packages
return differ by one.

|  | R | Python |
|----|----|----|
| Data | a data frame | a pandas DataFrame |
| Categorical columns | a factor, read by its labels, with its level order and contrasts ignored | a pandas categorical, read by its labels, with the order of its categories ignored |
| Missing values | `NA` only | `None` and `pandas.NA`, and the NaN by which pandas marks a missing value of a categorical or of its string dtype |
| NaN and the infinities | values, refused with E6073 in a row that the model uses | values in a numeric column, refused with E6073 in a row that the model uses |
| An outcome column left empty, as in the guides | `NA_real_` | `pd.NA` in the dtype Float64 |
| [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md) | a data frame of double, logical and character columns, with `NA` for a missing value and the attribute `types` | a DataFrame whose columns hold int, float, bool or str values in the dtype object, with `None` for a missing value and `attrs["types"]` |
| Rows in the results of [`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md) and [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md) | row numbers, counted from 1 | positions for `DataFrame.iloc`, counted from 0 |
| `term` in the `z_columns` of [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md) | counted from 1 | counted from 0 |
| X and Z of [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md) | a double matrix and a sparse `dgCMatrix` of the package Matrix | a numpy float64 array in column-major order and a `scipy.sparse.csc_array` |

Positions inside documents count from 0 in both packages, among them the
indices of terms in an IR, JSON Pointers, byte offsets and the numbers
of rungs. In the layout below, the second row has no score, so it leaves
the design sample.

``` r

layout <- data.frame(
  school = c("s1", "s1", "s2", "s2", "s3", "s3"),
  score = c(52, NA, 47, 50, 49, 55),
  y = NA_real_
)
ir <- formula_ir("y ~ score + (1 | school)", data = layout)
design_samples(ir, layout)$design_sample
```

    [1] 1 3 4 5 6

The same layout in Python gives the positions `[0 2 3 4 5]`.

``` python
import pandas as pd

layout = pd.DataFrame({
    "school": ["s1", "s1", "s2", "s2", "s3", "s3"],
    "score": pd.array([52, None, 47, 50, 49, 55], dtype="Float64"),
    "y": pd.array([None] * 6, dtype="Float64"),
})
ir = mc.formula_ir("y ~ score + (1 | school)", data=layout)
print(mc.design_samples(ir, layout)["design_sample"])
```

Neither package takes NaN for a missing value, unless a declaration
lists it among the missing values of its table block. With a NaN in
place of the missing score, the row stays in the design sample, and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
refuses the data with E6073.

``` r

layout$score[2] <- NaN
design_samples(ir, layout)$design_sample
```

    [1] 1 2 3 4 5 6

``` r

tryCatch(design_matrices(ir, layout), mixedcheck_error = function(e) e$issues[[1]]$code)
```

    [1] "E6073"

By default, `pandas.read_csv()` reads an empty field of a numeric column
as NaN, which the Python package takes as a number. Under pandas 2, it
also leaves NaN among the strings of a text column, and the package
refuses a column that mixes strings and numbers. Given
`dtype_backend="numpy_nullable"`, `pandas.read_csv()` reads an empty
field as `pd.NA` in every column.
[`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
reads the file with the declaration and returns the same columns in both
packages.

### Engines, solvers and optional packages

For some tasks, each package relies on software of its own language. The
table lists that software and what each optional package adds.

|  | R | Python |
|----|----|----|
| Execution bindings of a plan | the suggested package lme4, when installed: [`lme4::lmer()`](https://rdrr.io/pkg/lme4/man/lmer.html) for the gaussian family, [`lme4::glmer()`](https://rdrr.io/pkg/lme4/man/glmer.html) for binomial, poisson, gamma and inverse_gaussian, [`lme4::glmer.nb()`](https://rdrr.io/pkg/lme4/man/glmer.nb.html) for negative_binomial and no function for beta and cumulative. Then brms, when installed: `brms::brm()` for every family | statsmodels, when installed: `MixedLM` for the gaussian family alone |
| Solver of the check outcome.separation | the suggested package lpSolve. The check is not available without it | HiGHS, through `scipy.optimize.linprog()` of the required package scipy |
| Declarations written in YAML | the suggested package yaml. Reading YAML gives E3001 without it | PyYAML built with libyaml, from the extra ‘yaml’. Reading YAML gives E3001 without it |
| Plots of a plan | base graphics, on the current device | matplotlib, from the extra ‘plot’, on a new figure |
| The value of [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md) | the cells of the plot, invisibly, as a data frame | the matplotlib Figure, open until `matplotlib.pyplot.close()` closes it |
| A new commitment key | /dev/urandom or, where it cannot be read, as on Windows, the suggested package openssl | the operating system’s generator, through `secrets.token_bytes()` |
| Unicode normalisation | the package utf8 | the module unicodedata of the standard library |
| Linear algebra | base R and the package Matrix | numpy and scipy |

A binding has an entry for every rung, and a rung that its engine cannot
fit as the plan writes it is marked not available, with the engine’s
name. For fixture Z05N, lme4 and brms can express all five rungs, and
MixedLM only rungs 2 to 4, those without correlated random slopes. When
outcome.separation passes its family filter and its availability rules,
the results document names the package of its solver, lpSolve or scipy,
with its version, in `software`. The two Unicode libraries can implement
different versions of Unicode, so both packages normalise only text
whose code points were all assigned by Unicode 14.0, which every version
from 14.0 on normalises alike.

### Codes that only one package gives

Nine codes of the error catalogue, listed below, arise from a feature of
one language, and only the package in that language gives them. The
catalogue,
[spec/errors.json](https://github.com/pablobernabeu/mixedcheck/blob/main/spec/errors.json),
marks each of them with its language, and every other code applies to
both packages.

| Code | Package | When it is given | Why only this package gives it |
|----|----|----|----|
| E1204 | R | A string that is not ASCII has no declared encoding, at an input in a session whose native encoding is not UTF-8, or at a writer or hasher in any session | Only R marks a string with its encoding |
| E1205 | R | A string is marked as bytes | Only R marks a string with its encoding |
| E1302 | R | A writer is given an atomic vector of length other than 1 | An R vector of length 1 cannot be told apart from an array of one element, so an array must be a list |
| E1303 | R | A list given to a writer has missing, empty or duplicated names | An R list can lack names or repeat them, which a dict cannot |
| E1312 | R | No commitment key can be created, since /dev/urandom cannot be read, as on Windows, and the package openssl is not installed | Base R offers no access to the system’s secure generator on Windows. Python’s counterpart is E1316 |
| E1206 | Python | A str holds a surrogate code point, as decoding with ‘surrogateescape’ produces | A Python str can hold a lone surrogate, which UTF-8 text cannot |
| E1316 | Python | `secrets.token_bytes()` fails, because the operating system offers no secure source of random bytes | R’s counterpart is E1312 |
| E7307 | Python | [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md) is asked for the terminal state cluster_robust_cr2 with a declaration that has focal estimands, or [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md) is given a plan with that state | The specification ties this state to cluster-robust inference with the CR2 small-sample correction, through the R package clubSandwich, so only the R package records it in a plan |
| E7321 | R | [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md) is asked for the terminal state cluster_robust_cr2 with a declaration that has focal estimands and a family other than ‘gaussian’ | The Python package gives E7307 for this state with any family |

## Reproducing a result in the other language

To reproduce an audit or a plan in the other language, give it the same
inputs: the same data, the formula as the same string, the same
declaration and the same arguments. These include the family, the
coding, the outcome access with its reason and the privacy mode. The
data travel best as a CSV file that
[`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
reads with the declaration. An empty field is a missing value unless the
declaration says otherwise, and pandas’ `DataFrame.to_csv()` writes a
missing value as an empty field. R’s
[`write.csv()`](https://rdrr.io/r/utils/write.table.html) writes it as
‘NA’, which is a missing value only when the table block of the
declaration lists it among its missing values. Otherwise, a numeric
column that holds ‘NA’ becomes a column of strings, or gives E5006 where
the table block types it as a number. Writing the file with
`write.csv(x, path, row.names = FALSE, na = "")` avoids this. Since
[`write.csv()`](https://rdrr.io/r/utils/write.table.html) writes numbers
to 15 significant digits, the audit in each language should read the
file, not the data frame that it was written from.

Two further inputs fix what would otherwise change from run to run. A
commitment key passed as `key` gives the same keyed commitments in both
packages, and the internal sidecar of a run keeps the key it used. The
environment variable MIXEDCHECK_TIME, set to a whole number of seconds
since 1970-01-01T00:00:00Z, fixes every time that the run records.

[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
read the documents of either package, and a results document validates
in the other language with its sidecar, data and declaration. The
declaration hash, the IR hashes and the design-plan hash are the same in
both languages, and a difference in any of them points to a difference
in the inputs. The two results documents should agree member by member
apart from `created`, `software` and the package version, and apart from
the differences in real-valued statistics and near_threshold findings
that the rules above allow. Row numbers from
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
need one added or subtracted, while positions inside documents carry
over unchanged.
