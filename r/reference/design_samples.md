# The design and analysis samples of an IR

Determines, for the data, the design and analysis samples of an
intermediate representation (IR) that
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
returned, without building the design matrices. The samples are
determined before X, Z and the vectors, so this function reports them
even when
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
would signal E6071, E6072, E6073 or E6077 for the values of the rows.
Unlike
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
`design_samples()` and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
keep no record of reading the outcome. The analysis sample depends on
which values of the response are missing, and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
also returns the response and trials vectors. While the outcome must
stay unread, as before a study is registered, call them on data whose
response column, and trials column if any, holds only `NA` of the
column's type, such as `NA_real_` for numbers. The analysis sample is
then empty, and the design sample, which depends on neither column, is
unchanged.

## Usage

``` r
design_samples(ir, data)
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

A list with the elements `design_sample` and `analysis_sample`: the rows
of `data` in each sample, as integer row numbers counted from 1 (from 0
in the Python package).

## Details

The design sample holds the rows in which no column that the IR reads is
missing, other than the response and the trials column, and no sample
column of the IR is missing. The analysis sample holds the rows of the
design sample in which the response is present and, with a trials
column, the trials are present and either above 0 or not finite.

## Errors

An IR that is not valid gives the codes of the schema area. Data that do
not hold the columns or levels of the IR give an ordinary error.

## See also

[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md),
which also builds the matrices.

## Examples

``` r
# Fixture Z19N of the pathology zoo (pathology_zoo()), in which 7 of the 60
# pupils have no baseline score.
fixture <- pathology_zoo("Z19N")
ir <- formula_ir(fixture$formula, fixture$declaration, fixture$data)
samples <- design_samples(ir, fixture$data)
lengths(samples)
#>   design_sample analysis_sample 
#>              53              53 
fixture$data$pupil[-samples$design_sample]
#> [1] "P02" "P09" "P13" "P18" "P24" "P37" "P46"

# A pupil without an outcome stays in the design sample and leaves the
# analysis sample.
data <- fixture$data
data$y[1] <- NA
lengths(design_samples(ir, data))
#>   design_sample analysis_sample 
#>              53              52 
```
