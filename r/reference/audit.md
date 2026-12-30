# Audit the design of a mixed-effects model

Runs the checks of the registry on the design of a model before it is
fitted and returns a results object. The checks of tier T0 read the
table and the design sample and never the outcome. The checks of tier T1
read the outcome marginally or by grouping factor and run only when
`outcome_access` asks for them with a reason. The exploratory check of
tier T2 relates the outcome to the predictors by linear programs, which
the suggested package lpSolve solves, so that it is not available
without lpSolve. The access log of the results document records every
access to the outcome with a keyed commitment to the column read.

## Usage

``` r
audit(
  data,
  formula,
  declaration = NULL,
  family = NULL,
  coding = NULL,
  weights = NULL,
  sample_columns = NULL,
  outcome_access = "T0",
  reason = NULL,
  exploratory = FALSE,
  outcome_seen = NULL,
  privacy = "shareable",
  key = NULL,
  plan = NULL
)
```

## Arguments

- data:

  A data frame, whose columns hold numbers (double or integer), strings
  (character, or a factor, whose labels are used and whose level order
  and contrasts are ignored, as `coding` in
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  explains) or logical values, with `NA` for a missing value, or the
  path of a CSV file, which
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  reads with the declaration. R's
  [`write.csv()`](https://rdrr.io/r/utils/write.table.html) writes a
  missing value as 'NA' unless told otherwise, and without a table block
  the reader takes 'NA' as text. A numeric column with a missing value
  then becomes a column of strings and enters the model as a categorical
  predictor. Write such files with
  `write.csv(x, path, row.names = FALSE, na = "")`, or list 'NA' among
  the `missingValues` of the declaration's table block.

- formula:

  The formula, as a character string, such as
  `"rt ~ cond + (1 + cond | subject)"`.

- declaration:

  `NULL`, or a declaration as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  accepts it: the path of a JSON or YAML file or a named list.

- family:

  `NULL`, or the name of the family of the model that will be fitted:
  'gaussian', 'binomial', 'poisson', 'negative_binomial', 'beta',
  'gamma', 'inverse_gaussian' or 'cumulative'. `NULL` takes the family
  of `plan`, when there is one.

- coding, weights, sample_columns:

  The coding, weights and sample columns of the model, as
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  takes them.

- outcome_access:

  The highest tier of checks to run: 'T0', 'T1' or 'T2'.

- reason:

  The reason for reading the outcome, a text of 1 to 4000 characters
  without control characters, which the access log records as given. It
  is required at T1 and T2 and refused at T0.

- exploratory:

  Whether the run is exploratory, which T2 requires.

- outcome_seen:

  `NULL`, `TRUE` or `FALSE`: whether the outcome had been seen before
  the run, as for secondary data. `NULL` takes
  `/provenance/outcome_seen` of the declaration, when it has one, and a
  value that differs from it is refused.

- privacy:

  'shareable' or 'internal'. Only an explicit 'internal' skips the
  privacy filter.

- key:

  `NULL`, or the commitment key of the run as 64 lower-case hexadecimal
  digits. Without it, the run creates a key as
  [`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
  does, which on Windows needs the package openssl.

- plan:

  `NULL`, or the frozen plan that the run belongs to, as
  [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  accepts it. The run's declaration hash must equal the plan's. Its
  intermediate representation (IR), without the constant of each 'mean'
  centring, must be the IR of a rung, which the formula of that rung in
  [`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
  gives, and its family must be the plan's. For a plan with weights, the
  run also needs the argument `weights` set to the column that the text
  names, since no formula writes the weights. The run takes the coding
  of the ceiling of the plan, with any members that `coding` gives in
  place of the plan's own, so that its factors are frozen. Without
  `sample_columns`, it also takes the sample columns of the ceiling, so
  that its design sample is the plan's. The access log then records the
  plan and gives accesses at T1 and T2 the mode 'planned'.

## Value

A results object, a list of class 'mixedcheck_results' with the elements
`document`, the results document in the form that
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns in the data profile, and `sidecar`, the internal sidecar without
`results_hash`: its version, the commitment key of the run and the
pseudonyms. The document has the members `results_version`, `created`,
`stream`, `versions`, `software`, `privacy`, `inputs`, `access_log` and
`findings`, as the [results
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#results-document)
defines them. Each finding has the members `check`, `check_version`,
`tier`, `scope` and `status` and, when it is available, `message`,
`statistics` and `support`. Printing the results object shows the banner
of its privacy mode, for an internal document of a run at T1 or T2 with
a finding on the analysis sample the rows of the design sample and of
the analysis sample, and one line for each finding.
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
writes it and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
validates it.

## Details

The check of tier T2, outcome.separation, solves two linear programs
over every observation and, when it finds separation, two more for each
kept fixed-effects column. Limits on the size of these programs, which
grows with the observations and the kept columns, bound its time. Beyond
the parameter max_size of its registry entry, the check is not
available, and beyond max_bound_programs or max_bound_size, its finding
leaves out the bounds of the coefficients and the columns involved.

A run takes these 14 steps in order and stops at the first that fails:

1.  the arguments

2.  the declaration

3.  the data

4.  the columns that the declaration names

5.  the IR

6.  the columns that the outcome-blind checks may read

7.  the family class

8.  the design sample, with X and Z

9.  at T1 and T2, the analysis sample, with the response

10. the checks

11. the order of the findings

12. the privacy filter

13. the access log

14. the inputs of the document.

The data are converted as
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
converts them, after the missing values that the declaration's table
block lists are applied to a data frame. Every column of the data, the
outcome included, must hold numbers, strings or logical values, since
the whole table is converted before any check runs.

The family class decides which checks apply. 'gaussian' gives the class
'gaussian', 'binomial' the class 'binomial' when the response has a
trials column and 'bernoulli' otherwise, 'poisson' and
'negative_binomial' the class 'poisson', and 'beta', 'gamma',
'inverse_gaussian' and 'cumulative' the class 'other'. Without a family,
a run with a plan takes the family of the plan, and the class otherwise
follows the measurement level that the declaration gives the response:
'binary' gives 'bernoulli', 'binomial' gives 'binomial', 'count' gives
'poisson', 'ordinal' gives 'other', and any other level, or none, gives
'gaussian'.

The times of the run are UTC times truncated to whole seconds. When the
environment variable MIXEDCHECK_TIME is set to a whole number of seconds
since 1970-01-01T00:00:00Z, written as one or more of the ASCII digits 0
to 9 and nothing else, every time of the run is that time instead, so
that a run can be repeated byte for byte.

Shareable mode, the default, passes the findings through the privacy
filter of the [privacy
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md).
It writes as null, with the reason privacy_suppressed and the rule that
applied, the values that could disclose a person's data. These are
counts of persons below the minimum count of the registry, values of
findings with too few contributors or dominated by their largest
contributors, values that would give back a suppressed one by a sum,
difference or ratio, minima and maxima, and quantiles of too few values.
They also include any value from which a reader could infer a suppressed
value that depends on the outcome. The minimum count of registry 0.1.0
is 10, as `read_registry()$privacy$min_count` gives. A finding of an
outcome check whose decision rests on a suppressed count is suppressed
as a whole, messages are rendered from the written values and labels of
grouping factors are replaced by pseudonyms, which the sidecar maps back
to them. The names of columns and the levels of categorical predictors
are written as they are, so a column whose values name people should be
coded before the run. Internal mode writes every value, and its
documents must stay on the analyst's machine.

## Status of a finding

Each finding has the element `status`, whose fields each hold a `value`.
`availability` is 'available' when the check ran and 'not_available'
when it did not, with a `reason` such as 'package_missing',
'declaration_missing', 'too_large' or 'privacy_suppressed'. A finding
that is not available has no other field. `finding` is 'consistent' when
the check found no departure, 'detectable_inconsequential' when it found
one below the threshold of consequence of its registry entry and
'consequential' when the departure reaches that threshold.
`assessability` is 'adequate' when the check can detect what it looks
for in this design, 'weak' when it can with reduced power and
'not_assessable' when it cannot. `threshold_proximity` is
'near_threshold' when a statistic lies within the registry's proximity
band of a threshold and 'clear' otherwise. `validation` is 'descriptive'
for every finding of registry 0.1.0, whose thresholds come from the
literature, from lme4 or from convention and have not been validated. A
rule that uses such a threshold grades a finding
'detectable_inconsequential' at most. A 'consequential' finding of this
release therefore rests on a rule without a threshold, which states an
exact fact of the design or of the data, such as 0 design degrees of
freedom. Printing a results object shows one line for each finding, with
its check, its scope and either its finding and message or the reason it
is not available, and `results$document$findings` holds every field.
[The checks of an
audit](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.html)
lists every check of the registry and explains what its findings mean.

## Errors

A run that cannot proceed gives an error of class `mixedcheck_error`,
whose element `issues` holds one issue, from the first step that fails:

- E7008 for a family that is not accepted.

- E7009 for an access at T1 or T2 without a valid reason or with a
  formula without a response, or at T2 without the exploratory mode.

- E1311 for a key of the wrong form, and E1312 when no key is supplied
  and none can be created, as on Windows without the package openssl.

- The error of
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  or
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md).

- E5012 for a value of a data frame that is not one of the declared
  categories of its field, whether or not the formula reads its column.

- E5011 for a column that the declaration names and the data lack, a
  field of its table block included.

- The error of
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md).

- E6069 for a predictor, grouping variable, offset, weights column,
  sample column, column of the observation key, column of a declared
  unit or assigned column that is the response, holds its trials or is
  declared an outcome or derived from one.

- E7007 for a design sample, or at T1 and T2 an analysis sample, without
  rows.

- The errors of
  [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
  for the values that the samples read.

Arguments of the wrong type, a reason at T0, an `outcome_seen` that
differs from the declaration, columns of other types, such as dates, and
an invalid MIXEDCHECK_TIME give an ordinary error. A plan that is not
valid gives the error of
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md),
and a run that does not belong to its plan E7310.

## See also

Other results documents:
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md),
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)

