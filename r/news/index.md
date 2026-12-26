# Changelog

## mixedcheck (development version)

The corrections below can change a plan or an audit made with version
0.1.1. Make it again if one of them applies to its formula, declaration
or data.

### Planning before the outcome

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  keeps the random slope of a predictor that lies far from 0 in its raw
  units, such as a calendar year or a time stamp. The check
  identifiability.gram_rank judged its variance from the raw values, so
  that `score ~ year + (1 | school)` had a plan without the slope of
  `year` by `school`, and a declaration with `year` as the focal effect
  gave E7311. The correlated slope now has the verdict of the centred
  predictor. A rung without correlations can still be missing when the
  mean of the predictor is some 100,000 standard deviations from 0, as
  for times of one day in seconds since 1970, so centre such a
  predictor.

- A predictor that varies within every subject, but in one row in a
  hundred or fewer, such as a rare target, counts as varying within
  them. It counted as constant, so that the plan had no random slope of
  it and
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  called it a predictor between subjects.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  refuses with E7320 a fixed part whose factors need indicators, such as
  `freq/prime`, `freq + freq:prime` or `0 + cond`. The plan codes every
  factor by its contrasts, which cannot stand in for the cell means of
  such a formula, so version 0.1.1 bound a model without the effect of
  `prime` at the first level of `freq`, or with a condition mean fixed
  at 0, and gave no warning. Write `freq * prime` and `cond`, which have
  the same fitted values.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  refuses with E7322 a plan for a focal effect that the other fixed
  effects determine, as `school` determines an arm given to whole
  schools in `score ~ arm + school`, whatever the order of the formula,
  and warns of any fixed-effects column that the engines leave out
  because it is 0 or depends on earlier ones. Version 0.1.1 wrote such
  plans without a message.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  writes no available lme4 rung for a plan whose response has trials and
  whose family is not ‘binomial’. Version 0.1.1 bound such a Gaussian
  plan to `lmer(cbind(y, n - y) ~ ...)`, which lme4 refuses.

- A focal estimand of another declared outcome no longer protects a
  random effect of the plan. When every focal estimand concerns another
  outcome, the plan is exploratory and a warning says so.

- The random slopes that the formula writes no longer reach the plan
  through the variables that they alone hold. Version 0.1.1 dropped rows
  in which such a variable was missing, and could refuse a coding
  argument.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  no longer lets a declared unit of observation excuse the plan from a
  random intercept of the unit that was randomised when some members of
  the unit have several rows. A plan for `rt ~ cond + (1 | item)` whose
  declaration gave the subject as the unit of observation left the
  subjects out without a word. It now gives E7316, and both
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  warn of such a unit.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  warns when the data contradict the declared level of an assignment. A
  plan that follows a wrong level ‘between_unit’ has no random slope of
  the predictor.
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  also warns of a level ‘within_unit’ whose column has one value for
  each member, which left the checks of the assignment out.

- The brms binding (R) and the MixedLM binding (Python) leave out the
  fixed-effects columns that depend on earlier ones, as a combination of
  levels without rows gives. brms’s default priors leave their
  coefficients undetermined and MixedLM stops at a singular matrix.

- No rung is available to brms for a plan with weights of the family
  ‘gaussian’, ‘gamma’ or ‘inverse_gaussian’. The encoding wrote
  `weights(w)`, which brms reads as w copies of each row, while a plan
  specifies precision weights, as lme4 takes them. The standard errors
  of such a brms model depended on the scale of the weights: they were
  too small for weights above 1 on average and too large for weights
  below it. None is available for trials or an event level outside the
  binomial family either, which brms refuses.

- A declared level of an assignment decides whether a predictor varies
  within a nested grouping factor such as `school:class`, as the
  protected set already matched units with factors.

- A plan can be made for `log(rt)`, or for a response with trials, while
  the column of the outcome is still empty.

