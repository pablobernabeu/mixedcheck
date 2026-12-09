# Build the canonical IR of a model

Parses an lme4-style formula with the in-house parser of mixedcheck and
builds the canonical intermediate representation (IR) of the model,
which both packages compute identically: the response, the coding of
every predictor, the terms and columns of the fixed part, the random
terms with their grouping factors and columns, the offsets, the weights
and the further sample columns.
[`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
of the IR in the hashable profile gives its IR hash.

## Usage

``` r
formula_ir(
  formula,
  declaration = NULL,
  data = NULL,
  coding = NULL,
  weights = NULL,
  sample_columns = NULL
)
```

## Arguments

- formula:

  The formula, as a character string of at most 10,000 characters, such
  as `"rt ~ cond + (1 + cond | subject)"`.

- declaration:

  `NULL`, the path of a declaration file in JSON or YAML, or a
  declaration in memory as a named list, as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  accepts it. The declaration is validated first. The builder reads its
  table block, for the types and categories of columns, and the
  `variables` entry of the response, for its event level, trials and
  exposure. It also reads the units, roles and `disclosure_unit`, for
  the columns that identify persons, which cannot be predictors.

- data:

  `NULL`, or a data frame, such as
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  returns. Its columns are numbers (double or integer), strings
  (character, or a factor, whose labels are used and whose level order
  and contrasts are ignored) or logical values. Only `NA` is a missing
  value, and `NaN`, `Inf` and `-Inf` are values, so strings such as `""`
  or 'NA' that a declaration lists as missing values must be `NA`, as
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  returns them. Column names are compared after Unicode normalisation to
  form C (NFC) and must differ after it. A column that the table block
  declares must hold values of its type, unless all its values are
  missing. Without data, the columns are the fields of the table block.

- coding:

  `NULL`, or a named list with one entry for each predictor whose coding
  departs from the defaults, keyed by column name. For a categorical
  predictor, an entry is a named list with any of the members `contrast`
  ('treatment', 'sum' or 'simple'), `reference` (a level, as a string, a
  whole number or a logical value) and `frozen` (`TRUE` or `FALSE`). For
  a numeric predictor, it has any of the members `centring` ('none',
  'mean' or 'value'), `significant_digits` (1 to 15, with 'mean', by
  default 6) and `value` (a decimal string, with 'value'). Without an
  entry, a categorical predictor has treatment contrasts against its
  first level and is not frozen, and a numeric predictor is not centred.
  The levels are the declared categories in their declared order,
  `FALSE` and `TRUE` for logical values, and otherwise the distinct
  values in code-point order, in which upper-case letters come before
  lower-case ones. The level order of a factor, its
  [`contrasts()`](https://rdrr.io/r/stats/contrasts.html) and the
  ordering of an ordered factor are ignored, so a reference level is set
  here, as in `coding = list(cond = list(reference = "incongruent"))`.

- weights:

  `NULL`, or the name of a column of precision weights.

- sample_columns:

  `NULL`, or a character vector of further columns whose missing values
  remove rows from the design sample. Columns that the IR reads already,
  such as the response, are left out.

## Value

The IR as a named list in the form that
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns: objects as named lists, arrays as unnamed lists, strings marked
UTF-8, numbers as doubles and booleans as logical values. Its members
are `ir_version`, `response` (absent for a one-sided formula),
`predictors`, `fixed`, `random`, `offsets`, `weights` (when named) and
`sample_columns` (when any remain), as the IR specification describes.
Term indices count from 0 in the IR, in both packages.

## Details

The formula grammar is that of lme4 with the differences that the [IR
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md#differences-from-r-and-lme4)
of mixedcheck lists. Functions other than log() and offset() are not
evaluated, and log() is allowed only around the response or the column
of an offset (E6020), so a transformed predictor, such as scale(x) or
factor(g), must be added to the data as a column of its own (E6017).
Terms are expanded and ordered as R orders them. Levels come from the
declared categories, in their declared order, or from all rows of the
data, in code-point order after NFC normalisation, and never from a
sample. The first level is the reference unless the coding argument
names another. Each categorical variable is coded by its contrast or by
indicators in each term, as in R, unless the coding argument freezes it.

## Errors

A problem with the formula or its context is signalled as an error of
class `mixedcheck_error`, whose element `issues` holds one issue of the
formula area: a list with the `code` of the shared error catalogue, the
rendered `message` and, when the code has a location, the byte `offset`
into the UTF-8 encoding of the formula, counted from 0. A declaration
that is not valid gives the error of
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md).
A string that cannot be read as UTF-8 gives a code of the JSON writer at
its JSON Pointer, such as `/formula` or `/data/<column>/<row>`: E1204
for an unmarked string outside ASCII in a session that is not UTF-8,
E1201 for a string marked UTF-8 that is not valid UTF-8 and E1205 for a
string marked 'bytes'. Python reports E1206 for a string with a
surrogate code point at the same pointers. Arguments of the wrong type
and data whose columns cannot be read give an ordinary error.

## See also

[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md),
which builds the design matrices of an IR.

## Examples

``` r
# Fixture Z19N of the pathology zoo (pathology_zoo()): pupils in schools,
# with a treatment group and a baseline score that 7 pupils lack.
fixture <- pathology_zoo("Z19N")
fixture$formula
#> [1] "y ~ group + pre + (1 | school)"

# The IR before the data are seen, from the declaration alone.
ir <- formula_ir(fixture$formula, fixture$declaration,
                 coding = list(group = list(contrast = "simple")))
canonical_hash(ir, "hashable")
#> [1] "sha256:b61c758f1d66d60bd0bbe361411cd6bad4ee4d2828dbbf99771ae179e684dc89"
vapply(ir$fixed$columns, function(column) column$name, "")
#> [1] "(Intercept)" "group[2]"    "pre"        

# A mean centring takes its constant from the data.
ir <- formula_ir(fixture$formula, fixture$declaration, fixture$data,
                 coding = list(pre = list(centring = "mean")))
ir$predictors$pre$centring
#> $rule
#> [1] "mean"
#> 
#> $sample
#> [1] "design"
#> 
#> $constant
#> $constant$significant_digits
#> [1] 6
#> 
#> $constant$value
#> [1] "49.9962"
#> 
#> 

# log() is allowed only around the response or the column of an offset.
problem <- tryCatch(formula_ir("y ~ group + log(pre) + (1 | school)", fixture$declaration),
                    mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The call log() at byte 12 is allowed only around the response or around the column of an offset."
```
