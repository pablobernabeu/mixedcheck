# Write the preregistration text of a plan

Writes the text that states a plan in words. The text gives the hashes
of the plan, the outcome access when it was frozen, the family of the
model with its link, any weights and the coding of each categorical
predictor. It then gives the ceiling with its counts, every rung of the
ladder with the step that leads to it, the protected set, the stopping
rule, the terminal state and each execution binding with its hash. Both
packages write the same text for the same plan. Plans written by 0.x
releases are not for preregistration, and the text says so.
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
states the same plan in plain words for a wider readership.

## Usage

``` r
preregistration_text(plan)
```

## Arguments

- plan:

  A plan, as
  [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  accepts it.

## Value

The text, a character string of lines that each end with a line feed.

## Errors

The errors of
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md).

## See also

Other plans:
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md),
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md),
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)

## Examples

``` r
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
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
