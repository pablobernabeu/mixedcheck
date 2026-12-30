# Build the plan of a design

Builds the plan of a design without reading the outcome: the family of
the model, the design-implied ceiling of each grouping factor, its
identifiability verdict, an outcome-free ladder of nested rungs with its
protected set, the stopping rule, the terminal state, the design-plan
hash and an execution binding for lme4 and one for brms, each when its
engine is installed.

## Usage

``` r
design_plan(
  data,
  formula,
  declaration = NULL,
  family = NULL,
  coding = NULL,
  weights = NULL,
  sample_columns = NULL,
  rule = "localised_backoff",
  terminal = "no_confirmatory_model",
  outcome_access = "T0"
)
```

## Arguments

- data:

  A data frame or the path of a CSV file. It must hold the columns that
  the formula reads. No value of the outcome enters the plan, so a plan
  made before the data are collected can use a column of missing values.
  The data are still read as
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  reads them, so the outcome column must hold numbers, strings or
  logical values and, when the declaration lists its categories, only
  those. R's [`write.csv()`](https://rdrr.io/r/utils/write.table.html)
  writes a missing value as 'NA' unless told otherwise, and without a
  table block the reader takes 'NA' as text. A numeric column with a
  missing value then becomes a column of strings and enters the model as
  a categorical predictor. Write such files with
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
  that the declared measurement of the response implies, or 'gaussian'.
  The plan takes the default link of the family, as Details sets out.

