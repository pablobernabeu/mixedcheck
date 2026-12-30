# Describe a plan in plain words

States a plan in plain words for a reader with little or moderate
statistical training. It covers the model and its fixed effects, the
groupings, the random effects of each rung, the rule that chooses
between the rungs and the engines that can express them. It reads the
plan alone, never the data, and states nothing about the study that the
plan does not record.

## Usage

``` r
describe_plan(plan)
```

## Arguments

- plan:

  A plan, as
  [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  accepts it.

## Value

The text, a character string of lines that each end with a line feed,
with an empty line between its title, headings, paragraphs and lists.

## Details

Both packages write the same text for the same plan, wrapped at spaces
into lines of at most 72 characters.
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
states the same plan with its hashes and formulas, as a preregistration
needs them, and
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
draws its random effects.

## Errors

The errors of
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md).

## See also

Other plans:
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md),
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md),
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)

## Examples

``` r
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
cat(describe_plan(plan))
#> The plan in plain language
#> 
#> This description is written from the plan alone, and it says nothing
#> about the study that the plan does not record. The plan sets out a
#> sequence of models, called rungs, that share the fixed effects and
#> differ only in their random effects. Rung 0 has the most random effects,
#> and each later rung is a little simpler. The plan is marked as not for
#> preregistration, as every plan written by a 0.x release of mixedcheck
#> is. The plan records that the outcome had not been read when the plan
#> was made.
#> 
#> Fixed effects
#> 
#> The model is a linear mixed-effects model of the Gaussian family, which
#> treats the outcome as normally distributed around its prediction. No
#> family was given, so the plan uses the Gaussian family, the default. The
#> outcome is 'y'. The model estimates an intercept and the effect of
#> 'cond'. The categorical predictor 'cond', with the levels 'a' and 'b',
#> enters the model as one column that compares 'b' with its reference
#> level 'a', by treatment (dummy) coding.
#> 
#> Groups
#> 
#> The observations are grouped by 'subject' (16 groups) and 'item' (12
#> groups). Observations in the same group may be more alike than
#> observations in different groups, and random effects can allow for this.
#> The fixed effects describe a typical group, one whose random effects are
#> all zero.
#> 
#> For 'subject', 15 degrees of freedom remain between the groups: the
#> number of groups less one for each independent combination of the
#> fixed-effects columns, the intercept included, that does not vary within
#> them.
#> 
#> For 'item', 11 degrees of freedom remain between the groups: the number
#> of groups less one for each independent combination of the fixed-effects
#> columns, the intercept included, that does not vary within them.
#> 
#> Random effects of rung 0
#> 
#> The plan starts from the most complex random effects that the design
#> implies: for each grouping, a random intercept and a random slope of
#> each fixed effect whose variables all vary within its groups. A random
#> intercept lets the average level of 'y' differ between the groups, and a
#> random slope lets the effect of a predictor differ between them. Where a
#> grouping has several random effects, the model also estimates the
#> correlations between them, that is, whether groups that differ in one
#> tend to differ in the others. Rung 0 keeps those that the design holds
#> enough information to estimate:
#> 
#> - For 'subject': a random intercept and a random slope of 'cond', and
#>   the correlation between them.
#> - For 'item': a random intercept and a random slope of 'cond', and the
#>   correlation between them.
#> 
#> Simpler models
#> 
#> Each later rung is a simpler model that makes one change to the rung
#> before it, in an order that the plan fixes before any model is fitted:
#> 
#> - Rung 1: the model no longer estimates the correlations between the
#>   random effects for 'subject', and treats them as unrelated.
#> - Rung 2: the model no longer estimates the correlations between the
#>   random effects for 'item', and treats them as unrelated.
#> - Rung 3: the random slope of 'cond' for 'subject' is removed.
#> - Rung 4: the random slope of 'cond' for 'item' is removed.
#> 
#> The declaration names no focal estimand for this model, so no random
#> effect is protected and no rule chooses between the rungs. The rungs are
#> simpler models to compare, and every rung keeps the random intercept of
#> each grouping of rung 0.
#> 
#> Engines
#> 
#> An engine is the software that fits the models, and it can express a
#> rung when it can fit that model as the plan writes it. lme4 2.1-0 (R)
#> can express every rung. Whether the data can estimate a model is known
#> only when it is fitted.
#> 
#> This description belongs to the plan with the design-plan hash
#> sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff,
#> whose formal text, written by preregistration_text(), gives the formula
#> of every rung.
```