- [`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
  and
  [`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
  state the centring of numeric predictors and the sample columns, and
  the first also names the column of trials and the modelled event. No
  printed formula writes these, so that the texts of plans for different
  models could differ in their hashes alone. This was so for a centred
  and an uncentred predictor under version 0.1.1, although their models
  differ from the first rung without correlations on.

- The error E7311 names what keeps a protected random effect out of rung
  0 when it is a category or a combination of levels without rows, a
  column whose missing values remove all its rows, or another grouping
  factor, such as `subject:cond` for a slope of `cond` by `subject`.

- [`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
  no longer says that the degrees of freedom between classes, or between
  combinations of subjects and conditions, limit a predictor that varies
  within the schools or the subjects. It says that the predictor has
  fewer, or that it has fewer if the classes lie within the schools,
  where the formula writes them as `(1 | school) + (1 | class)`. It also
  counts independent combinations of fixed-effects columns, and gives as
  the reason for a random effect left out of rung 0 that the design
  cannot determine every parameter of rung 0 with it added.

- The line of a step to complex random intercepts names the predictor
  whose slope is replaced, and the text of a plan with one rung no
  longer promises the adjacent rung as a sensitivity analysis.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  accepts the terminal state ‘cluster_robust_cr2’ for the family
  ‘gaussian’ alone (E7321), since it rests on methods for linear mixed
  models. The texts of such a plan name the grouping factor on which the
  standard errors are clustered.

- The data frame that `plot_plan(which = "ladder")` returns no longer
  repeats the rows of a grouping factor such as `rater:scene` that the
  formula writes beside `rater`.

### Auditing a design

- identifiability.residual_confounding no longer reports the additive
  slopes of two factors with one row per cell, `(1 + a + b | subject)`,
  as confounded with the residual. The model is identified, and
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  itself writes it. For a term of more than 31 columns, the check may
  answer that it cannot tell.

- keys.duplicates no longer calls rows with a shared key identical when
  only the columns that it reads are equal. It named repeated
  measurements as rows imported twice and advised removing them. The
  message now names what was not compared, gives a missing key column,
  such as a session, as a second explanation and asks for a comparison
  of the whole rows first.

- structure.id_scope_evidence no longer takes a condition that varies
  within the subjects as evidence that their labels denote different
  people, when a random slope by subject or an assignment within
  subjects states that it varies. Nor does it take a variable declared
  as time or as a covariate that varies over time, unless time is
  declared to run within other units, most combinations of the two
  labels have several rows, and the variable keeps its value within
  them, as a year does in classes that are new every year. A time column
  declared as a trial index is never evidence. The data can therefore
  leave open whether labels are reused where version 0.1.1 took one year
  for each school as a sign that they are, so declare the scope of the
  labels. Where nothing states that a condition varies within the units
  of the labels, the message gives both explanations.

- assignment.unit_in_random_part accepts a random term whose columns
  span an intercept. `(0 + cond | subject)`, which is the same model as
  `(1 + cond | subject)` for a factor `cond`, was reported as a model
  without the subjects.

- assignment.design_df counts a declared block as included when the
  fixed part separates its levels, and names any other. It went by the
  name of the column, so that blocks with numeric labels, which enter as
  one linear trend, counted as included and were not named.

- design.rank_deficiency says that a focal effect is affected when a
  dropped column depends on its columns, as with an empty reference
  cell. It said only that no dropped column belonged to a focal term.
  outcome.separation names columns that a direction of separation
  involves, where it said that the estimates of all of them diverge.

- sample.raw_vs_analysis says that it does not read the outcome or the
  trials, where it called every row complete. Printed results of an
  internal run at T1 or T2 show the rows of the design sample beside
  those of the analysis sample.

- identifiability.levels_vs_dimension says that a singular fit is
  possible, not likely, when all the columns of a random term vary in no
  more levels of its factor than the term has columns.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and
  [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
  no longer count every row as a non-event when the declared event level
  has another type than the column or occurs in no row. The first case
  is an error, as is the second when the column has two or more other
  values, and one other value gives a warning.

- A number beyond 9007199254740991 in the label of a unit, a grouping
  factor or an observation is an error. Such identifiers, as made from
  the date and time of a session, were merged with their neighbours, so
  that two participants could count as one. Read them as strings.

- A NaN or an infinity in a numeric column of `sample_columns` gives
  E6073, as it does in the columns of the formula, where version 0.1.1
  kept the row.

- At outcome access ‘T1’ and ‘T2’,
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  refuses a count outcome that is held as text, as ‘NA’ among the
  numbers of a file makes it, and warns for the other outcomes measured
  as numbers. It reported no zeros in such a count and left the other
  outcomes out of the checks that need numbers without a word.

- At outcome access ‘T1’ and ‘T2’,
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  warns when a binary outcome with a declared event level holds three or
  more values, since a code for a missing answer counts as a non-event.
  It also warns of a count that is negative or not whole and of a score
  outside its declared bounds, such as 99 for an absent pupil.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  refuse with E5011 a data frame that lacks a field of the declaration’s
  table block. The missing values and categories of a field whose column
  had been renamed, as
  [`read.csv()`](https://rdrr.io/r/utils/read.table.html) renames ‘pre
  score’, went unused, so that a code such as 999 entered the model as a
  score. Remove the fields of columns that you have dropped.

- A value that a file could not hold under the declared type ‘integer’,
  ‘date’ or ‘datetime’, such as 2.5 or ‘2026-02-30’, is an error in a
  data frame too.

- A column of a data frame that is a one-column matrix, as
  [`scale()`](https://rdrr.io/r/base/scale.html) returns, is read as the
  vector it holds. Every data frame with such a column was refused.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  with a plan takes the family of the plan, and refuses another one with
  E7310. A run of a logistic plan without the argument `family` was
  recorded as planned while its checks and results named the Gaussian
  family.

- [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md),
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  warn when a column of a file without a declared type holds two texts
  of one number, such as the labels ‘3.1’ and ‘3.10’, which are read as
  one label.

- The reader of CSV files warns when a number equals a declared missing
  value that is written in another way, such as ‘-99.0’ beside ‘-99’,
  since it compares the missing values as text.

- [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
  no longer nests three units in a circle when missing cells let each
  pair of their columns be compared on different rows only.

- [`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
  and
  [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
  accept the results of a formula written over several lines, whose line
  breaks are recorded as spaces, and of a design with hundreds of names
  in one finding, whose message lists the first names and the number of
  the others.

- [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
  reports with E1321 a declaration that is not the one of the run, or
  that the run did not have.

- The help pages say that shareable results write the names of columns
  and the levels of predictors as they are, and what the levels
  ‘between_unit’ and ‘within_unit’ of an assignment mean.

## mixedcheck 0.1.1

First release. mixedcheck audits the design of a study before a
mixed-effects model is fitted, plans the random effects of the model
without reading the outcome and writes results documents that record
each access to the outcome. It shares one specification with the Python
package of the same name: the registry of checks, the schemas, the error
catalogue and the test fixtures.

Version 0.1.0 was submitted to CRAN on 5 December 2026 and was replaced
by this version before it was reviewed, so it was never published.

### Declaring a design

- [`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  and the helpers
  [`declare_unit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_crossing()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_observation()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_assignment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_variable()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  and
  [`declare_estimand()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  build a declaration of the design in code.
  [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
  writes a draft declaration from the grouping columns of the data
  without reading the outcome. It marks every entry as inferred, and
  each counts as absent until the analyst accepts it.

- [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  checks a declaration of vocabulary 0.1, read from a JSON or YAML file
  or given in memory, in the five stages of the [declaration
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md),
  and reports every problem of the first stage that finds any.

### Planning before the outcome

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  builds the plan of a design without reading the outcome. The plan
  holds the design-implied ceiling, with the counts of each grouping
  factor and the identifiability verdict of the whole ceiling, and rung
  0, the ceiling restricted to identifiable terms. It also holds a
  ladder of simpler rungs, the random effects that the declared units
  and focal estimands protect, the stopping rule, the terminal state and
  the design-plan hash. The terminal state is no_confirmatory_model or,
  for nested grouping factors, cluster_robust_cr2, which the Python
  package does not accept in a plan. This release records the stopping
  rule and fits no model. Plans of 0.x releases are not for
  preregistration, and both the plan and its text say so.

- A plan records the family of the model with its link and where the
  family came from, which is the argument `family`, the measurement that
  the declaration gives the response or, without either, the Gaussian
  family by default. The design-plan hash covers the family, so two
  plans that differ only in their family, or in its source, have
  different hashes.

- When lme4 is installed, a plan holds an execution binding for lme4. It
  names the function that fits the family, which is `lmer()`, `glmer()`
  with its family argument, such as `binomial(link = "logit")`, or
  `glmer.nb()`. It writes each rung as an lme4 formula, with the
  response as lme4 reads it, such as `cbind(y, n - y)` for events out of
  trials. The formula leaves out the weights of a plan with weights,
  which lme4 takes as the argument `weights` of the function. lme4 fits
  neither the beta nor the cumulative family, so for these no rung of
  the binding is available.

- When brms is installed, a plan holds a binding for brms. It names
  `brm()` with the brms family and link of the plan, such as
  `bernoulli(link = "logit")` for a binary outcome, and states that the
  default priors of brms apply, because the plan records none. Each rung
  is written as a brms formula, with the addition terms `trials(n)` and
  `weights(w)` where the model has them, and the binding records the new
  names of the columns whose names brms does not accept. brms can
  express every rung.

- [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  validates a plan. It reports E7318 when the ceiling does not list the
  grouping factors of its intermediate representation (IR) each once and
  in IR order, and E7319 when the family comes from the declaration but
  rung 0 has no response.
  [`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
  states a plan in words that both packages write identically, including
  the family, any weights, the coding of each categorical predictor and
  the function of each binding.
  [`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
  states a plan in plain language for readers with little or moderate
  statistical training, and
  [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
  draws its random effects with base graphics, rung 0 against the
  ceiling or every rung of the ladder. Both read the plan alone, never
  the data.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  takes a plan in its argument `plan`, refuses a run that does not
  belong to it (E7310) and records accesses to the outcome at T1 and T2
  as planned.

### Auditing a design

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  runs the 24 checks of the
  [registry](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)
  on the design of a model and returns a results object, with an access
  log that commits to every outcome column read. The checks of tier T0
  never read the response, its trials or a declared outcome column, and
  a run in which they would read one gives E6069. Those of tier T1 read
  the outcome marginally or by grouping factor when `outcome_access`
  asks for them with a reason. The exploratory check of tier T2,
  outcome.separation, relates the outcome to the predictors by linear
  programs, which lpSolve solves.

- Among the checks are the identifiability of the covariance parameters,
  from the rank of their Gram matrix, and the connected components of
  two crossed grouping factors. Others give the generalised variance
  inflation factor of each main-effect term and the design degrees of
  freedom of an assignment. A model with hundreds of random terms is
  checked in seconds, and outcome.separation limits the size of its
  linear programs, beyond which it is not available or leaves out the
  bounds of the coefficients.

- Each finding states whether the check could run, whether it can detect
  the problem in this design, whether a statistic lies near a threshold
  and whether the thresholds are validated. Every threshold of registry
  0.1.0 is descriptive, taken from the literature or from lme4, or set
  by convention, so a threshold alone never makes a finding
  consequential. The help page of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  explains each status.

- In shareable mode, the default, the privacy filter of the [privacy
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md)
  writes as null the values that could disclose a person’s data, such as
  a count of persons below the minimum count of 10. It also writes as
  null the values from which a reader could infer them. It suppresses a
  finding of an outcome check that rests on such a value, renders
  messages from the written values and replaces labels with pseudonyms,
  which the internal sidecar maps back to them. Internal mode writes
  every value.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  refuses a data frame whose column holds a value outside the declared
  categories of its field with E5012, as
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  refuses such a value in a file with E5007.

- The environment variable MIXEDCHECK_TIME fixes the times of a run and
  of a plan, so that either can be repeated byte for byte.

### Formulas and design matrices

- [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  parses an lme4-style formula with an in-house parser and builds the
  canonical IR of the model, which both packages compute identically and
  whose canonical hash is the IR hash. A categorical predictor has
  treatment contrasts against its first level unless the argument
  `coding` sets another contrast or reference level, since the level
  order and contrasts of a factor are ignored.

- [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
  builds the design and analysis samples of an IR, the fixed-effects
  matrix X and the names of the columns that the sequential rule drops,
  the sparse random-effects matrix Z as a `Matrix::dgCMatrix`, and the
  response, trials, offset and weight vectors.
  [`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
  returns the two samples alone. Unlike
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
  neither function keeps a record of reading the outcome.

### Results documents and tables

- [`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
  writes a results document as its canonical bytes and its internal
  sidecar, whose file names must show the privacy mode (E7010).
  [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
  validates a results document in the five stages of the [results
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md),
  including the rules that a shareable document must meet. With the
  sidecar and the data of the run, it also verifies the results file
  hash, the commitment keys and the commitments to the data. A document
  of another registry gives the warning W7090.

- [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  reads a CSV file with the strict reader of the [table
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/tables.md),
  under the table block of a declaration or with the types inferred from
  the values.
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  reads JSON in the hashable or data profile or in the plain mode. Both
  report the first problem with a code of the shared error catalogue.

### Commitments and hashes

- [`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md)
  writes a value by RFC 8785 with ECMAScript number formatting, and
  [`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
  hashes those bytes.
  [`hash_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  and
  [`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  return SHA-256 hashes.
  [`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md),
  [`commitment_key_id()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
  and
  [`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md)
  create the HMAC-SHA-256 keyed commitments that shareable files carry
  in place of hashes of person-level data.

- A new commitment key comes from /dev/urandom or, where that cannot be
  read, as on Windows, from
  [`openssl::rand_bytes()`](https://rdrr.io/pkg/openssl/man/rand_bytes.html).
  Without openssl, no key can be created there, and the error E1312 asks
  for openssl to be installed or for a key to be supplied.

### The shared specification and the pathology zoo

- The package installs the shared specification: the compiled registry
  of checks, the error catalogue, the schema bundle and the code points
  that Unicode 14.0 assigns.
  [`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
  returns the registry after checking its digest and version, and
  [`spec_versions()`](https://pablobernabeu.github.io/mixedcheck/r/reference/spec_versions.md)
  reports the versions of the registry, the schema bundle and the
  canonicaliser, all 0.1.0. The list of the code points is derived from
  the Unicode Character Database and keeps the Unicode License V3, whose
  notice the file COPYRIGHTS gives.

- [`pathology_zoo()`](https://pablobernabeu.github.io/mixedcheck/r/reference/pathology_zoo.md)
  lists the fixtures of the pathology zoo, small simulated data sets
  that each plant one problem of a study design or are the matched
  negative of one. Given an identifier, it returns a fixture with its
  data, declaration, formula, arguments of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and expected findings. The examples of the help pages use its fixtures
  in place of data of their own.

- The tests run the conformance corpora that both packages share. On
  CRAN, a subset of the tests runs that reaches every exported function,
  every check of the registry and each step and channel of the privacy
  filter, with the first case of each file of the audit corpus and 19
  cases that the tests name, 11 of the 60 fixtures of the zoo in
  internal mode and every seventh double of the corpus of message reals.
  CI runs every test.

### Documentation

- Three vignettes, ‘Get started’, ‘Nested designs: cluster-randomised
  and multisite trials’ and ‘Crossed designs: subjects and items’,
  declare, plan and audit example designs whose data they construct in
  code. The package’s website,
  <https://pablobernabeu.github.io/mixedcheck/r/>, shows them as its
  guides.

- The website also has three articles that are not installed with the
  package. ‘The checks of an audit’ lists every check of the registry
  and explains what its findings mean, ‘Terms used by mixedcheck’
  defines the terms that the guides and the help pages use, and ‘The R
  and Python packages’ sets out what the two packages share, how their
  agreement is tested and where they differ.

- A CITATION file gives the reference that `citation("mixedcheck")`
  prints. In this release, the reference gives the package’s website,
  since the DOI that CRAN registers for a package resolves only once
  CRAN has published it.

### Dependencies

- mixedcheck imports cli (\>= 3.2.0), graphics, grDevices, jsonlite (\>=
  1.6), Matrix (\>= 1.4-1), methods and utf8 (\>= 1.2.4). utf8
  implements Unicode normalisation form C (NFC) under Unicode 14.0, and
  [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
  draws with graphics and grDevices.

- Of the suggested packages, knitr and rmarkdown build the vignettes,
  and lme4 gives the lme4 binding and serves the tests as an oracle for
  the design matrices. lpSolve solves the linear programs of
  outcome.separation, openssl creates commitment keys where /dev/urandom
  cannot be read, testthat runs the tests and yaml reads declarations
  written in YAML.
