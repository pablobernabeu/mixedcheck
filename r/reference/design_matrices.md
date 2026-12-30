# Build the design matrices of an IR

Builds, for the data, the design and analysis samples of an intermediate
representation (IR) that
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
returned and the matrices and vectors of the model: the fixed-effects
matrix X, with the columns that the sequential rule drops named
separately, the random-effects matrix Z and the response, trials, offset
and weight vectors. Unlike
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
`design_matrices()` and
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
keep no record of reading the outcome. The analysis sample depends on
which values of the response are missing, and `design_matrices()` also
returns the response and trials vectors. While the outcome must stay
unread, as before a study is registered, call them on data whose
response column, and trials column if any, holds only `NA` of the
column's type, such as `NA_real_` for numbers. The analysis sample is
then empty, and the design sample, which depends on neither column, is
unchanged.

## Usage

``` r
design_matrices(ir, data)
```

## Arguments

- ir:

  An IR, as
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  returns it with the data. Its version and structure are checked, and a
  mean centring rule must hold its constant.

- data:

  A data frame with the columns that the IR reads, under the rules of
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md).

## Value

A list with these elements:

- `design_sample` and `analysis_sample`: the rows of `data` in each
  sample, as integer row numbers counted from 1 (from 0 in the Python
  package).

- `x`: a double matrix with one row for each row of the design sample
  and one column for each column of the fixed part, named as in the IR.

- `x_columns`: the names of the columns of `x`, in order.

- `x_dropped`: the names of the columns of `x` that the sequential rule
  drops, in column order.

- `z`: a sparse
  [Matrix::dgCMatrix](https://rdrr.io/pkg/Matrix/man/dgCMatrix-class.html)
  with one row for each row of the design sample and the columns
  described by `z_columns`.

- `z_columns`: a data frame with one row for each column of `z` and the
  columns `term`, the position of its random term in `ir$random`,
  counted from 1 (from 0 in Python), `level`, the label of its level,
  which for several grouping variables joins their labels by ':', with
  each backslash and ':' in a label preceded by a backslash, and
  `column`, the name of the column of the random term.

- `response` and `trials`: double vectors with one value for each row of
  the analysis sample, or `NULL`. The response is the response itself,
  its natural logarithm for the transform 'log', 1 and 0 for `TRUE` and
  `FALSE`, or, with a declared event level, 1 where the value equals the
  event level and 0 otherwise. A response of strings without an event
  level has no response vector.

- `offset` and `weights`: double vectors with one value for each row of
  the design sample, or `NULL` when the IR has no offsets or weights.
  The offset is the sum of the offsets in IR order, with the natural
  logarithm for the transform 'log'.

## Details

The design sample holds the rows in which no column that the IR reads is
missing, other than the response and the trials column, and no sample
column of the IR is missing. The analysis sample holds the rows of the
design sample in which the response is present and, with a trials
column, the trials are present and either above 0 or not finite.
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
gives the two samples alone. X and Z have one row for each row of the
design sample, in the order of the data. X has the fixed-part columns of
the IR, computed in double arithmetic in the order that the IR
specification fixes. The sequential rule drops each column whose values
are all 0, or whose residual after projection onto the columns kept
before it is at most 1e-7 times its norm, once the column is divided by
its largest absolute value. Z has, for each random term in IR order, one
column for each level of its grouping factor in the design sample and
each column of the term, with the columns of one level together. It
stores one entry for each row and each column of the term, zero or not.

## Errors

A problem is signalled as an error of class `mixedcheck_error` with one
issue, from the first of these checks that fails:

- E6073 for NaN or an infinity in a numeric column that the IR reads in
  a row of the design sample, other than the response and the trials
  column, checked by column in code-point order.

- E6077 for the first column of X and then of Z with a value that is not
  finite, such as a product beyond the largest double.

- E6071 for the logarithm of a value that is not positive in an offset,
  in IR order.

- E6072 for a weight that is not positive.

- E6073 for NaN or an infinity in the response and then the trials
  column in a row of the analysis sample.

- E6078 for events or trials of a response with a trials column that are
  not integers with 0 \<= events \<= trials.

- E6071 for the logarithm of a value that is not positive in a response
  written with log().

An IR that is not valid gives the codes of the schema area. Data that do
not hold the columns or levels of the IR, and an IR whose columns or
reference levels name a level that is not among the levels of their
predictor, give an ordinary error.

## See also

[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md),
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md).

## Examples

``` r
# Fixture Z19N of the pathology zoo (pathology_zoo()), in which 7 of the 60
# pupils have no baseline score and so lie outside the design sample.
fixture <- pathology_zoo("Z19N")
ir <- formula_ir(fixture$formula, fixture$declaration, fixture$data)
matrices <- design_matrices(ir, fixture$data)
head(matrices$x)
#>      (Intercept) group[2]  pre
#> [1,]           1        0 51.9
#> [2,]           1        0 48.6
#> [3,]           1        0 64.4
#> [4,]           1        0 52.0
#> [5,]           1        1 66.0
#> [6,]           1        1 63.4
matrices$z_columns
#>   term level      column
#> 1    1    S1 (Intercept)
#> 2    1    S2 (Intercept)
#> 3    1    S3 (Intercept)
#> 4    1    S4 (Intercept)
#> 5    1    S5 (Intercept)
#> 6    1    S6 (Intercept)
dim(matrices$z)
#> [1] 53  6
```