- coding, weights, sample_columns:

  The coding, weights and sample columns of the model, as
  [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  takes them.

- rule:

  The stopping rule that will choose the confirmatory rung among the
  fitted rungs, recorded in the plan with its version. This release
  records the rule and fits no model. 'localised_backoff', the default,
  steps to the next rung when a rung does not converge. When a
  zero-variance direction of a rung's random effects involves
  unprotected terms alone, it steps to the next rung that drops those
  terms, and otherwise it keeps the rung. 'protected_lrt' steps to the
  next rung for as long as the likelihood-ratio test of a rung against
  the next is not significant at alpha 0.2 (Matuschek et al., 2017), and
  'no_reduction' keeps rung 0. No rule goes past the protected rung.
  Without a focal estimand, the plan has no rule, and the argument is
  ignored.

- terminal:

  The terminal state for when the protected rung fails:
  'no_confirmatory_model' or 'cluster_robust_cr2', which needs a linear
  mixed model with nested grouping factors and clusters on the factor
  that holds all the others. Without a focal estimand, the plan has no
  terminal state, and the argument is ignored.

- outcome_access:

  The highest tier at which the outcome had been read when the plan is
  made: 'T0' for a plan made outcome-blind, and 'T1' or 'T2' for one
  made after outcome inspection, which the plan records.

## Value

The plan, invisibly, a named list in the form that
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns in the hashable profile, which
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
accepts. Its members are `plan_version`, `created`, `language`,
`versions`, `outcome_access`, `for_preregistration`, `design`,
`design_plan_hash`, `ceiling`, `verdicts` and `bindings`, and
`rule_evidence` when the plan has a stopping rule, as the [plan
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#plan-version-01)
defines them. The design-plan hash covers `design` alone. Write the plan
with `writeBin(canonical_bytes(plan, "hashable"), path)`.

## Details

The formula gives the fixed part and the grouping factors. The random
slopes it writes are ignored, with any variable that they alone hold,
since the ceiling of each grouping factor is derived from the design:
its random intercept and a correlated slope for every fixed term all of
whose variables vary within the factor (Barr et al., 2013). A variable
varies within a factor unless its value is the same within the levels of
the factor for at least the share of rows that the parameter agreement
of structure.within_between gives, pooled over the levels with two rows
or more, and either every level has a single value or at least two
levels differ in their most frequent value. A level that an assignment
of the declaration declares for the unit of the factor takes precedence.
Every categorical predictor is frozen as numeric contrast columns, with
the contrast and reference level of `coding`, and every rung reads the
columns of the ceiling as its sample columns, so that all rungs share
one design sample. Contrasts cannot stand in for the cell means of a
factor, so the fixed part needs the intercept and the lower-order terms
of its interactions: write `group * cond` for `group/cond`, which has
the same fitted values, and `cond` for `0 + cond`.

Rung 0 is the ceiling restricted to identifiable terms: the random
intercepts and then the slopes are added one at a time, in the order of
the intermediate representation (IR) of the model, and each is kept
unless identifiability.gram_rank finds the model with it not identified.
For a family other than 'gaussian', the check can establish only a
necessary condition, and a term that meets it, with the verdict
'necessary_condition_met', is kept. The ladder then simplifies
correlations before it removes variances, one grouping factor at a time
in the order of the IR: a categorical slope of three or more levels
becomes the complex random intercepts `(1 | g) + (1 | g:f)`, and the
rest of the block becomes uncorrelated terms, as `||` writes them. It
then drops the unprotected slopes, higher-order terms before their
marginal terms, and last the unprotected random intercepts of factors
that have no slope left, one step for each rung. A rung that is not
identified is left out. The last rung is the protected rung.

The protected set comes from the declaration. It holds the random
intercept of every grouping factor whose columns are the label columns
of a declared unit, with the reason randomisation_unit for the unit of a
randomised assignment and replication_unit otherwise. For each focal
estimand and each grouping factor that is a declared unit, it also holds
the slope of the variables of the estimand's term that vary within the
factor. The reason is focal_slope for a main effect,
focal_interaction_slope for an interaction all of whose variables vary
within the factor and cross_level_interaction_slope for the lower-level
part of an interaction in which some variable crosses levels. Nothing is
protected for a grouping factor that is not a declared unit. A focal
estimand counts when its outcome, the one it names or the one declared
outcome, is the response of the formula. Without one, the ladder is
exploratory: it has no protected set, rule or terminal state and drops
slopes only. A warning says so when every focal estimand of the
declaration concerns another outcome. A declaration with focal estimands
must be a minimal declaration
([declarations.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md)).

The design section of the plan, which the design-plan hash covers, holds
the family of the model with its default link and its source: `family`
when it is given, otherwise the family that the declared measurement of
the response implies, 'binomial' for 'binary' and 'binomial', 'poisson'
for 'count' and 'cumulative' for 'ordinal', and otherwise 'gaussian'. A
measurement that the declaration marks as inferred does not count. Each
family has one link, which no argument changes: 'identity' for
'gaussian', 'logit' for 'binomial', 'beta' and 'cumulative', 'log' for
'poisson' and 'negative_binomial', 'inverse' for 'gamma' and '1/mu^2'
for 'inverse_gaussian'. The section also holds every IR. In each IR, a
'mean' centring holds its rule and significant digits, as before the
data are seen, and not the constant computed from them, since a plan is
a document to share
([documents.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md),
inputs). The counts of the ceiling are those that a shareable audit of
the ceiling writes, and a count that the privacy filter suppresses is
written as `{"below": k}` or `{"suppressed": detail}`.

The binding for lme4 names the function that fits the family: `lmer()`
for 'gaussian', `glmer()` for 'binomial', 'poisson', 'gamma' and
'inverse_gaussian', with the family argument it takes, such as
`binomial(link = "logit")`, and `glmer.nb()` for 'negative_binomial'.
Each rung is encoded as an lme4 formula, whose left-hand side is
`log(y)` for a response written with log(), `cbind(y, n - y)` for a
response with trials and `I(y == level)` for one with an event level.
The lme4 formula does not write the weights of a plan with weights,
which lme4 takes as the argument `weights` of the function that the
binding names. lme4 fits neither the beta nor the cumulative family, and
takes a response with trials for the binomial family alone, so in these
cases no rung is available to it.

The binding for brms follows the one for lme4. It names the function
`brm()` with the brms family that matches the family and link of the
plan, such as `bernoulli(link = "logit")` for a binomial response
without trials. Since the plan records no priors, the binding states
that brms keeps its default priors, and its sampler, the No-U-Turn
Sampler (NUTS), keeps its default settings. Each rung is encoded as a
brms formula, written as the lme4 formula is, except that the trials and
the weights follow the response after '\|', as in
`y | trials(n) + weights(w)`. Since brms accepts only names that
[`make.names()`](https://rdrr.io/r/base/make.names.html) leaves
unchanged, the formula renames every other name, writing the column
`cond[b]` as `cond.b.`, for example. The binding's member `names`
records each new name, under which the column is given to `brm()`. The
brms formula leaves out the fixed-effects columns that depend on earlier
ones, as a combination of levels without rows gives, which lme4 drops by
itself. No rung is available to brms for a plan with weights of the
family gaussian, gamma or inverse_gaussian, since the weights of brms
multiply the log-likelihood of a row, as copies of the row do, and are
not precision weights. None is available either for a response with
trials or an event level outside the binomial family, which brms
refuses.

The plan records the time at which it was made. When the environment
variable MIXEDCHECK_TIME is set, as for
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
the plan records that time instead, so that it can be made again byte
for byte.

## Errors

A plan that cannot be built gives an error of class `mixedcheck_error`
with one issue:

- The errors of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  for its inputs.

- The issues of a declaration with focal estimands that is not a minimal
  declaration.

- E7315 for a formula without a random term.

- E7320 for a fixed part that lacks the intercept or a term that the
  contrasts of a categorical predictor need, as `freq/prime` lacks
  `prime` and `0 + cond` the intercept. The plan codes every factor by
  its contrasts, so it would leave columns of such a model out.

- E7314 for a focal estimand whose term is not a fixed term.

- E7316 for the unit of a randomised assignment that is not a grouping
  factor of the formula, other than the declared observation unit when
  each row of the data is one member of it.

- E7322 for a focal term whose columns are all 0 or depend on those of
  the other fixed effects, whatever their order. A warning names the
  columns that the engines leave out of a plan because they are 0 or
  depend on earlier ones.

- E7311 for a protected term that cannot enter rung 0.

- E7312 when the declaration protects no random term.

- E7317 when no random intercept is identified.

- E7313 when identifiability.gram_rank is not available.

- E7309 for cluster_robust_cr2 without nested grouping factors, and
  E7321 for it with a family other than 'gaussian'.

## References

Barr, D. J., Levy, R., Scheepers, C., & Tily, H. J. (2013). Random
effects structure for confirmatory hypothesis testing: Keep it maximal.
*Journal of Memory and Language, 68*(3), 255-278.
[doi:10.1016/j.jml.2012.11.001](https://doi.org/10.1016/j.jml.2012.11.001)

Matuschek, H., Kliegl, R., Vasishth, S., Baayen, H., & Bates, D. (2017).
Balancing Type I error and power in linear mixed models. *Journal of
Memory and Language, 94*, 305-315.
[doi:10.1016/j.jml.2017.01.001](https://doi.org/10.1016/j.jml.2017.01.001)

## See also

Other plans:
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md),
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md),
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md),
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)

## Examples

``` r
# Fixture Z05N of the pathology zoo: a slope of a predictor that varies
# within subjects.
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
plan$design_plan_hash
#> [1] "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff"
plan$design$family
#> $link
#> [1] "identity"
#> 
#> $name
#> [1] "gaussian"
#> 
#> $source
#> [1] "default"
#> 
cat(preregistration_text(plan))
#> Analysis plan
#> 
#> Design-plan hash: sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff
#> Plan version 0.1.0, written by mixedcheck 0.1.1 (R) with registry 0.1.0, schemas 0.1.0 and canonicaliser 0.1.0.
#> This plan is not for preregistration: plans written by 0.x releases are not, until the plan schema and the canonicaliser carry versions that later releases can verify.
#> The plan was frozen without reading the outcome (T0).
#> Declaration hash: sha256:fb9552d6bbc3fb6b0dcd0db18d7f01b7d118909dac9d2a8e5fb2e365ef95e6b6
#> Family: gaussian, with the link identity, the default when no family is given.
#> Coding of 'cond': treatment contrasts against the reference level 'a', one numeric column for each other level in every formula below.
#> 
#> Ceiling
#> 
#> The design-implied ceiling is y ~ 1 + cond + (1 + cond | subject) + (1 + cond | item), and its identifiability verdict is identified.
#> Grouping factor 'subject': 16 levels, 15 degrees of freedom between levels and a number of informative groups that the privacy filter withholds (secondary) behind '1 + cond | subject'.
#> Grouping factor 'item': 12 levels, 11 degrees of freedom between levels and 12 informative groups behind '1 + cond | item'.
#> 
#> Ladder (exploratory)
#> 
#> Rung 0: y ~ 1 + cond + (1 + cond | subject) + (1 + cond | item) (identified).
#> Rung 1, decorrelating '1 + cond | subject': y ~ 1 + cond + (1 | subject) + (0 + cond | subject) + (1 + cond | item) (identified).
#> Rung 2, decorrelating '1 + cond | item': y ~ 1 + cond + (1 | subject) + (0 + cond | subject) + (1 | item) + (0 + cond | item) (identified).
#> Rung 3, dropping '0 + cond | subject': y ~ 1 + cond + (1 | subject) + (1 | item) + (0 + cond | item) (identified).
#> Rung 4, dropping '0 + cond | item': y ~ 1 + cond + (1 | subject) + (1 | item) (identified).
#> 
#> Without a focal estimand for this model, the protected set cannot be defined, so the ladder is exploratory and no stopping rule is executed.
#> 
#> Execution bindings
#> 
#> lme4 2.1-0 (R), lmer: sha256:1a8c99e30c26c9d5f431e17859007770adaeed2ff8446999d2d03034a1e0c8e9
```