## Examples

``` r
# Fixture Z08 of the pathology zoo: classes randomised within schools,
# with a formula that leaves out the class (pathology_zoo()).
fixture <- pathology_zoo("Z08")
key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- audit(fixture$data, fixture$formula, fixture$declaration, key = key)
results
#> Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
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
#> sample.raw_vs_analysis: consistent. Every row of the table is complete in the columns that the model reads, apart from the outcome and any trials column, which this check does not read.
#> structure.cluster_sizes (factor 'school'): consistent. The privacy rules do not allow the level sizes of 'school' to be shown in full.
#> structure.within_between (factor 'school', term 'arm'): consistent. As inferred from the data, 'arm' is within with respect to 'school': it varies within 4 of its 4 levels with two or more rows.

# Internal mode writes every value.
audit(fixture$data, fixture$formula, fixture$declaration, privacy = "internal", key = key)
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

# A family that audit() does not accept.
problem <- tryCatch(audit(fixture$data, "y ~ arm", family = "logit", privacy = "internal"),
                    mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The family 'logit' is not one of 'gaussian', 'binomial', 'poisson', 'negative_binomial', 'beta', 'gamma', 'inverse_gaussian' or 'cumulative'."

# Fixture Z24: a binary accuracy that one condition separates. A run at T2
# relates the outcome to the predictors, so it needs a reason and the
# exploratory mode, and its check outcome.separation needs the suggested
# package lpSolve. The shareable default withholds that finding as a
# whole, and internal mode shows it.
if (requireNamespace("lpSolve", quietly = TRUE)) {
  fixture <- pathology_zoo("Z24")
  audit(fixture$data, fixture$formula, fixture$declaration,
        outcome_access = "T2", exploratory = TRUE,
        reason = "Check whether a condition predicts the accuracy perfectly.",
        privacy = "internal", key = key)
}
#> INTERNAL: this report holds values that the privacy filter has not checked, such as small counts and labels. Do not share it.
#> Rows of the design sample: 180. Rows of the analysis sample, without those that lack an outcome or any trials: 180.
#> assignment.constant_within_unit: not available (declaration_missing: /assignment).
#> assignment.design_df: not available (declaration_missing: /assignment).
#> assignment.unit_in_random_part: not available (declaration_missing: /assignment).
#> design.rank_deficiency: consistent. The fixed-effects columns are linearly independent (3 in all).
#> identifiability.df_budget (factor 'item'): consistent. 'item' has 15 levels and 12 degrees of freedom between levels after the fixed effects.
#> identifiability.df_budget (factor 'subject'): consistent. 'subject' has 12 levels and 11 degrees of freedom between levels after the fixed effects.
#> identifiability.gram_rank: consistent. The covariance parameters have linearly independent bases on the latent scale (2 in all), which is necessary for identification in this family but does not establish it.
#> identifiability.levels_vs_dimension (factor 'item', term '1 | item'): consistent. In 15 of the 15 levels of 'item', all columns of '1 | item' vary, and the term has 1 random effect for each level.
#> identifiability.levels_vs_dimension (factor 'subject', term '1 | subject'): consistent. In 12 of the 12 levels of 'subject', all columns of '1 | subject' vary, and the term has 1 random effect for each level.
#> identifiability.residual_confounding (factor 'item', term '1 | item'): consistent. Combinations of a level of 'item' and a cell of '1 | item' that have two or more rows: 15 of 15.
#> identifiability.residual_confounding (factor 'subject', term '1 | subject'): consistent. Combinations of a level of 'subject' and a cell of '1 | subject' that have two or more rows: 12 of 12.
#> keys.duplicates: consistent. Every row has its own value of the observation key 'subject' and 'item'.
#> labels.unicode_forms (column 'cond'): consistent. No two labels in 'cond' differ only in their Unicode form.
#> labels.unicode_forms (column 'item'): consistent. No two labels in 'item' differ only in their Unicode form.
#> labels.unicode_forms (column 'subject'): consistent. No two labels in 'subject' differ only in their Unicode form.
#> outcome.constant_clusters (factor 'item'): detectable inconsequential. The outcome is constant within 5 of the 15 levels of 'item' with two or more rows (33%). For a binary outcome, this can push the standard deviation of the random intercept towards very large values, and by-'item' slopes rest on the other levels.
#> outcome.constant_clusters (factor 'subject'): consistent. The outcome varies within every level of 'subject' that has two or more rows.
#> outcome.minority_events (factor 'item'): consistent. The outcome has 156 events and 24 non-events, or 8.0 minority events per fixed-effects column. One of the two classes is absent in 5 of the 15 levels of 'item', counting the levels with one row, and the median level has 2 minority events.
#> outcome.minority_events (factor 'subject'): consistent. The outcome has 156 events and 24 non-events, or 8.0 minority events per fixed-effects column. One of the two classes is absent in 0 of the 12 levels of 'subject', counting the levels with one row, and the median level has 2 minority events.
#> outcome.separation: consequential. The fixed effects separate the events from the non-events quasi-completely, in a direction that involves at least 'cond[C]', so maximum-likelihood estimates diverge and Wald statistics are unreliable.
#> sample.raw_vs_analysis: consistent. Every row of the table is complete in the columns that the model reads, apart from the outcome and any trials column, which this check does not read (180 in all).
#> structure.aliased_factors (first 'item', second 'subject'): consistent. 'item' and 'subject' divide the design sample into different groups, and neither is nested in the other.
#> structure.cluster_sizes (factor 'item'): consistent. 'item' has 15 levels with 180 rows. Level sizes range from 12 to 12, with quartiles 12 and 12 and median 12. Levels with one row, which are kept: 0.
#> structure.cluster_sizes (factor 'subject'): consistent. 'subject' has 12 levels with 180 rows. Level sizes range from 15 to 15, with quartiles 15 and 15 and median 15. Levels with one row, which are kept: 0.
#> structure.connectivity (first 'item', second 'subject'): consistent. The crossed levels of 'item' and 'subject' are connected: rows link each of them to every other.
#> structure.label_incidence (first 'item', second 'subject'): consistent. In the design sample, 'item' has 15 labels and 'subject' has 12 labels, which occur in 180 combinations. Relation from the labels: crossed.
#> structure.within_between (factor 'item', term 'cond'): consistent. As inferred from the data, 'cond' is between with respect to 'item': it varies within 0 of its 15 levels with two or more rows.
#> structure.within_between (factor 'subject', term 'cond'): consistent. As inferred from the data, 'cond' is within with respect to 'subject': it varies within 12 of its 12 levels with two or more rows.
```
