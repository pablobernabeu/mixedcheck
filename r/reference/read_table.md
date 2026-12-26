# Read a data table with the strict reader

Reads a CSV file by the rules of the table specification of mixedcheck
and returns its columns. The text must be UTF-8 without a byte-order
mark, with fields separated by ',' and records by LF, CR LF or CR alone,
and quoted fields as RFC 4180 writes them. Nothing is trimmed. The first
record is the header, whose column names must be valid and distinct
after Unicode normalisation to form C (NFC), and every later record must
have as many fields.

## Usage

``` r
read_table(file, declaration = NULL)
```

## Arguments

- file:

  The path of the CSV file, as a character string.

- declaration:

  `NULL`, the path of a declaration file in JSON or YAML, or a
  declaration in memory as a named list, as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  accepts it. The declaration is validated first, and an invalid one
  gives the validator's error. Its table block, if it has one, applies
  to the table.

## Value

A data frame with one column for each column of the file, in the order
of the header and under the names that the header writes, without
normalisation and unchanged, as `check.names = FALSE` leaves them, and
one row for each record after the header, in the order of the file.
Columns of type string, date and datetime and fields without a type are
character vectors, with strings marked UTF-8 and returned as written.
Columns of type integer and number are double vectors and columns of
type boolean are logical vectors. A missing value is `NA` of the
column's type, where the Python package returns `None`, and the values
'NaN', 'INF' and '-INF' of a number column, in any mix of upper and
lower case, are `NaN`, `Inf` and `-Inf`, which stay distinct from `NA`.
The attribute `types` is a character vector of the column types, named
by column: the declared type, 'string' for a field without a type or the
type inferred.

## Details

With a declaration that has a table block, the header must name the
fields of the block in number and order, compared after NFC
normalisation. A value is missing when, after NFC normalisation, it
equals one of the missing values of its field. These are the field's
`missingValues` when it lists them, otherwise those of the table block
when it lists them, and otherwise the empty string. Every other value
must have the lexical form of its field's type and be one of its
categories, and after the last record the primary key and each unique
key of the block are checked. A field without a type is read as text.
Without a table block, every column has the missing value `""` and the
type number, boolean or string, inferred from its values in that order.
Labels that look like numbers thus become numbers, so that '3.1' and
'3.10' are one label, which a warning says. R's
[`write.csv()`](https://rdrr.io/r/utils/write.table.html) writes a
missing value as 'NA' unless told otherwise, and without a table block
the reader takes 'NA' as text. A numeric column with a missing value
then becomes a column of strings and enters a model as a categorical
predictor. Write such files with
`write.csv(x, path, row.names = FALSE, na = "")`, or list 'NA' among the
`missingValues` of the declaration's table block.

## Errors

A problem is signalled as an error of class `mixedcheck_error`, whose
element `issues` holds one issue: a list with the `code` of the shared
error catalogue, the rendered `message` and, when the code has a
location, the byte `offset` into the file at which the problem lies.
Offsets count from 0 in both packages, whereas R numbers rows and
columns from 1. A declaration that is not valid gives the error of
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
instead, with every problem found. A `file` argument that is not one
path gives an ordinary error.

## Examples

``` r
# The data file of fixture Z19N of the pathology zoo (pathology_zoo()), as
# installed with the package, in which 7 pupils have no baseline score.
fixture <- pathology_zoo("Z19N")
path <- fixture$data_file
table <- read_table(path)
head(table)
#>   school pupil group  pre     y
#> 1     S1   P01     1 51.9  0.04
#> 2     S1   P02     1   NA -0.57
#> 3     S1   P03     1 48.6  0.54
#> 4     S1   P04     1 64.4 -0.06
#> 5     S1   P05     1 52.0 -0.45
#> 6     S1   P06     2 66.0 -0.87
attr(table, "types")
#>   school    pupil    group      pre        y 
#> "string" "string" "number" "number" "number" 

# The table block of the fixture's declaration types 'group' as an integer.
declaration <- fixture$declaration
attr(read_table(path, declaration), "types")
#>    school     pupil     group       pre         y 
#>  "string"  "string" "integer"  "number"  "number" 

# A value that does not have the lexical form of its field's type.
declaration$table$fields[[4]]$type <- "integer"
problem <- tryCatch(read_table(path, declaration), mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The value '51.9' of the column 'pre' at byte 34 cannot be read as an integer."
```
