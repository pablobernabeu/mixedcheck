# The checks of an audit

[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
runs the checks of the registry, which the R and Python packages share.
This page explains what a check reads, when it runs and what the status
of its findings means. It then lists every check that the package runs,
with its summary, its remedies and its references, from the registry
that
[`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
returns.

## What a check is

A check examines one property of the design of a model or of its data,
such as whether two grouping factors divide the data into the same
groups. Each check is an entry of the registry, and the [registry
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)
defines the members of an entry. The entry states what the check reads,
the statistics it computes, the thresholds and rules that decide its
status, the messages it can report, the remedies it can suggest and its
sources. The two packages implement each check from the same entry. They
compute the same statistics, which agree exactly or, for real numbers,
within a small tolerance, and they give a finding the same status unless
it lies near a threshold.

A check yields one finding for each element of its scope to which it
applies. The scope of a check is one of these.

| Scope | One finding for |
|----|----|
| model | the model as a whole |
| grouping_factor | each grouping factor |
| grouping_factor_or_model | each grouping factor, or the model as a whole when it has no grouping factor |
| grouping_factor_pair | each pair of grouping factors |
| grouping_column_pair | each pair of grouping columns, and each grouping column with the column of the direct parent of its unit when that column is not a grouping column |
| fixed_term | each fixed term other than the intercept |
| fixed_term_by_factor | each fixed term other than the intercept, with each grouping factor |
| random_term | each random term |
| assignment | each entry of the assignment block of the declaration |
| column | each column that the check reads as labels |

A finding records its check, with the version and tier of the check, the
part of the design that it covers and its status. An available finding
also records its statistics and a message that states what the check
found. Printing the results object that
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
returns shows one line for each finding, as in the audits of [Get
started](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.md).
The line gives the check and the part of the design, followed by the
finding and its message or by the reason why the finding is not
available.

## Tiers and the outcome

The tier of a check states how it reads the outcome, and it decides when
the check runs.

| Tier | What the check reads | When it runs |
|----|----|----|
| T0 | the declaration, the formula and the columns that they name, apart from the outcome, its number of trials and the columns derived from the outcome | in every audit |
| T1 | the outcome as well, alone or by grouping factor | when `outcome_access` is ‘T1’ or ‘T2’, with a reason |
| T2 | the outcome together with the predictors | when `outcome_access` is ‘T2’, with a reason, in an exploratory run (`exploratory = TRUE`) |

The checks of tier T0 read the table of data or its design sample, and
those of tiers T1 and T2 read the analysis sample. The design sample
leaves out the rows that lack a value in a column that the model reads
or that `sample_columns` names, other than the outcome and its number of
trials. The analysis sample leaves out, in addition, the rows without an
outcome or without a positive number of trials, and
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
returns both.

An audit at T1 or T2 records its access to the outcome in the access log
of its results document. The log has an entry for the outcome column at
each tier from T1 to the tier that the audit reached. The column of the
number of trials, where there is one, has an entry at each of those
tiers as well. Each entry holds the reason given and a keyed commitment
to its column. The log records the access as ‘planned’ when the run
belongs to a plan, given with the argument `plan`, and as ‘exploratory’
otherwise. Checks of a tier that the run did not reach yield no finding,
so an audit at T0, the default, reports nothing about the outcome.

Some checks concern one kind of outcome. The family class of an audit
follows its argument `family`. Without one, it follows the plan given
with the argument `plan` or, without a plan, the measurement level that
the declaration gives the outcome, as the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
sets out. A check that does not apply to that class yields no finding at
all. The entries below name the family classes of the checks that apply
to some classes only.

## What the status of a finding means

The status of a finding has up to six fields, which the
[conventions](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md)
of the specification define under Status fields. `availability` and
`assessability` say whether the check ran and whether it could assess
the design, as the next section explains. `finding` grades what the
check found, and `threshold_proximity` and `validation` qualify the
grade. `optimisation` belongs to checks of fitted models, of which
registry 0.1.0 has none. Of these fields, the printed line shows only
`finding`, with spaces between its words, as in ‘detectable
inconsequential’, or the reason why the finding is not available.
`results$document$findings` holds every field of every finding.

Of the three values of `finding`, ‘consequential’ marks a departure at
or above the threshold of consequence of the check. In registry 0.1.0,
every such finding rests on a rule that compares no statistic with a
threshold. The rule states an exact fact of the design or the data, such
as a key value shared by two rows or a randomisation unit missing from
the random part of the model. A consequential finding needs attention
before the model is fitted. Its message says what is wrong, and the
remedies of its check, listed below, give the usual repairs.

‘detectable_inconsequential’ marks a departure below that threshold. A
rule that compares a statistic with a threshold that has not been
validated grades a finding ‘detectable_inconsequential’ at most, however
large the departure. Such a finding therefore calls for judgement. Its
message and statistics show how large the departure is, and whether it
matters depends on the study. ‘consistent’ means that the check found no
departure. That is a clean result only when the check could assess the
design, as the next section explains.

`threshold_proximity` is ‘near_threshold’ when a real-valued statistic
lies within a narrow band around a threshold that a rule of the decision
names, and ‘clear’ otherwise. It is ‘near_threshold’ as well when a
computed value that the check compares with a tolerance, such as an
eigenvalue or the optimum that a solver finds, lies close to that
tolerance. The bands are wide enough that a decision that differs
between R and Python is ‘near_threshold’ in at least one of them. The
grade of such a finding could have gone either way, so its statistics
say more than its grade.

`validation` is ‘descriptive’ for every available finding of registry
0.1.0. No study has yet validated a threshold of the registry, whatever
its source, and a finding whose decision uses no threshold stays
descriptive until a validation study covers it. The values ‘validated’
and ‘outside_validated_range’ belong to thresholds and rules that such a
study covers.

## Assessability and availability

`assessability` says whether the check can detect what it looks for in
this design. ‘adequate’ means that it can, and for the deterministic
checks of registry 0.1.0, that the check is exact. ‘not_assessable’
means that it cannot, with the reason ‘prerequisite_unmet’ and a detail
that names the missing prerequisite, such as ‘level_with_two_rows’ when
no level of a grouping factor has two or more rows. The value ‘weak’ and
the reason ‘low_detection’ rest on the rate of detection that a
validation study gives a check, so no check of registry 0.1.0 gives
them. In registry 0.1.0, a check that cannot assess the design grades
its finding ‘consistent’, and its message says what could not be
assessed. Such a finding says nothing either way, so a consistent
finding is a clean result only when its assessability is ‘adequate’.

`availability` says whether the check ran. A check that did not run
yields one finding for the whole check, with an empty scope. A finding
that the privacy filter withholds as a whole is not available either,
and it keeps its scope. Such findings have no message and no statistics,
and their status holds the availability alone, with a reason and a
detail. Printing shows them as ‘not available’, with the reason and
detail in brackets. With registry 0.1.0, an audit can give these
reasons.

- ‘declaration_missing’: the check needs a field of the declaration that
  is absent, or that counts as absent because `/provenance/inferred`
  lists it, as it lists every entry of a draft from
  [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
  until the analyst accepts the entry by removing its pointer. The
  detail locates the field, such as `/observation/key` for
  keys.duplicates, and declaring or accepting the field lets the check
  run.
- ‘package_missing’: a package that the check needs is not installed,
  and the detail names it. In R, outcome.separation needs the suggested
  package lpSolve, and installing it lets the check run. In Python, the
  check uses the HiGHS solver of scipy, which the package requires, so
  this reason does not arise.
- ‘too_large’: the problem exceeds a size limit of the registry, and the
  detail names the parameter that holds the limit, such as max_z_columns
  of identifiability.gram_rank.
- ‘privacy_suppressed’: the privacy filter of shareable mode, the
  default, withheld the finding as a whole. It does so only for a
  finding of a check of tier T1 or T2, with the detail ‘decision’, when
  its status or message would disclose a value that the filter protects,
  such as a count of persons that it suppresses. The [privacy
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md)
  sets out these cases under Decisions. The filter also withholds single
  statistics of available findings with the same reason, and their
  messages then leave those statistics out. Internal mode, with
  `privacy = "internal"`, withholds nothing, and its documents must stay
  on the analyst’s machine.

## Remedies and references

The remedies of a check are the responses to its findings that the
registry suggests, from correcting the data or the declaration to
changing the model or what is reported. Neither package applies a remedy
by itself. Two marks in the entries below matter for an analysis planned
before the outcome is seen. A remedy marked as reading the outcome
cannot be applied without looking at the outcome. A remedy marked as
changing the estimand changes what the focal coefficients estimate, so
it departs from estimands stated beforehand.

The references of a check are its sources. Publications are cited in
full, with a link where one exists. Other references name a section of
the design documents or of the specification, such as Q4 of
[02-decisions.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/design/02-decisions.md)
or a rule of
[ir.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md).
The rest give the argument behind the check, in the citation or in the
documents it names, such as an item of the review catalogue with the
corrections made when it was checked. The summaries cite the design
documents and the specification in the same way.

## The registry installed with the package

[`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
returns the copy of the registry that comes with the package. Its
entries, in ascending order of identifier, hold every member of each
check, among them the statistics, thresholds, decision rules and
messages that this page leaves out.

``` r

library(mixedcheck)
registry <- read_registry()
registry$registry_version
```

    [1] "0.1.0"

``` r

table(vapply(registry$entries, function(entry) entry$tier, ""))
```


    T0 T1 T2 
    19  4  1 

The sections below list the checks of each tier from these entries. The
table of a tier gives the identifier, scope and title of each check. A
section for each check then gives its summary, its family classes where
it has some, its remedies and its references.

The summaries use the terms of the specification. Stream B is the audit
that
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
runs. The IR is the canonical intermediate representation of a model, a
description that both packages build identically from the formula, the
declaration and the data. The ID scope of a unit, `id_scope` in the
declaration, says whether a label of the unit denotes the same member
wherever it appears or only within a member of its parent unit. REML
stands for restricted maximum likelihood, and NFC for the Unicode
normalisation form in which labels are compared.

## Checks of tier T0

Every audit runs the checks of tier T0, which read no outcome.

| Check | Scope | Title |
|----|----|----|
| [`assignment.constant_within_unit`](#assignment-constant-within-unit) | assignment | Assignment constant within its unit |
| [`assignment.design_df`](#assignment-design-df) | assignment | Design degrees of freedom of an assignment |
| [`assignment.unit_in_random_part`](#assignment-unit-in-random-part) | assignment | Randomisation unit in the random part |
| [`design.collinearity`](#design-collinearity) | fixed_term | Collinearity of a fixed term |
| [`design.rank_deficiency`](#design-rank-deficiency) | model | Rank deficiency of the fixed effects |
| [`design.scale_disparity`](#design-scale-disparity) | model | Scales of the fixed-effects columns |
| [`identifiability.df_budget`](#identifiability-df-budget) | grouping_factor | Degrees of freedom between the levels of a grouping factor |
| [`identifiability.gram_rank`](#identifiability-gram-rank) | model | Identifiability of the covariance parameters |
| [`identifiability.levels_vs_dimension`](#identifiability-levels-vs-dimension) | random_term | Levels against the dimension of a random term |
| [`identifiability.residual_confounding`](#identifiability-residual-confounding) | random_term | Random effects confounded with the residual |
| [`keys.duplicates`](#keys-duplicates) | model | Duplicates of the declared observation key |
| [`labels.unicode_forms`](#labels-unicode-forms) | column | Labels that differ only in Unicode form |
| [`sample.raw_vs_analysis`](#sample-raw-vs-analysis) | model | Differences between the raw data and the design sample |
| [`structure.aliased_factors`](#structure-aliased-factors) | grouping_factor_pair | Grouping factors with identical partitions |
| [`structure.cluster_sizes`](#structure-cluster-sizes) | grouping_factor | Level sizes of a grouping factor |
| [`structure.connectivity`](#structure-connectivity) | grouping_factor_pair | Connectivity of two crossed grouping factors |
| [`structure.id_scope_evidence`](#structure-id-scope-evidence) | grouping_column_pair | Evidence on the scope of repeated labels |
| [`structure.label_incidence`](#structure-label-incidence) | grouping_column_pair | Label incidence between grouping columns |
| [`structure.within_between`](#structure-within-between) | fixed_term_by_factor | Within and between status of a fixed term |

### `assignment.constant_within_unit`

For a variable assigned between units, checks that it takes one value
within each level of the unit to which it was assigned. When the
declaration does not state the level of the assignment, the level is
inferred from the data with the tolerance of 02-decisions.md (Q4), and
the check applies only when it is inferred as between_unit, so that a
crossover assignment is not reported as mixed. A unit with mixed values
points to a data error or to contamination between arms, which must be
resolved before the analysis.

Remedies:

- `check_assignment`: Check the assignment records of the units with
  mixed values, and correct the data or declare the assignment at the
  level at which it varies.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L7-03.

### `assignment.design_df`

For a variable assigned between units, counts the degrees of freedom
between the levels of the assignment unit that remain after the fixed
effects, the number of assigned units minus the unit-level fixed
parameters computed by rank. The information on an effect assigned to
units grows with this number rather than with the number of rows. The
check also names declared blocking units whose levels the fixed part
does not tell apart, since blocking factors used in the assignment
belong in the fixed part. A block whose labels are numbers enters a
formula as one linear trend, which does not separate the blocks.

Remedies:

- `add_blocks`: Add the blocking factors of the assignment to the fixed
  part. Give the labels of a block as strings, so that it enters as a
  factor. For a block of several label columns, add to the data one
  column of strings that joins the labels, such as ‘s1.c1’, and use that
  column.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L7-03 and
  L7-04.

### `assignment.unit_in_random_part`

For a variable randomised between units, checks that a random term on a
grouping factor that matches the randomisation unit has an intercept, as
a term of its own or in the span of its columns. The indicator columns
of (0 + f \| unit) add up to 1, so that this term is another form of
(1 + f \| unit) and accounts for the unit in the same way. Leaving the
randomised level out of the random part understates the uncertainty of
the treatment effect, and a higher level alone did not make up for it in
a review simulation with 4 schools, 6 classes each and randomisation by
class, where a model with a school intercept only rejected a true null
in 31.7% of 300 replicates at a nominal 5%, against 1.3% when class was
included (01-design-review.md).

Remedies:

- `add_unit_intercept`: Add a random intercept for the randomisation
  unit.
- `analyse_unit_means`: Analyse means at the level of the randomisation
  unit, which keeps the unit as the unit of inference.
- `cluster_robust`: Use cluster-robust standard errors with the CR2
  small-sample correction, clustered on the randomisation unit, which
  the R package offers for nested designs through clubSandwich.

References:

- Pustejovsky, J. E., & Tipton, E. (2018). Small-sample methods for
  cluster-robust variance estimation and hypothesis testing in fixed
  effects models. Journal of Business & Economic Statistics, 36(4),
  672-683. <https://doi.org/10.1080/07350015.2016.1247004>
- Pustejovsky, J. E., & Tipton, E. (2023). Corrigendum: Small sample
  methods for cluster-robust variance estimation and hypothesis testing
  in fixed effects models. Journal of Business & Economic Statistics,
  41(2), 650-652. <https://doi.org/10.1080/07350015.2023.2174123>
- 02-decisions.md, Q3 and Q4.

### `design.collinearity`

Computes the generalised variance inflation factor of each main-effect
term from the fixed-effects matrix, which does not change with the
coding of a factor’s contrasts. Interaction terms are left out, because
the factor of a lower-order term in a model with its interactions
depends on the centring of the variables it interacts with. The check
reads the design only and ignores the covariance of the fitted model, so
it describes the design rather than the standard errors of a fit.

Remedies:

- `combine_predictors`: Combine collinear predictors into one measure,
  or remove those that the estimand does not need. *Changes the
  estimand.*
- `accept_precision`: Keep the predictors that the estimand needs and
  report the wider intervals that the collinearity implies.

References:

- Fox, J., & Monette, G. (1992). Generalized collinearity diagnostics.
  Journal of the American Statistical Association, 87(417), 178-183.
  <https://doi.org/10.1080/01621459.1992.10475190>

### `design.rank_deficiency`

Applies the sequential rule of ir.md to the fixed-effects columns, which
drops the later member of each dependent set in column order as lme4
does, and reports the dropped columns, the terms they belong to, the
focal terms whose columns a dropped column depends on and the empty
cells of interactions between factors. A greedy pivoted QR can drop
different columns, so both packages use the sequential rule. When cells
are empty, the coefficients of the affected terms refer to a subset that
depends on the design.

Remedies:

- `cell_means`: Recode the factors of an incomplete interaction as one
  factor of the observed cells, or collapse levels, and state the
  estimands for the observed cells. *Changes the estimand.*
- `remove_term`: Remove a term whose columns the others already span.
  *Changes the estimand.*

References:

- ir.md, the sequential rule for dropping aliased columns.
- Review catalogue (docs/design/evidence/review-catalogue.md), L1-12 and
  L2-05.

### `design.scale_disparity`

Anticipates lme4’s warning that predictors are on very different scales,
which it gives with the default settings of lmerControl() when the
standard deviations of the fixed-effects columns that it keeps and that
are not all 0 or 1 differ by a factor above 1000, or when one of them
lies above 1000 or below 0.001. The warning concerns the units of the
columns, so the check also reports the condition number of the
fixed-effects matrix with columns scaled to unit length, which measures
near-dependence between the columns and which a change of units does not
alter. Columns coded from categorical predictors are left out of the
standard deviations, because their contrasts lie between -1 and 1, so
that they rarely set off the warning, and because their standard
deviations give back the counts of the levels.

Remedies:

- `rescale`: Centre and scale the columns outside the formula with
  stored constants, and report coefficients transformed back to the
  original units.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L2-13 and
  L4-06.

### `identifiability.df_budget`

Counts the independent contrasts between the levels of a grouping factor
that remain after the fixed effects, d = rank(\[X, Z\]) - rank(X) with Z
the indicator matrix of the factor. When it is 0, as when the factor is
also a fixed effect or its levels are used up by level-constant
covariates, the variance of its random intercept is not identified under
REML. In balanced random-intercept designs it equals the denominator
degrees of freedom for effects that are constant within levels. It is
computed by rank, never by counting columns, because columns that vary
within levels can combine into a direction that does not.

Remedies:

- `remove_level_terms`: Remove fixed effects that are constant within
  the levels of the factor, or treat the factor as a fixed effect
  without a random intercept. *Changes the estimand.*

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-10,
  with the verifier’s correction that d equals J minus the dimension of
  the intersection of the column spaces of X and Z, computed by rank.

### `identifiability.gram_rank`

Tests whether the covariance parameters of the random part can be
separated by the design, before any fit. For a Gaussian model whose
covariance parameters enter the marginal covariance linearly, the
parameters are identified under REML if and only if their REML-projected
covariance bases and the projection itself are linearly independent,
which the rank of their Gram matrix decides. The rank of Z is the wrong
criterion. For other family classes, the check uses the unprojected
bases on the latent scale without the residual, which gives a necessary
condition only, so the verdict is then necessary_condition_met rather
than identified (02-decisions.md, Q3). The columns of each correlated
term enter through a nearly orthogonal basis, on which the rank does not
depend, so that the verdict is the same for a predictor far from 0, such
as a calendar year, and for its centred version. The space spanned by
the eigenvectors of the vanishing eigenvalues names the parameters that
the design confounds.

Remedies:

- `simplify_random_part`: Remove or merge the random terms whose
  parameters are confounded, starting with those named, or change a
  coding that makes uncorrelated terms unidentified.

References:

- 02-decisions.md, Q3.
- Review catalogue (docs/design/evidence/review-catalogue.md), L1-06,
  with the verifier’s corrections: the bases are projected for Gaussian
  models and unprojected on the latent scale for other families, and the
  raw condition number is not scale-free.

### `identifiability.levels_vs_dimension`

Compares the number of levels of a grouping factor with the number of
random effects that a term estimates for each level. When the term’s
columns also appear in the fixed part, J levels support a covariance
matrix of rank at most J - 1, and at most J otherwise, so a term whose
dimension exceeds this bound gives a singular fit whatever the data, and
a fit reported as non-singular then suggests that the optimiser stopped
early. Levels in which the term’s columns do not all vary inform the
covariance only in part, so few informative levels make a singular fit
more likely. Many such levels that share the pairs of columns between
them, as in an incomplete block design, can still inform it well, which
this count does not show.

Remedies:

- `simplify_term`: Reduce the term along the plan’s ladder, removing
  correlations before variances and terms that few levels inform before
  the others.

References:

- 02-decisions.md, Q3.
- Review catalogue (docs/design/evidence/review-catalogue.md), L1-07.
  The verifier gives the bound J - 1 when every column of the term, or
  at least its intercept, also appears in the fixed part, and reports
  rank 1 in 10 of 10 fits at J = 2 with a fixed intercept only.
  counterparts requires every column, which is stricter, because
  ‘guaranteed’ needs the proof that the case of every column gives and
  10 simulated fits do not.

### `identifiability.residual_confounding`

For a random term whose columns come from factors, checks whether any
combination of a level of its grouping factor and a cell of its columns
holds more than one row. With one row per combination, as with a
subject-by-item intercept in a Latin-square design or one observation
per subject and condition, a Gaussian model cannot separate a random
intercept, or a correlated block that gives each cell a random effect of
its own, from the residual. Uncorrelated terms of one factor, such as
those that ‘\|\|’ writes, are judged together, and with one row per
combination they are identified only through the restriction their
coding imposes, if at all, which identifiability.gram_rank decides. For
Bernoulli outcomes the term acts as an observation-level effect, whose
variance ungrouped binary data do not identify, whereas for binomial
outcomes with trials and counts it is an overdispersion term (Harrison,
2014, 2015). None of this follows when the cells that one level holds
share random effects, as the four cells of two crossed factors do
without the slope of their interaction, and then
identifiability.gram_rank alone decides. It can still follow when each
level holds only some of the cells, as in a design that shows each
subject one of two halves of them, namely when a single covariance
matrix of the random effects gives the cells of every level independent
errors.

Remedies:

- `remove_term`: Remove the term, whose variance the residual already
  carries, or reduce it to the components that replicated cells
  identify.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-05 and
  L7-14, with the verifiers’ corrections on coding and on families.
- Harrison, X. A. (2014). Using observation-level random effects to
  model overdispersion in count data in ecology and evolution. PeerJ, 2,
  Article e616. <https://doi.org/10.7717/peerj.616>
- Harrison, X. A. (2015). A comparison of observation-level random
  effect and Beta-Binomial models for modelling overdispersion in
  Binomial data in ecology & evolution. PeerJ, 3, Article e1114.
  <https://doi.org/10.7717/peerj.1114>
- The R-sig-mixed-models thread ‘reference on unidentifiability of
  observation-level variance in Bernoulli variables?’ (2011) states that
  the observation-level variance of ungrouped Bernoulli data is not
  identifiable, which the message for the bernoulli family class states.

### `keys.duplicates`

Checks that every row of the table has its own value of the declared
observation key. Identical rows are legitimate in trial-level data
without a trial index, so duplicates are judged against the key and
never against whole rows, and rows are never removed automatically. The
check runs on the whole table, before rows with missing values are
removed, and compares the columns of the model and the declared
variables other than the outcomes and their trials columns, which a T0
check does not read. A key value shared by rows that differ in a
compared column is an error in the data or in the key. One shared by
rows that are equal in every compared column has two explanations that
the check cannot tell apart: rows imported twice, or repeated
measurements whose key lacks a column, such as a session, a block or a
trial number.

Remedies:

- `complete_key`: If the rows are separate measurements, add to the
  declared key the column that tells them apart, such as a session, a
  block or a trial number.
- `correct_source`: Correct wrong or missing key values at the source,
  and remove rows there only when a comparison of the whole rows, with
  every column of the source, shows them to be copies. The packages
  never remove rows automatically. *Reads the outcome.*

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-15 and
  L7-19.

### `labels.unicode_forms`

Labels are compared after NFC normalisation (conventions.md, Text and
Unicode), so distinct spellings that are canonically equivalent, such as
a precomposed and a decomposed accented letter, count as one label. The
check reports each column in which such spellings occur, so that the
merge is visible rather than silent. It compares no case and no white
space.

Remedies:

- `normalise_source`: Normalise the labels to NFC in the data source, so
  that other software reading the data treats them as the analysis does.

References:

- conventions.md, Text and Unicode, and 02-decisions.md, cross-cutting
  conventions.

### `sample.raw_vs_analysis`

The T0 checks run on the design sample, and this check reports how it
differs from the raw table: the rows that a missing value removes, the
levels of factors that lose all their rows and the grouping factors
whose levels disappear or become singletons. A level emptied in this way
can change the reference level of a factor without notice or leave a
column of zeros. As a T0 check, it reads neither the outcome nor its
trials column, so it does not report the rows that a missing outcome or
0 trials remove from the analysis sample, which the T1 and T2 checks
read and whose rows the support of their findings counts.

Remedies:

- `choose_reference`: Declare a reference level that remains in the
  analysis sample, and state the estimands for the analysis sample.
  *Changes the estimand.*
- `model_missingness`: If missingness may depend on observed variables,
  consider an analysis that uses the incomplete rows, such as multiple
  imputation with an imputation model that respects the clustering.
  *Reads the outcome.*

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-09,
  L2-04 and L2-21.

### `structure.aliased_factors`

Two grouping factors that divide the design sample into the same groups
give random effects with identical covariance bases on the columns their
random terms share, so only the sum of those variances is identified, as
with one class per school or a session identifier that equals the
subject identifier after rows are dropped. Random terms of the two
factors on different columns can still be identified, which
identifiability.gram_rank decides. The comparison uses the partitions
and ignores the labels. For a factor nested in another, the check
reports how many levels of the coarser factor contain more than one
level of the finer factor, since the variance of the finer factor rests
on those levels alone.

Remedies:

- `keep_one_factor`: Remove the random terms of one of the two factors,
  since the data cannot separate their variances.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-02:
  with identical partitions the REML-projected covariance bases have
  rank 2 of 3, with the null direction of the difference of the two
  variances.

### `structure.cluster_sizes`

Reports the distribution of the rows of the design sample over the
levels of a grouping factor, with the singletons, which are kept, and
the effective level size of an unbalanced one-way layout. Only levels
with two or more rows separate the variance of the factor from the
residual variance. A random intercept of a factor with one row per level
duplicates the residual in a Gaussian model, whereas for counts and
binomial outcomes with trials it is an observation-level random effect,
a standard term for overdispersion (Harrison, 2014, 2015).

Remedies:

- `remove_random_term`: Remove the random terms of the factor, whose
  variance the residual already carries in this family.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-02,
  L1-09 and L1-19.
- Harrison, X. A. (2014). Using observation-level random effects to
  model overdispersion in count data in ecology and evolution. PeerJ, 2,
  Article e616. <https://doi.org/10.7717/peerj.616>
- Harrison, X. A. (2015). A comparison of observation-level random
  effect and Beta-Binomial models for modelling overdispersion in
  Binomial data in ecology & evolution. PeerJ, 3, Article e1114.
  <https://doi.org/10.7717/peerj.1114>
- The R-sig-mixed-models thread ‘reference on unidentifiability of
  observation-level variance in Bernoulli variables?’ (2011) states that
  the observation-level variance of ungrouped Bernoulli data is not
  identifiable and refers to McCullagh and Nelder, Generalized linear
  models, 2nd edition, section 4.5, which this project has not read. The
  message states no more than the thread. A Bernoulli variable’s
  variance is fixed by its mean, so the data carry no replication from
  which such a variance could be estimated, which is this project’s
  reading.

### `structure.connectivity`

For two grouping factors that neither nest nor share a partition, such
as subjects and items, counts the crossed groups of levels that rows
link together. In a disconnected design, the two sets of random effects
are compared only within each group, and a fixed term that is constant
within every group is estimated only from the differences between the
groups. Groups that hold one level of either factor, as the schools of a
design in which a few pupils change school do, are nested rather than
crossed and are left to structure.label_incidence.

Remedies:

- `report_components`: Report the effects of terms that are constant
  within the groups as comparisons between the groups, or collect data
  that link the groups. *Changes the estimand.*

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-14 and
  L7-18.

### `structure.id_scope_evidence`

When labels of one grouping column occur with several labels of another
and the declaration states no relation between the two units, the check
reports outcome-free evidence on whether a repeated label denotes one
unit or several: whether attributes that are fixed for a unit keep their
value across the levels of the other column. In mlmRev’s Exam data, 269
of 322 shared student labels change sex across schools, whereas in a
crossed psycholinguistic dataset none of 600 items changes its frequency
or length (02-decisions.md, Q4). An attribute can show which column
repeats its labels only when another attribute stays constant across the
shared labels of the other column: in Exam, sex also changes within 35
of the 65 schools, so sex alone leaves the direction open, whereas the
school attribute schgend, constant within every school, points to the
student labels. Even then, the change has two explanations: the labels
denote several units, or the attribute varies within a unit, as a
condition given to each combination of a subject and an item does. The
check therefore leaves out an attribute that the model or the
declaration states to vary within the units, and gives both explanations
for any other. The evidence informs a declaration and never decides the
coding.

Remedies:

- `declare_scope`: Declare the two units with nested_in and id_scope, or
  as a crossing, so that the relation no longer rests on the labels
  alone.
- `nest_in_formula`: If the labels are reused within each level of the
  context column, write the random term with ‘/’ so that the IR builds a
  grouping factor whose levels are unique across the data.

References:

- 02-decisions.md, Q4.

### `structure.label_incidence`

Classifies how the labels of two grouping columns occur together in the
design sample: as identical partitions, as one column nested in the
other, fully crossed or partially crossed. It then compares the observed
relation, and the way the IR combines the two columns into grouping
factors, with the relation, ID scope and membership that the declaration
states for the units the columns label. Labels that repeat under several
outer units cannot show whether they denote one unit or several
(02-decisions.md, Q4), so the check never recodes a column.

Remedies:

- `declare_relation`: State the relation of the two units in the
  declaration, with nested_in, id_scope and membership, or as a
  crossing.
- `nest_in_formula`: Write the random term with ‘/’, as in (1 \|
  school/class), so that the IR builds a grouping factor whose levels
  are unique across the data.
- `cross_in_formula`: Use separate random terms for the two columns,
  with labels that are unique across the data, so that a unit keeps one
  random effect when it changes its parent.

References:

- 02-decisions.md, Q4.

### `structure.within_between`

For each fixed term other than the intercept and each grouping factor,
reports whether the term varies within the levels of the factor, how
many levels inform a slope for it and, for a single numeric column, its
intraclass correlation. Whether a term varies within a level is inferred
with the tolerance of 02-decisions.md (Q4), so that a few miscoded rows
do not turn a term that is constant within levels into one that varies,
and the messages say that the status was inferred from the data. A
by-factor slope for a term that does not vary within any level only
describes how the variance between levels changes with the term. Whether
such a variance is identified depends on the coding and on the number of
distinct values, and it is never a slope variance.

Remedies:

- `remove_slope`: Remove the by-factor slope of a term that does not
  vary within the factor’s levels, and model differences in variance
  between levels explicitly if they matter.
- `decompose`: Separate the within-level and between-level parts of a
  numeric predictor: add its level means over the design sample and the
  deviations from them as columns declared with derived_from, and use
  both as predictors. *Changes the estimand.*

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L1-03,
  with the verifier’s correction on coding and on the number of distinct
  values.

## Checks of tier T1

An audit runs the checks of tier T1 when its argument `outcome_access`
is ‘T1’ or ‘T2’. They read the outcome alone or by grouping factor.

| Check | Scope | Title |
|----|----|----|
| [`outcome.boundary_shares`](#outcome-boundary-shares) | model | Outcome values at the declared bounds |
| [`outcome.constant_clusters`](#outcome-constant-clusters) | grouping_factor | Levels without outcome variation |
| [`outcome.minority_events`](#outcome-minority-events) | grouping_factor_or_model | Minority events of a binary outcome |
| [`outcome.zero_shares`](#outcome-zero-shares) | grouping_factor_or_model | Zeros of a count outcome |

### `outcome.boundary_shares`

For a score with declared bounds, reports the share of rows of the
analysis sample at the lowest and at the highest possible value. A mass
at a bound compresses variance, makes residuals heteroscedastic and
turns additive effects on a latent scale into interactions on the
observed scale. The 15% cut-off is a psychometric reporting convention
for floor and ceiling effects, and the check reports it without choosing
a model. Shares within design cells relate the outcome to predictors and
belong to T2.

Remedies:

- `bounded_family`: Model a sum of item scores as binomial or
  beta-binomial with the maximum as trials, or fit an item-level model
  when item responses exist. *Changes the estimand.*
- `both_scales`: Report an interaction on both the observed and a latent
  scale, with a note that it may depend on the scale.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L3-12 and
  L7-20.

### `outcome.constant_clusters`

Counts the levels of a grouping factor within which the outcome does not
vary. For a binary outcome, as with participants at 100% accuracy, such
levels contribute almost nothing to their own random slopes, and many of
them can push the standard deviation of the random intercept towards
very large values. For other outcomes, constant levels point to floor or
ceiling effects or to errors in the data. The check reads the outcome by
grouping factor only.

Remedies:

- `report_with_variances`: Report the share of constant levels with the
  variance estimates, and treat a very large standard deviation of the
  random intercept as a consequence of these levels.
- `aggregate_binomial`: Where the design allows, model binary rows as
  binomial counts per cell with their trials, which gives the same
  estimates and comparable dispersion statistics. *Reads the outcome.*

References:

- 02-decisions.md, Q2 and Q3.

### `outcome.minority_events`

For binary and binomial outcomes, the information about effects grows
with the number of events in the minority class rather than with the
number of rows. The check reports the events and non-events in the
analysis sample, the minority count in each level of a grouping factor
and the minority events per fixed-effects column, as an index without a
cut-off. It reads the outcome by grouping factor only. A model without
grouping factors yields one finding for the model as a whole, with the
counts of the analysis sample.

It yields findings only for the family classes ‘bernoulli’ and
‘binomial’.

Remedies: none.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L3-20 and
  L3-21.

### `outcome.zero_shares`

Reports the share of zeros of a count outcome in the analysis sample and
the levels of each grouping factor in which every count is 0. Many zeros
do not by themselves indicate zero inflation, because random intercepts
already make counts zero-heavy, and a comparison with a marginal Poisson
distribution is invalid with clustering, so the check grades no finding.
A model without grouping factors yields one finding for the model as a
whole.

It yields findings only for the family class ‘poisson’.

Remedies: none.

References:

- Review catalogue (docs/design/evidence/review-catalogue.md), L3-09 and
  L3-21.

## Checks of tier T2

Only an exploratory audit at T2 runs the checks of tier T2, which relate
the outcome to the predictors.

| Check | Scope | Title |
|----|----|----|
| [`outcome.separation`](#outcome-separation) | model | Separation of a binary outcome by the fixed effects |

### `outcome.separation`

Tests by linear programming whether the fixed-effects columns separate
the events from the non-events completely or quasi-completely, in which
case the maximum-likelihood estimates of the fixed effects diverge
(Albert & Anderson, 1984), with random effects as without them. An all-0
or all-1 cell is neither necessary nor sufficient for separation, which
depends only on the column space of the fixed effects, so the verdict
does not change with the coding. The programs run in an external solver,
lpSolve in R and HiGHS through scipy in Python, with the settings stated
below. Each solution is verified in double arithmetic before the verdict
is decided, so that both packages decide on the same verified
quantities, and the range of each coefficient over the optimal face is
reported, because different solvers can return different optimal
vertices. The check relates the outcome to the predictors, so Stream B
runs it only in its exploratory mode (02-decisions.md, Q2 and Q3).

It yields findings only for the family classes ‘bernoulli’ and
‘binomial’.

Remedies:

- `merge_levels`: Merge sparse levels or remove the interaction that
  creates the separation, if this was declared as a contingency before
  the outcome was seen. *Changes the estimand.*
- `penalised_estimation`: Use penalised or Bayesian estimation with
  weakly informative priors on the fixed effects, and report
  likelihood-ratio tests or profile intervals for the affected terms
  rather than Wald tests.

References:

- Albert, A., & Anderson, J. A. (1984). On the existence of maximum
  likelihood estimates in logistic regression models. Biometrika, 71(1),
  1-10. <https://doi.org/10.1093/biomet/71.1.1>
- Santner, T. J., & Duffy, D. E. (1986). A note on A. Albert and J. A.
  Anderson’s conditions for the existence of maximum likelihood
  estimates in logistic regression models. Biometrika, 73(3), 755-758.
  <https://doi.org/10.1093/biomet/73.3.755>
- Albert and Anderson (1984) prove the result for logistic regression.
  In a model with random effects, the likelihood conditional on any
  value of the random effects increases monotonically along a separating
  direction of the fixed effects, and so does its integral over the
  random effects, so the estimates of the fixed effects diverge there
  too.
- Konis, K. (2007). Linear programming algorithms for detecting
  separated data in binary logistic regression models \[Doctoral thesis,
  University of Oxford\]. Oxford University Research Archive.
  <https://ora.ox.ac.uk/objects/uuid:8f9ee0d0-d78e-4101-9ab4-f9cbceed2a2a>
- 02-decisions.md, Q2.
