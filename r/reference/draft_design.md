# Draft a design declaration from the data

Writes a declaration pre-filled from what the data and the formula show,
with every entry listed in `/provenance/inferred`, so that it is a
draft. Each entry counts as absent for every check until the analyst
accepts it by removing its pointer
([declarations.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md),
provenance). To accept every entry at once, delete the member
`inferred`, since an empty list is not valid (E1413). The draft is built
from the grouping columns of the formula and never from the outcome,
whose column it names from the formula alone. The function also builds
the IR of the formula from the data, so it stops on a predictor that
cannot be coded, such as a categorical predictor with fewer than two
levels (E6056), but no value of a predictor enters the draft.

## Usage

``` r
draft_design(data, formula, coding = NULL)
```

## Arguments

- data:

  A data frame, whose columns hold numbers (double or integer), strings
  (character, or a factor, whose labels are used) or logical values,
  with `NA` for a missing value, or the path of a CSV file, which
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  reads without a declaration. Only an empty field of such a file is
  missing, so a file that R's
  [`write.csv()`](https://rdrr.io/r/utils/write.table.html) wrote with
  its default `na = "NA"` holds the label 'NA' where a value is missing.

- formula:

  The formula, as a character string, such as
  `"rt ~ cond + (1 + cond | subject)"`.

- coding:

  `NULL`, or the coding of the model, as
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  takes it.

## Value

The draft declaration, invisibly, as
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
returns it.

## Details

The draft holds a unit for each grouping column that is not a predictor,
in the order of the formula. A unit is nested, with id_scope 'global',
in another unit when each of its labels meets exactly one label of that
unit in the rows where both are present and the reverse does not hold.
When several units qualify, it is nested in the one with the most
labels. Labels reused within parents, as class labels 1, 2 and 3 in
every school, look like crossed units in the data, so the draft never
infers id_scope 'within_parent'. Nor does a grouping such as
`(1 | school/class)` decide it, since the formula writes crossed factors
in the same way. Two units neither of which is nested in the other,
directly or through other units, are crossed when a label of each meets
two or more labels of the other. The observation key is the first set of
grouping columns, by size and then in the order of the units, whose
values identify every row and are never missing. The response is
declared with the role outcome. Roles of units, assignments, measurement
levels and estimands cannot be read from the data and are left to the
analyst.

## Errors

The errors of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
for the data, the formula and the coding.

## See also

Other declarations:
[`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)

## Examples

``` r
fixture <- pathology_zoo("Z01")
draft <- draft_design(fixture$data, fixture$formula)
unlist(draft$provenance$inferred)
#> [1] "/units/0"     "/units/1"     "/crossings/0" "/variables/y"
```
