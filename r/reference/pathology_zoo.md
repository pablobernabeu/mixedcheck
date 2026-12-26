# The pathology zoo

The pathology zoo is a set of small simulated data sets, each with a
declaration, a preliminary formula and the findings that
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
is expected to give for it. Each fixture plants one problem of a study
design, such as class labels that recur across schools or a
randomisation level left out of the formula, and has a matched negative,
a similar design without the problem. The expected findings are derived
from the design that generated the data, never from either package. The
R and Python packages install the same files, and
[fixtures/zoo/README.md](https://github.com/pablobernabeu/mixedcheck/blob/main/fixtures/zoo/README.md)
in the repository describes each fixture and the formats.

## Usage

``` r
pathology_zoo(fixture = NULL)
```

## Arguments

- fixture:

  `NULL`, to list the fixtures, or the identifier of one fixture or
  matched negative, such as 'Z01' or 'Z01N'.

## Value

Without an argument, a data frame with one row for each fixture and
matched negative, in the order of their identifiers, and these columns:

- `id`, `name`, `title`:

  Character.

- `role`:

  'fixture' or 'negative'.

- `matched`:

  The identifier of the matched negative of a fixture, or of the fixture
  of a negative.

- `tier`:

  The outcome access of its run, 'T0', 'T1' or 'T2'.

- `rows`:

  The number of rows of its data, an integer.

- `domain`:

  Character, such as 'education' or 'crossed'.

- `deferred`:

  A logical value, `TRUE` when the fixture records a declaration block
  of a later vocabulary that its planned check waits for. A negative
  takes the value of its fixture.

With an identifier, a named list with the elements `id`, `name`,
`title`, `role`, `matched` and `tier` as in the listing, and these:

- `data`:

  The data read by
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  with the declaration, a data frame with the attribute `types`.

- `data_file`:

  The path of the installed data file that `data` was read from.

- `declaration`:

  The declaration, as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  returns it.

- `formula`:

  The formula, as a character string.

- `arguments`:

  The further arguments of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  that the run of the fixture sets, as a named list with
  `outcome_access` and, at the tiers T1 and T2, `reason` and
  `exploratory`.

- `expected`:

  The expected findings of the fixture, as
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  returns them in the data profile.

## Details

Called without an argument, `pathology_zoo()` lists the fixtures. Called
with an identifier, it returns one fixture, ready to be audited.

Before a file is read, its SHA-256 digest is compared with the
MANIFEST.json installed with the package, as for the registry.

## Errors

An argument that is neither `NULL` nor one string, an identifier that
names no fixture and an installed file that is missing or differs from
MANIFEST.json give ordinary errors. A table or declaration that does not
read gives the error of class `mixedcheck_error` of
[`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
or
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md),
which only a damaged installation can cause.

## See also

[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
which a fixture is made for.

## Examples

``` r
zoo <- pathology_zoo()
zoo[, c("id", "title", "tier")]
#>      id                                                     title tier
#> 1   Z01                        Reused class labels across schools   T0
#> 2  Z01N                        Class labels unique across schools   T0
#> 3   Z02                              Pupil mobility between waves   T0
#> 4  Z02N                           No pupil mobility between waves   T0
#> 5   Z03                             Teachers crossed with schools   T0
#> 6  Z03N   Teachers crossed with schools, with constant attributes   T0
#> 7   Z04                                      One class per school   T0
#> 8  Z04N                                 Classes nested in schools   T0
#> 9   Z05         Between-subject predictor with a by-subject slope   T0
#> 10 Z05N          Within-subject predictor with a by-subject slope   T0
#> 11  Z06          Fewer levels than the dimension of a random term   T0
#> 12 Z06N           More levels than the dimension of a random term   T0
#> 13  Z07                Latin square with one observation per cell   T0
#> 14 Z07N               Latin square with two observations per cell   T0
#> 15  Z08                         Classes randomised within schools   T0
#> 16 Z08N                              Randomisation level modelled   T0
#> 17  Z09                    Treatment mixed within a declared unit   T0
#> 18  Z10                                    Partially nested trial   T0
#> 19 Z10N                                        Fully nested trial   T0
#> 20  Z11                                  Families with singletons   T0
#> 21 Z11N                          Families of two to four children   T0
#> 22  Z12            Distinguishable dyads with negative dependence   T1
#> 23 Z12N            Distinguishable dyads with positive dependence   T1
#> 24  Z13                               Disconnected crossed design   T0
#> 25 Z13N                     Crossed design linked by two subjects   T0
#> 26  Z14           Rank-deficient fixed effects from an empty cell   T0
#> 27 Z14N                    Every cell of the interaction has rows   T0
#> 28  Z15              Reference level emptied by listwise deletion   T0
#> 29 Z15N                           Adherence missing at every dose   T0
#> 30  Z16                  Average-referenced EEG with channel rows   T1
#> 31 Z16N                         EEG referenced to linked mastoids   T1
#> 32  Z17                       Duplicate keys from a double import   T0
#> 33 Z17N               Identical trial rows without a declared key   T0
#> 34  Z18            Composite identifiers that collide when joined   T0
#> 35 Z18N                 Composite identifiers that cannot collide   T0
#> 36  Z19                        Sentinel codes and labelled values   T0
#> 37 Z19N                     True missing values without sentinels   T0
#> 38  Z20           Unicode and white-space variants of identifiers   T0
#> 39 Z20N                           Identifiers in one Unicode form   T0
#> 40  Z21                                              Few clusters   T0
#> 41 Z21N                                             Many clusters   T0
#> 42  Z22                                Omitted intermediate level   T0
#> 43 Z22N                               Intermediate level modelled   T0
#> 44  Z23                    Post-assignment covariate adjusted for   T0
#> 45 Z23N                                   Baseline covariate only   T0
#> 46  Z24                             Separation in binary accuracy   T2
#> 47 Z24N                Binary accuracy below 1 in every condition   T2
#> 48  Z25   Irregular timestamps across midnight and a clock change   T0
#> 49 Z25N                   Timestamps in UTC across a clock change   T0
#> 50  Z26 Lagged outcome with person-mean centring and short series   T2
#> 51 Z26N  Lagged outcome with person-mean centring and long series   T2
#> 52  Z27                                  Informative cluster size   T1
#> 53 Z27N                                Uninformative cluster size   T1
#> 54  Z28                           Ceiling effects in child scores   T1
#> 55 Z28N                            Child scores below the ceiling   T1
#> 56  Z29                       Slope of a covariate in millimetres   T0
#> 57 Z29N                            Slope of a covariate in metres   T0
#> 58  Z30                     Multisite trial with single-arm sites   T0
#> 59 Z30N              Multisite trial with both arms at every site   T0
#> 60  Z31                      Teacher labels reused in each school   T0

# Audit one fixture in internal mode with a fixed commitment key.
fixture <- pathology_zoo("Z08")
key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- do.call(audit, c(list(fixture$data, fixture$formula, fixture$declaration),
                            fixture$arguments, list(privacy = "internal", key = key)))
results
#> INTERNAL: this report holds values that the privacy filter has not checked, such as small counts and labels. Do not share it.
#> assignment.constant_within_unit (column 'arm', unit 'class'): consistent. 'arm' is constant within every level of 'class' (24 in all), the unit to which it was assigned between units, a level that is declared.
#> assignment.design_df (column 'arm', unit 'class'): detectable inconsequential. The assignment of 'arm' was blocked by 'school', whose levels the fixed part does not separate, for example because it leaves them out or reads their labels as numbers. 'class', to which 'arm' was assigned at a level between units that is declared, leaves 22 degrees of freedom between its 24 levels after the fixed effects.
#> assignment.unit_in_random_part (column 'arm', unit 'class'): consequential. 'arm' was randomised by 'class', at a level between units that is declared, but no random term on a grouping factor that matches the 24 levels of 'class' has an intercept or equivalent columns. Grouping factors at higher levels, which do not account for the dependence between rows of one 'class': 'school'. Add a random intercept for 'class', analyse 'class' means or use cluster-robust inference at that level.
#> design.rank_deficiency: consistent. The fixed-effects columns are linearly independent (2 in all).
#> identifiability.df_budget (factor 'school'): consistent. 'school' has 4 levels and 3 degrees of freedom between levels after the fixed effects.
#> identifiability.gram_rank: consistent. The design identifies every covariance parameter, the residual variance included (2 in all).
#> identifiability.levels_vs_dimension (factor 'school', term '1 | school'): consistent. In 4 of the 4 levels of 'school', all columns of '1 | school' vary, and the term has 1 random effect for each level.
#> identifiability.residual_confounding (factor 'school', term '1 | school'): consistent. Combinations of a level of 'school' and a cell of '1 | school' that have two or more rows: 4 of 4.
#> keys.duplicates: consistent. Every row has its own value of the observation key 'pupil'.
#> labels.unicode_forms (column 'arm'): consistent. No two labels in 'arm' differ only in their Unicode form.
#> labels.unicode_forms (column 'pupil'): consistent. No two labels in 'pupil' differ only in their Unicode form.
#> labels.unicode_forms (column 'school'): consistent. No two labels in 'school' differ only in their Unicode form.
#> sample.raw_vs_analysis: consistent. Every row of the table is complete in the columns that the model reads, apart from the outcome and any trials column, which this check does not read (240 in all).
#> structure.cluster_sizes (factor 'school'): consistent. 'school' has 4 levels with 240 rows. Level sizes range from 60 to 60, with quartiles 60 and 60 and median 60. Levels with one row, which are kept: 0.
#> structure.within_between (factor 'school', term 'arm'): consistent. As inferred from the data, 'arm' is within with respect to 'school': it varies within 4 of its 4 levels with two or more rows.
```
