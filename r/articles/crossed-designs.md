# Crossed designs: subjects and items

In a crossed design, every participant responds to many items and every
item is seen by many participants, so neither factor is nested in the
other. The conclusions of such a study should extend to other
participants and to other items, so both are grouping factors of the
model, each with random effects of its own. This guide plans and audits
a priming experiment with counterbalanced lists, a common design of this
kind. The guide [Get
started](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.md)
introduces the functions used here, and the
[glossary](https://pablobernabeu.github.io/mixedcheck/r/articles/glossary.html)
defines the terms. The [Python version of this
guide](https://pablobernabeu.github.io/mixedcheck/python/crossed-designs/)
follows the same steps.

``` r

library(mixedcheck)
key <- paste(sprintf("%02x", 0:31), collapse = "")
# Keeps the findings of a results object for which keep() is TRUE.
only <- function(results, keep) {
  results$document$findings <- Filter(keep, results$document$findings)
  results
}
```

The audits below take the fixed commitment key `key`, so that the guide
gives the same commitments each time it runs. Anyone who knows a key can
test guesses about the data against the commitments made under it. This
key is public, so a real analysis keeps its key private and either lets
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
create it or takes the member `key` of the list that
[`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
returns. The helper `only()` keeps the findings of interest.

## The experiment

Twenty-four participants each respond to 16 target words. Each target
follows a prime that is related or unrelated to it, and two
counterbalancing lists decide which. In list A, the odd-numbered items
are related, and in list B, the even-numbered ones. The lists are
allocated to participants at random, and in the layout below, list A
fell to the participants with an odd number. Each participant therefore
sees every item once, half of them related, and each item is seen
related by half the participants and unrelated by the others. The
frequency of each target word, `freq`, is a property of the item, and
the outcome is the response time, which is still empty.

``` r

priming <- expand.grid(item = sprintf("i%02d", 1:16), subject = sprintf("s%02d", 1:24),
                       stringsAsFactors = FALSE)[, c("subject", "item")]
subject_number <- as.integer(substring(priming$subject, 2))
item_number <- as.integer(substring(priming$item, 2))
priming$list <- ifelse(subject_number %% 2 == 1, "A", "B")
priming$cond <- ifelse((item_number %% 2 == 1) == (priming$list == "A"),
                       "related", "unrelated")
frequency <- c(2.1, 3.4, 1.8, 4.0, 2.7, 3.1, 1.5, 3.8,
               2.2, 2.9, 4.3, 1.9, 3.6, 2.4, 3.0, 2.6)
priming$freq <- frequency[item_number]
priming$rt <- NA_real_
head(priming, 3)
```

      subject item list      cond freq rt
    1     s01  i01    A   related  2.1 NA
    2     s01  i02    A unrelated  3.4 NA
    3     s01  i03    A   related  1.8 NA

``` r

table(priming$cond, priming$list)
```

               
                 A  B
      related   96 96
      unrelated 96 96

## Drafting a declaration from the data

The model will relate the logarithm of the response time to the
condition and the word frequency, with participants and items as crossed
grouping factors. The formula below also writes a random intercept for
each combination of a participant and an item.

``` r

formula <- "log(rt) ~ cond + freq + (1 | subject) + (1 | item) + (1 | subject:item)"
draft <- draft_design(priming, formula)
jsonlite::toJSON(draft[c("units", "crossings", "observation")],
                 auto_unbox = TRUE, pretty = TRUE)
```

    {
      "units": [
        {
          "columns": [
            "subject"
          ],
          "name": "subject"
        },
        {
          "columns": [
            "item"
          ],
          "name": "item"
        }
      ],
      "crossings": [
        {
          "units": [
            "subject",
            "item"
          ]
        }
      ],
      "observation": {
        "key": [
          "subject",
          "item"
        ]
      }
    } 

The draft finds that participants and items are crossed, since each
participant meets several items and each item several participants. It
also finds that the participant and the item together identify every
row, and it proposes them as the observation key.

## Declaring the design

The declaration adds what the draft cannot infer, such as the roles of
the units, how the condition was assigned and which effect the study is
about.

``` r

design <- declaration(
  units = list(
    declare_unit("subject", "subject", role = "participant"),
    declare_unit("item", "item", role = "item")
  ),
  crossings = list(declare_crossing(c("subject", "item"), list_column = "list")),
  observation = declare_observation(key = c("subject", "item")),
  assignment = list(
    declare_assignment("cond", "subject", randomised = TRUE, level = "within_unit")
  ),
  variables = list(
    rt = declare_variable("outcome", measurement = "positive_duration"),
    cond = declare_variable("assigned"),
    freq = declare_variable("baseline_covariate", measurement = "continuous")
  ),
  estimands = list(declare_estimand("priming", "cond", kind = "total_effect")),
  features = c("crossed_experiment", "counterbalanced", "trial_level"),
  goal = "confirmatory"
)
```

The crossing names the column that holds the counterbalancing list. The
condition was assigned within participants, through the random
allocation of the lists, and word frequency is a covariate of the items
that the assignment cannot affect. A row is one trial of a participant
on an item. Trials are not a declared unit, so the observation names a
key and no unit. The features record a crossed experiment,
counterbalanced lists and one row for each trial.

## Auditing the formula as written

An audit of the formula as written, before any plan is made, shows a
problem with it.

``` r

as_written <- audit(priming, formula, design, key = key)
only(as_written, function(f) !identical(f$status$finding$value, "consistent"))
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    identifiability.gram_rank: consequential. The design does not identify the covariance parameters of the random part: the Gram matrix of their bases has rank 3 for 4 parameters. Parameters that the fixed effects absorb: none. Parameters that cannot be separated from one another: '1 | subject:item: var((Intercept))' and 'residual'.
    identifiability.residual_confounding (factor 'subject:item', term '1 | subject:item'): consequential. Each combination of a level of 'subject:item' and a cell of '1 | subject:item' has one row, so the random effects of '1 | subject:item' are confounded with the residual and not identified.
    structure.cluster_sizes (factor 'subject:item'): consequential. Every level of 'subject:item' has one row, so its random intercept duplicates the residual and the two variances are not separately identified.

Each participant sees each item once, so every combination of a
participant and an item has one row. The random intercept of
`subject:item` then duplicates the residual, and the two variances
cannot be told apart. The problem shows in three checks, which look at
the rank of the Gram matrix of the covariance parameters, at the
confounding of the term with the residual and at the sizes of the levels
of `subject:item`.

## The plan

[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
takes its grouping factors from the formula as written, `subject:item`
included, and derives the random effects of each factor from the design.

``` r

plan <- design_plan(priming, formula, design)
cat(preregistration_text(plan))
```

    Analysis plan

    Design-plan hash: sha256:f2b0b639efd2106b9e4aa9b23c4794ee6076c65b27383de707aa086fd1b9361c
    Plan version 0.1.0, written by mixedcheck 0.1.1 (R) with registry 0.1.0, schemas 0.1.0 and canonicaliser 0.1.0.
    This plan is not for preregistration: plans written by 0.x releases are not, until the plan schema and the canonicaliser carry versions that later releases can verify.
    The plan was frozen without reading the outcome (T0).
    Declaration hash: sha256:0bd08b0bfc658b28d6749e174107acab3ad81010a791e39e01a608e6656dd58e
    Family: gaussian, with the link identity, the default when no family is given.
    Coding of 'cond': treatment contrasts against the reference level 'related', one numeric column for each other level in every formula below.

    Ceiling

    The design-implied ceiling is log(rt) ~ 1 + cond + freq + (1 + cond + freq | subject) + (1 + cond | item) + (1 | subject:item), and its identifiability verdict is not_identified.
    Grouping factor 'subject': 24 levels, 23 degrees of freedom between levels and a number of informative groups that the privacy filter withholds (secondary) behind '1 + cond + freq | subject'.
    Grouping factor 'item': 16 levels, 14 degrees of freedom between levels and 16 informative groups behind '1 + cond | item'.
    Grouping factor 'subject:item': 384 levels, 381 degrees of freedom between levels and a number of informative groups that the privacy filter withholds (secondary) behind '1 | subject:item'.
    Left out of rung 0 as not identifiable: '1 | subject:item'.

    Ladder (protected)

    Rung 0: log(rt) ~ 1 + cond + freq + (1 + cond + freq | subject) + (1 + cond | item) (identified).
    Rung 1, decorrelating '1 + cond + freq | subject': log(rt) ~ 1 + cond + freq + (1 | subject) + (0 + cond | subject) + (0 + freq | subject) + (1 + cond | item) (identified).
    Rung 2, decorrelating '1 + cond | item': log(rt) ~ 1 + cond + freq + (1 | subject) + (0 + cond | subject) + (0 + freq | subject) + (1 | item) + (0 + cond | item) (identified).
    Rung 3, dropping '0 + freq | subject': log(rt) ~ 1 + cond + freq + (1 | subject) + (0 + cond | subject) + (1 | item) + (0 + cond | item) (identified).
    The ladder never removes the protected set: the random intercept by 'subject' (randomisation unit), the random intercept by 'item' (replication unit), the slope of 'cond' by 'subject' (focal slope) and the slope of 'cond' by 'item' (focal slope).
    Rung 3 is the protected rung.

    Stopping rule and terminal state

    The confirmatory model is the rung that the stopping rule localised_backoff, version 1, selects from this ladder.
    The operating characteristics of the rule are known only for simulated conditions until its validation study has run.
    If the protected rung fails, the analysis ends in the terminal state no confirmatory model, which reports the failure.
    The selected rung is reported with the protected rung and the adjacent rung as pre-declared sensitivity analyses.

    Execution bindings

    lme4 2.1-0 (R), lmer: sha256:8005c33741ba6a51683a7c37420c84008681fccb1c1a8d5e89bfaf1799cba946

As in ‘Get started’, no family is given, so the plan takes the Gaussian
family by default. Its line ‘Coding of’ states that `cond` enters every
formula as one numeric column, which contrasts ‘unrelated’ with the
reference level ‘related’.

The ceiling gives the participants correlated slopes of the condition
and of word frequency, which both vary within participants. It gives the
items a slope of the condition alone, since the frequency of a word does
not vary within the word. With the intercept of `subject:item`, the
ceiling is not identified, and rung 0 leaves that term out and keeps the
rest. The participants leave 23 degrees of freedom between them once the
intercept is taken out, and the items leave 14 once the intercept and
word frequency, which is constant within items, are taken out.

The ladder decorrelates the terms of the participants and then those of
the items, and it drops the slope of word frequency by participant. The
protected set holds the random intercepts of both factors and the slopes
of the condition by each of them. The slopes are protected because the
priming effect is focal and varies within both participants and items. A
test of the effect without them would ignore how the effect varies over
participants or over items, so its conclusions would not extend beyond
the participants and the words of the study. The random intercept of the
participants is protected as that of the randomisation unit, since the
lists were allocated to participants at random, and the random intercept
of the items as that of a unit of replication.

An audit of rung 0 against the plan finds every check consistent, as the
count of the statuses of its findings shows. Its checks of
identifiability show that the design identifies all 10 covariance
parameters, 6 for the participants, 3 for the items and the residual
variance.

``` r

rung_0 <- "log(rt) ~ 1 + cond + freq + (1 + cond + freq | subject) + (1 + cond | item)"
results <- audit(priming, rung_0, design, plan = plan, key = key)
statuses <- vapply(results$document$findings, function(f) {
  if (is.null(f$status$finding)) "not available" else f$status$finding$value
}, "")
table(statuses)
```

    statuses
    consistent 
            24 

``` r

only(results, function(f) startsWith(f$check, "identifiability."))
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    identifiability.df_budget (factor 'item'): consistent. 'item' has 16 levels and 14 degrees of freedom between levels after the fixed effects.
    identifiability.df_budget (factor 'subject'): consistent. 'subject' has 24 levels and 23 degrees of freedom between levels after the fixed effects.
    identifiability.gram_rank: consistent. The design identifies every covariance parameter, the residual variance included (10 in all).
    identifiability.levels_vs_dimension (factor 'item', term '1 + cond | item'): consistent. In 16 of the 16 levels of 'item', all columns of '1 + cond | item' vary, and the term has 2 random effects for each level.
    identifiability.levels_vs_dimension (factor 'subject', term '1 + cond + freq | subject'): consistent. '1 + cond + freq | subject' has fewer random effects for each level of 'subject' than the levels in which all its columns vary.
    identifiability.residual_confounding (factor 'item', term '1 + cond | item'): consistent. Combinations of a level of 'item' and a cell of '1 + cond | item' that have two or more rows: 32 of 32.

## The plan in plain language

[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
states the plan in plain words. It says, for instance, that rung 0
leaves out any random effect for the combinations of ‘subject’ and
‘item’, which the design holds too little information to estimate. It
also explains why the items have no slope of `freq`.

``` r

cat(describe_plan(plan))
```

    The plan in plain language

    This description is written from the plan alone, and it says nothing
    about the study that the plan does not record. The plan sets out a
    sequence of models, called rungs, that share the fixed effects and
    differ only in their random effects. Rung 0 has the most random effects,
    and each later rung is a little simpler. The plan is marked as not for
    preregistration, as every plan written by a 0.x release of mixedcheck
    is. The plan records that the outcome had not been read when the plan
    was made.

    Fixed effects

    The model is a linear mixed-effects model of the Gaussian family, which
    treats the outcome as normally distributed around its prediction. No
    family was given, so the plan uses the Gaussian family, the default. The
    outcome is the natural logarithm of 'rt'. The model estimates an
    intercept and the effects of 'cond' and 'freq'. The categorical
    predictor 'cond', with the levels 'related' and 'unrelated', enters the
    model as one column that compares 'unrelated' with its reference level
    'related', by treatment (dummy) coding.

    Groups

    The observations are grouped by 'subject' (24 groups), 'item' (16
    groups) and the combinations of 'subject' and 'item' ('subject:item',
    384 groups). Each combination of 'subject' and 'item' belongs to one
    group of 'subject' and one group of 'item'. Observations in the same
    group may be more alike than observations in different groups, and
    random effects can allow for this. The fixed effects describe a typical
    group, one whose random effects are all zero.

    For 'subject', 23 degrees of freedom remain between the groups: the
    number of groups less one for each independent combination of the
    fixed-effects columns, the intercept included, that does not vary within
    them.

    For 'item', 14 degrees of freedom remain between the groups: the number
    of groups less one for each independent combination of the fixed-effects
    columns, the intercept included, that does not vary within them. The
    effect of a predictor that does not vary within these groups, such as
    'freq', can be estimated only from the differences between the groups,
    so these degrees of freedom limit its precision.

    Random effects of rung 0

    The plan starts from the most complex random effects that the design
    implies: for each grouping, a random intercept and a random slope of
    each fixed effect whose variables all vary within its groups. A random
    intercept lets the average level of the natural logarithm of 'rt' differ
    between the groups, and a random slope lets the effect of a predictor
    differ between them. Where a grouping has several random effects, the
    model also estimates the correlations between them, that is, whether
    groups that differ in one tend to differ in the others. Rung 0 keeps
    those that the design holds enough information to estimate:

    - For 'subject': a random intercept and random slopes of 'cond' and
      'freq', and the correlations between them.
    - For 'item': a random intercept and a random slope of 'cond', and the
      correlation between them.

    Rung 0 leaves out any random effect for the combinations of 'subject'
    and 'item', because this design cannot determine every parameter of rung
    0 with it added. There is no random slope of 'freq' for 'item', because
    the plan treats 'freq' as constant within these groups, so the data
    cannot show whether its effect differs between them.

    Simpler models

    Each later rung is a simpler model that makes one change to the rung
    before it, in an order that the plan fixes before any model is fitted:

    - Rung 1: the model no longer estimates the correlations between the
      random effects for 'subject', and treats them as unrelated.
    - Rung 2: the model no longer estimates the correlations between the
      random effects for 'item', and treats them as unrelated.
    - Rung 3: the random slope of 'freq' for 'subject' is removed.

    Rung 3, the simplest model that the plan allows, is the protected rung.
    A focal estimand is a quantity that the study sets out to estimate. No
    rung removes these random effects:

    - The random intercept for 'subject', because the declaration names
      these groups as the units of a randomised assignment.
    - The random intercept for 'item', because the declaration names these
      groups as one of the study's units.
    - The random slope of 'cond' for 'subject', because the declaration
      names a focal estimand for 'cond', and 'cond' varies within these
      groups.
    - The random slope of 'cond' for 'item', because the declaration names a
      focal estimand for 'cond', and 'cond' varies within these groups.

    A rule fixed in advance, 'localised_backoff' (version 1), chooses the
    rung for the confirmatory analysis. It starts at rung 0 and moves to the
    next rung when a fit does not converge. When a fit finds no variation
    between the groups in random effects that the plan does not protect, it
    moves to the next rung that removes them, and otherwise it keeps the
    rung. It never moves past the protected rung. How well the rule works is
    known only from simulations until its validation study has run. If even
    the protected rung cannot be estimated, no confirmatory model is
    reported.

    Engines

    An engine is the software that fits the models, and it can express a
    rung when it can fit that model as the plan writes it. lme4 2.1-0 (R)
    can express every rung. Whether the data can estimate a model is known
    only when it is fitted.

    This description belongs to the plan with the design-plan hash
    sha256:f2b0b639efd2106b9e4aa9b23c4794ee6076c65b27383de707aa086fd1b9361c,
    whose formal text, written by preregistration_text(), gives the formula
    of every rung.

In the plot of the random effects, the random intercept of
`subject:item` is marked as excluded, left out of rung 0. A term that
the plan treats as constant within the groups of a factor, such as
`freq` within the items, has no random slope there.

``` r

plot_plan(plan)
```

![Random effects of rung 0 for 'subject', 'item' and 'subject:item'.
Rung 0 holds the intercepts and the slopes of 'cond' for 'subject' and
'item', framed as protected, and the slope of 'freq' for 'subject'. The
intercept of 'subject:item' is excluded, left out of rung 0, and 'cond'
and 'freq' are constant within 'subject:item'. The term 'freq' is also
constant within
'item'.](crossed-designs_files/figure-html/plan-rung-0-1.png)

The ladder plot shows the protected intercepts and slopes of the
condition in every rung, and a row for each engine marks the rungs that
the engine can express, as the next section discusses.

``` r

plot_plan(plan, which = "ladder")
```

![Random effects of rungs 0 to 3 for 'subject' and 'item'. Rung 0 holds
the intercepts and the slopes of 'cond' of both groupings, and the slope
of 'freq' for 'subject', as correlated. Rung 1 makes those of 'subject'
uncorrelated, and rung 2 those of 'item'. Rung 3 leaves out the slope of
'freq' for 'subject', whose cell is blank. The intercepts and the slopes
of 'cond' are framed as protected in every rung. A row for each engine
reads 'yes' under every
rung.](crossed-designs_files/figure-html/plan-ladder-1.png)

## Execution bindings

A binding records, for each rung, whether a fitting engine can express
it. In R, the plan carries a binding for lme4 when lme4 is installed,
and lme4 can express every rung of this ladder. It also carries a
binding for brms when brms is installed, and brms too can express every
rung of this one.

``` r

binding <- plan$bindings[[1]]$binding
vapply(binding$rungs, function(rung) rung$availability$value, "")
```

    [1] "available" "available" "available" "available"

The Python package binds its plans to the MixedLM model of statsmodels,
which cannot express rungs 0 and 1, since they hold correlated random
effects of one factor beside the random effects of the factor crossed
with it. It expresses rungs 2 and 3 as uncorrelated variance components.
A plan has the same rungs and the same design-plan hash in both
packages. Only the bindings, the language and the time at which the plan
was made differ, and all three lie outside that hash.

Every rung that the stopping rule may select keeps the slopes of the
priming effect by participant and by item, and the plan fixes them
before any response time is recorded. ‘Get started’ shows how the
outcome is then read under the plan, and how the results document
records each read.
