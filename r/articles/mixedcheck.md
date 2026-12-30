# Get started

mixedcheck examines the design of a study before a mixed-effects model
is fitted to its data. Given the data, a formula and a declaration of
the design, it writes a plan for the random effects without reading the
outcome. The plan states the most complex random-effects structure that
the design supports and the order in which that structure would be
simplified. It also states the terms that every simplification keeps,
the rule that will choose among the structures and what happens if even
the simplest of them fails. Besides writing plans, the package audits
the design with the checks of its registry, and each audit records in
its results document every read of the outcome that it makes.

This guide follows one experiment from its layout, drawn up before any
response is recorded, to a plan, and then audits the experiment against
the plan once the responses are in. The current version writes and
checks plans and audits designs against them. No function of this
version fits the models of a plan or applies its stopping rule, and its
plans are not for preregistration, as each of them states. The [Python
version of this
guide](https://pablobernabeu.github.io/mixedcheck/python/getting-started/)
follows the same steps.

``` r

library(mixedcheck)
```

## The experiment

Twenty-four participants, 12 younger and 12 older adults, each complete
20 trials of a reaction-time task, 10 congruent and 10 incongruent, in
two blocks whose order is counterbalanced. Participants with an odd
number start with the congruent block and the others with the
incongruent one. The response time of each trial is the outcome. The
layout is known before the study runs, so the data set can be built now,
with the outcome column left empty.

``` r

layout <- expand.grid(trial = 1:20, subject = sprintf("s%02d", 1:24),
                      stringsAsFactors = FALSE)[, c("subject", "trial")]
number <- as.integer(substring(layout$subject, 2))
layout$cond <- ifelse((number %% 2 == 1) == (layout$trial <= 10),
                      "congruent", "incongruent")
layout$group <- ifelse(number <= 12, "younger", "older")
layout$rt <- NA_real_
head(layout, 3)
```

      subject trial      cond   group rt
    1     s01     1 congruent younger NA
    2     s01     2 congruent younger NA
    3     s01     3 congruent younger NA

``` r

table(layout$group, layout$cond)
```

             
              congruent incongruent
      older         120         120
      younger       120         120

## Drafting a declaration from the data

The model will relate the logarithm of the response time to the
condition, the trial number and the age group, with participants as a
grouping factor. The formula of a plan gives the response, the fixed
terms and the grouping factors. It is written as for lme4, with the
differences that the [specification of the formula
grammar](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md#differences-from-r-and-lme4)
lists. A formula may use no function other than
[`offset()`](https://rdrr.io/r/stats/offset.html) and
[`log()`](https://rdrr.io/r/base/Log.html), and
[`log()`](https://rdrr.io/r/base/Log.html) only around the response or
the column of an offset. A transformed predictor, such as `scale(x)`, is
therefore added to the data as a column of its own.
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
reads the grouping columns that the formula names, never the outcome,
and drafts a declaration from what they show.

``` r

formula <- "log(rt) ~ cond + trial + group + (1 | subject)"
draft <- draft_design(layout, formula)
jsonlite::toJSON(draft[c("units", "variables")], auto_unbox = TRUE, pretty = TRUE)
```

    {
      "units": [
        {
          "columns": [
            "subject"
          ],
          "name": "subject"
        }
      ],
      "variables": {
        "rt": {
          "role": "outcome"
        }
      }
    } 

``` r

unlist(draft$provenance$inferred)
```

    [1] "/units/0"      "/variables/rt"

The draft holds a unit for the grouping column `subject` and names `rt`
as the outcome. With more grouping columns, it would also record which
of them are nested in or crossed with one another. It records an
observation key when grouping columns identify every row, which
`subject` alone does not. Every entry that the draft infers is listed
under `provenance/inferred`, and it counts as absent for every check
until the analyst accepts it by removing its pointer from that list. To
accept every entry at once, the analyst deletes the member `inferred`,
since an empty list is refused with the code E1413. The roles of the
units and of the other columns, how `cond` was assigned, which effect
the study is about and how each variable is measured cannot be read from
the data, so the draft leaves them out.

## Declaring the design

[`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
assembles a declaration from its blocks, which the `declare_*()` helpers
write, and validates it. A confirmatory goal requires a minimal
declaration, which states what a plan needs to know. It names the units,
says what a row is and how rows are identified, and declares at least
one outcome, at least one focal estimand and, unless the study is
observational, an assigned variable. A focal estimand is a quantity that
the study sets out to estimate.

``` r

design <- declaration(
  units = list(declare_unit("subject", "subject", role = "participant")),
  observation = declare_observation(
    key = c("subject", "trial"),
    time_column = "trial", time_kind = "trial_index", time_within = "subject"
  ),
  assignment = list(
    declare_assignment("cond", "subject", randomised = FALSE, level = "within_unit")
  ),
  variables = list(
    rt = declare_variable("outcome", measurement = "positive_duration"),
    cond = declare_variable("assigned"),
    trial = declare_variable("time"),
    group = declare_variable("baseline_covariate")
  ),
  estimands = list(declare_estimand("congruency", "cond", kind = "total_effect")),
  features = "trial_level",
  goal = "confirmatory"
)
```

The unit `subject` holds the participants. A row is identified by the
participant and the trial number, which also places it in time within
the participant. `cond` was assigned within each participant by
counterbalancing the order of the blocks, without randomisation. The
estimand is the congruency effect, the term `cond`, and as it is not
declared otherwise, it is focal. A declaration that leaves out a block
that a minimal declaration needs is refused with an error whose issues
carry the code of the shared error catalogue and a message that locates
the problem.

``` r

problem <- tryCatch(
  declaration(units = design$units, observation = design$observation,
              assignment = design$assignment, variables = design$variables,
              goal = "confirmatory"),
  mixedcheck_error = function(e) e
)
problem$issues[[1]]$code
```

    [1] "E2028"

``` r

problem$issues[[1]]$message
```

    [1] "The object at (root) lacks the member 'estimands', which a minimal declaration requires."

A declaration is identified by its hash, the SHA-256 of its canonical
JSON bytes. A JSON file that holds those bytes has the same hash, and so
has a YAML file that converts to the same JSON.
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
reads either kind of file, YAML with the suggested package yaml.

``` r

canonical_hash(design, "hashable")
```

    [1] "sha256:46515da9ee0f810465da44f4f131501896417ce710df983e5dd3963dcca734ed"

``` r

declaration_file <- file.path(tempdir(), "declaration.json")
writeBin(canonical_bytes(design, "hashable"), declaration_file)
canonical_hash(validate_declaration(declaration_file), "hashable")
```

    [1] "sha256:46515da9ee0f810465da44f4f131501896417ce710df983e5dd3963dcca734ed"

## Building the plan

[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
takes the data, the formula and the declaration, and
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
states the plan in words.

``` r

plan <- design_plan(layout, formula, design)
cat(preregistration_text(plan))
```

    Analysis plan

    Design-plan hash: sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e
    Plan version 0.1.0, written by mixedcheck 0.1.1 (R) with registry 0.1.0, schemas 0.1.0 and canonicaliser 0.1.0.
    This plan is not for preregistration: plans written by 0.x releases are not, until the plan schema and the canonicaliser carry versions that later releases can verify.
    The plan was frozen without reading the outcome (T0).
    Declaration hash: sha256:46515da9ee0f810465da44f4f131501896417ce710df983e5dd3963dcca734ed
    Family: gaussian, with the link identity, the default when no family is given.
    Coding of 'cond': treatment contrasts against the reference level 'congruent', one numeric column for each other level in every formula below.
    Coding of 'group': treatment contrasts against the reference level 'older', one numeric column for each other level in every formula below.

    Ceiling

    The design-implied ceiling is log(rt) ~ 1 + cond + trial + group + (1 + cond + trial | subject), and its identifiability verdict is identified.
    Grouping factor 'subject': 24 levels, 22 degrees of freedom between levels and a number of informative groups that the privacy filter withholds (secondary) behind '1 + cond + trial | subject'.

    Ladder (protected)

    Rung 0: log(rt) ~ 1 + cond + trial + group + (1 + cond + trial | subject) (identified).
    Rung 1, decorrelating '1 + cond + trial | subject': log(rt) ~ 1 + cond + trial + group + (1 | subject) + (0 + cond | subject) + (0 + trial | subject) (identified).
    Rung 2, dropping '0 + trial | subject': log(rt) ~ 1 + cond + trial + group + (1 | subject) + (0 + cond | subject) (identified).
    The ladder never removes the protected set: the random intercept by 'subject' (replication unit) and the slope of 'cond' by 'subject' (focal slope).
    Rung 2 is the protected rung.

    Stopping rule and terminal state

    The confirmatory model is the rung that the stopping rule localised_backoff, version 1, selects from this ladder.
    The operating characteristics of the rule are known only for simulated conditions until its validation study has run.
    If the protected rung fails, the analysis ends in the terminal state no confirmatory model, which reports the failure.
    The selected rung is reported with the protected rung and the adjacent rung as pre-declared sensitivity analyses.

    Execution bindings

    lme4 2.1-0 (R), lmer: sha256:0027f75a28471db6d59a19aea3304f4625a01bf26e24650aedb82cc0277d1bfd

The line that begins ‘Family:’ names the family of the model and its
link. No family was given here, and the measurement declared for `rt`
implies none, so the plan takes the Gaussian family by default. The
argument `family` of
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
sets another family. A declared measurement of ‘binary’ or ‘binomial’
implies the binomial family, ‘count’ the Poisson family and ‘ordinal’
the cumulative family. Every family has one link, listed on the help
page of
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md).
Each line that begins ‘Coding of’ states how a categorical predictor
enters every formula of the plan. `cond` becomes one numeric column that
contrasts ‘incongruent’ with the reference level ‘congruent’, and
`group` one that contrasts ‘younger’ with ‘older’.

The formula gives the fixed part and the grouping factors. Random slopes
written in it, here none, are ignored, because the plan derives from the
design the ceiling of each grouping factor, the most complex
random-effects structure that the plan considers. The ceiling holds the
random intercept of the factor and a correlated slope for every fixed
term whose variables all vary within the factor. `cond` and `trial` vary
within participants and `group` does not, so the ceiling is
`(1 + cond + trial | subject)`. Its identifiability verdict is that of
the check identifiability.gram_rank, which decides from the rank of a
Gram matrix whether the design separates the covariance parameters of a
Gaussian model, and gives only a necessary condition for other families.

The counts of the ceiling are those that a shareable audit writes, since
a plan is a document to share. Here the privacy filter withholds the
number of informative groups, the participants within whom the columns
of the random term have full rank. Every participant is informative, so
the number is not small. Subtracted from the 24 participants, however,
it would give the number of uninformative ones, 0, a count of people
below the minimum count of 10. The plan marks such a count, withheld to
protect another, as ‘(secondary)’. The 24 participants leave 22 degrees
of freedom between them once the intercept and `group`, the fixed
effects that are constant within participants, are taken out.

Rung 0 is the ceiling restricted to the terms that the design
identifies, here the whole ceiling. The ladder then simplifies
correlations before it removes variances. Rung 1 makes the three terms
of the participant block uncorrelated, and rung 2 drops the slope of
`trial`. The ladder stops there, because what is left is protected. The
random intercept of the declared unit `subject` is kept because
participants are the replication unit. The slope of the focal effect
`cond`, which varies within participants, is kept because without it the
test of the effect would ignore how the effect differs between
participants. The last rung is the protected rung. A design whose
ceiling holds terms that it cannot identify loses them in rung 0, and
the guide [Crossed designs: subjects and
items](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.md)
shows such a case.

The plan names the stopping rule that will choose among the rungs,
‘localised_backoff’ unless the argument `rule` asks for ‘protected_lrt’
or ‘no_reduction’. It also names the terminal state in which the
analysis ends if the protected rung fails, ‘no_confirmatory_model’
unless the argument `terminal` asks for ‘cluster_robust_cr2’, and the
sensitivity analyses that will be reported beside the selected rung. Its
text states its limits too. Plans written by 0.x releases are not for
preregistration, and the operating characteristics of the rule are known
only for simulated conditions. The text also records the tier at which
the outcome had been read when the plan was made, here T0, the default,
which marks a plan made without reading the outcome. A plan made after
the outcome has been read is built with `outcome_access = "T1"`, when
the outcome was read alone or by grouping factor, or `"T2"`, when it was
related to the predictors. Its text then says that it was planned after
outcome inspection.

The plan itself is a list in the form of its JSON document.

``` r

names(plan)
```

     [1] "bindings"            "ceiling"             "created"            
     [4] "design"              "design_plan_hash"    "for_preregistration"
     [7] "language"            "outcome_access"      "plan_version"       
    [10] "rule_evidence"       "verdicts"            "versions"           

``` r

plan$design_plan_hash
```

    [1] "sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e"

The member `design` holds what the design-plan hash covers. It records
the declaration hash, the family of the model with its link and where
the family came from, and whether the ladder is protected or
exploratory. It also records the intermediate representation (IR) of
every rung, the protected set, the stopping rule with its version and
the terminal state. Two plans that differ only in their family, or in
where it came from, therefore have different design-plan hashes. The IR
of a rung is the canonical description of its model that
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
gives. The ceiling, the verdicts and the execution bindings lie outside
the hash.

## The plan in plain language

[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
states the plan in plain words for readers with little or moderate
statistical training. It reads the plan alone, never the data, and says
nothing about the study that the plan does not record.

The description is meant for readers of the study, such as co-authors
and reviewers, who want to know what the analysis will do. It
accompanies the text of
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md),
which gives the formula of every rung, and does not replace it.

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
    intercept and the effects of 'cond', 'trial' and 'group'. The
    categorical predictor 'cond', with the levels 'congruent' and
    'incongruent', enters the model as one column that compares
    'incongruent' with its reference level 'congruent', by treatment (dummy)
    coding. The categorical predictor 'group', with the levels 'older' and
    'younger', enters the model as one column that compares 'younger' with
    its reference level 'older', by treatment (dummy) coding.

    Groups

    The observations are grouped by 'subject' (24 groups). Observations in
    the same group may be more alike than observations in different groups,
    and random effects can allow for this. The fixed effects describe a
    typical group, one whose random effects are all zero.

    For 'subject', 22 degrees of freedom remain between the groups: the
    number of groups less one for each independent combination of the
    fixed-effects columns, the intercept included, that does not vary within
    them. The effect of a predictor that does not vary within these groups,
    such as 'group', can be estimated only from the differences between the
    groups, so these degrees of freedom limit its precision.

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
      'trial', and the correlations between them.

    There is no random slope of 'group' for 'subject', because the plan
    treats 'group' as constant within these groups, so the data cannot show
    whether its effect differs between them.

    Simpler models

    Each later rung is a simpler model that makes one change to the rung
    before it, in an order that the plan fixes before any model is fitted:

    - Rung 1: the model no longer estimates the correlations between the
      random effects for 'subject', and treats them as unrelated.
    - Rung 2: the random slope of 'trial' for 'subject' is removed.

    Rung 2, the simplest model that the plan allows, is the protected rung.
    A focal estimand is a quantity that the study sets out to estimate. No
    rung removes these random effects:

    - The random intercept for 'subject', because the declaration names
      these groups as one of the study's units.
    - The random slope of 'cond' for 'subject', because the declaration
      names a focal estimand for 'cond', and 'cond' varies within these
      groups.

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
    sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e,
    whose formal text, written by preregistration_text(), gives the formula
    of every rung.

The text defines the terms that it needs, such as rung, focal estimand
and engine. It states the family of the model in plain words. For every
family but the Gaussian, it also names the scale on which the effects
act, such as the log-odds of the event for the binomial family. Its last
paragraph names the plan by its design-plan hash.

[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
draws the random effects of rung 0, with a column for each grouping
factor and a row for the intercept and each fixed term. A cell reads ‘in
rung 0’ when rung 0 holds that random effect, and ‘excluded’ when the
ceiling holds it and rung 0 leaves it out. It reads ‘constant’ when the
plan treats a term of one variable as constant within the groups, and
‘not all vary’ when not every variable of an interaction varies within
them. A thick frame marks the random effects that the plan protects.

``` r

plot_plan(plan)
```

![Random effects of rung 0 for 'subject'. Rung 0 holds the intercept and
the slope of 'cond', framed as protected, and the slope of 'trial'. The
term 'group' is constant within
'subject'.](mixedcheck_files/figure-html/plan-rung-0-1.png)

With `which = "ladder"`,
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
draws a column for each rung and a row for each random effect of any
rung. A cell reads ‘correlated’ when the rung holds the random effect
and its correlations with the others of its grouping factor, and
‘uncorrelated’ when the rung holds it without them. A cell is blank when
the rung does not hold the random effect. Below these rows, a row for
each execution binding reads ‘yes’ under each rung that its engine can
express and ‘no’ under the others.

``` r

plot_plan(plan, which = "ladder")
```

![Random effects of rungs 0 to 2 for 'subject'. Rung 0 holds the
intercept and the slopes of 'cond' and 'trial' as correlated, and rung 1
holds them as uncorrelated. Rung 2 leaves out the slope of 'trial',
whose cell is blank. The intercept and the slope of 'cond' are framed as
protected in every rung. A row for each engine reads 'yes' under every
rung.](mixedcheck_files/figure-html/plan-ladder-1.png)

## Engines

The rungs of a plan, its design-plan hash and the audits of its design
are the same whichever engine fits the models. What depends on the
engine is the execution binding, which translates the rungs for one
engine and lies outside the hash. The R package writes a binding for
lme4 when lme4 is installed. It names the function of lme4 that fits the
family of the plan, `lmer()`, `glmer()` or `glmer.nb()`, with the family
argument that `glmer()` takes. It writes each rung as an lme4 formula
over the columns of the fixed-effects matrix, which hold the contrasts
that the plan froze. lme4 fits neither the beta nor the cumulative
family, so for these the binding names no function and marks every rung
as not available. The output below gives the engine, its verdict for
each rung and the formula of rung 0.

``` r

binding <- plan$bindings[[1]]$binding
binding$engine$name
```

    [1] "lme4"

``` r

vapply(binding$rungs, function(rung) rung$availability$value, "")
```

    [1] "available" "available" "available"

``` r

binding$rungs[[1]]$encoding
```

    [1] "log(`rt`) ~ 1 + `cond[incongruent]` + `trial` + `group[younger]` + (1 + `cond[incongruent]` + `trial` | `subject`)"

The names in the formula are the column names of the IR, which
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
lists in `x_columns` for the fixed part and in `z_columns` for the
random terms. The formula can thus be fitted to a data frame that holds
the columns of the fixed-effects matrix under those names, beside the
response and the grouping column.

When brms is installed, the R package also writes a binding for brms. It
names `brm()` with the brms family that matches the family and link of
the plan, and it states that the default priors of brms apply, since the
plan records no priors. brms accepts only syntactic names, so the
binding gives a new name to each column whose name brms would reject, as
`cond[incongruent]` becomes `cond.incongruent.`, and lists the new names
in its member `names`. The Python package writes a binding for the
MixedLM model of statsmodels, which fits the Gaussian family alone.

A binding for brms does not extend the checks of mixedcheck to Bayesian
fits. The diagnostics of a fitted Bayesian model, among them R-hat, the
effective sample size, divergent transitions and posterior predictive
checks, are a field of their own. Packages such as bayesplot, posterior
and loo serve it in R, and ArviZ in Python.

## Checking and keeping the plan

[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
checks a plan held in memory or in a file and returns it invisibly when
it is valid. Among its rules, it recomputes the hashes that the plan
records, so a plan whose design was edited after its hash was recorded
fails.

``` r

validate_plan(plan)
edited <- plan
edited$design$rule$id <- "no_reduction"
problem <- tryCatch(validate_plan(edited), mixedcheck_error = function(e) e)
problem$issues[[1]]$code
```

    [1] "E1321"

``` r

problem$issues[[1]]$message
```

    [1] "The hash at /design_plan_hash does not match the content it covers."

A plan is kept as its canonical bytes, which
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
reads back.

``` r

plan_file <- file.path(tempdir(), "plan.json")
writeBin(canonical_bytes(plan, "hashable"), plan_file)
validate_plan(plan_file)$design_plan_hash
```

    [1] "sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e"

``` r

hash_file(plan_file)
```

    [1] "sha256:2bc337bc543b376792c9982b3cae114e45d818e403d329844634f850721a9728"

The two hashes identify different things. The design-plan hash covers
the design alone, so the R and Python packages give the same hash for
the same design. The hash of the file covers the whole plan, including
the time at which it was made, the language that made it and its
execution bindings. Setting the environment variable `MIXEDCHECK_TIME`
to a whole number of seconds since 1970-01-01T00:00:00Z fixes that time,
as it does for an audit.

## Auditing the design against the plan

[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
runs the checks of the registry on the design of a model. The checks of
tier T0, the default, read the design and never the outcome. Given a
plan, the run must belong to it. Its declaration hash must equal the
plan’s, and its formula must give the IR of a rung, as the formula that
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
writes for that rung does. The run takes the family of the plan, and a
call that names another is refused. The formula of rung 0 can thus leave
its intercepts implicit, as in
`log(rt) ~ cond + trial + group + (cond + trial | subject)`, but it
cannot list its terms in another order, which gives another IR.

Each audit commits to its data under a commitment key, as the last
sections of this guide explain. Without the argument `key`,
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
creates a key of its own. On Windows, it needs the suggested package
openssl to do so. The audits below take a fixed key, so that this guide
gives the same commitments each time it runs. Anyone who knows a key can
test guesses about the data against the commitments made under it. This
key is public, so a real analysis keeps its key private and either lets
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
create it or takes the member `key` of the list that
[`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
returns. The first audit takes rung 0.

``` r

key <- paste(sprintf("%02x", 0:31), collapse = "")
rung_0 <- "log(rt) ~ 1 + cond + trial + group + (1 + cond + trial | subject)"
results <- audit(layout, rung_0, design, plan = plan, key = key)
results
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    design.collinearity (term 'cond'): consistent. 'cond' has a generalised variance inflation factor of 1.00, or 1.00 per degree of freedom, below 5.
    design.collinearity (term 'group'): consistent. 'group' has a generalised variance inflation factor of 1.00, or 1.00 per degree of freedom, below 5.
    design.collinearity (term 'trial'): consistent. 'trial' has a generalised variance inflation factor of 1.00, or 1.00 per degree of freedom, below 5.
    design.rank_deficiency: consistent. The fixed-effects columns are linearly independent (4 in all).
    design.scale_disparity: consistent. Each standard deviation of 'trial' lies between 0.001 and 1000, and the largest is 1.0 times the smallest at most.
    identifiability.df_budget (factor 'subject'): consistent. 'subject' has 24 levels and 22 degrees of freedom between levels after the fixed effects.
    identifiability.gram_rank: consistent. The design identifies every covariance parameter, the residual variance included (7 in all).
    identifiability.levels_vs_dimension (factor 'subject', term '1 + cond + trial | subject'): consistent. '1 + cond + trial | subject' has fewer random effects for each level of 'subject' than the levels in which all its columns vary.
    keys.duplicates: consistent. Every row has its own value of the observation key 'subject' and 'trial'.
    labels.unicode_forms (column 'cond'): consistent. No two labels in 'cond' differ only in their Unicode form.
    labels.unicode_forms (column 'group'): consistent. No two labels in 'group' differ only in their Unicode form.
    labels.unicode_forms (column 'subject'): consistent. No two labels in 'subject' differ only in their Unicode form.
    labels.unicode_forms (column 'trial'): consistent. No two labels in 'trial' differ only in their Unicode form.
    sample.raw_vs_analysis: consistent. Every row of the table is complete in the columns that the model reads, apart from the outcome and any trials column, which this check does not read.
    structure.cluster_sizes (factor 'subject'): consistent. The privacy rules do not allow the level sizes of 'subject' to be shown in full.
    structure.within_between (factor 'subject', term 'cond'): consistent. As inferred from the data, 'cond' is within with respect to 'subject'.
    structure.within_between (factor 'subject', term 'group'): consistent. As inferred from the data, 'group' is between with respect to 'subject'.
    structure.within_between (factor 'subject', term 'trial'): consistent. As inferred from the data, 'trial' is within with respect to 'subject'.

Each line gives a check, the part of the design it looked at, its
finding and a message. A finding is ‘consistent’ when the check found no
departure, ‘detectable inconsequential’ when it found one below the
threshold of consequence of its registry entry and ‘consequential’ when
the departure reaches that threshold. The numerical thresholds of
registry 0.1.0 are taken from the literature or from lme4, or set by
convention. None has been validated yet, so each is ‘descriptive’, and a
rule that uses one never makes a finding consequential. A consequential
finding of this release states an exact fact of the design or of the
data, such as a unit of randomisation that has no random intercept in
the model, or two rows with the same observation key.

A line that reads ‘not available’ gives the reason in place of a
finding. The reason ‘package_missing’ comes with a suggested package to
install, and ‘declaration_missing’ with the pointer of a field that
counts as absent from the declaration. A finding that the privacy filter
withheld reads ‘privacy_suppressed’, and an audit in internal mode
writes it in full. The status of a finding has other fields besides,
such as whether the check can detect what it looks for in this design.
They are in `results$document$findings`, and the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains each of them. [The checks of an
audit](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.html)
lists every check of the registry, with its summary, remedies and
references.

The design identifies all seven covariance parameters of rung 0, the six
of the participant block and the residual variance. The declared key
identifies every row, and `cond` and `trial` vary within participants
while `group` varies between them. The output is shareable, the default,
so the privacy filter has withheld values that could disclose
information about a person, such as the number of trials of each
participant. A formula that gives the IR of no rung is refused.

``` r

problem <- tryCatch(
  audit(layout, "log(rt) ~ cond + trial + group + (1 + cond | subject)", design,
        plan = plan, key = key),
  mixedcheck_error = function(e) e
)
problem$issues[[1]]$code
```

    [1] "E7310"

``` r

problem$issues[[1]]$message
```

    [1] "The run does not belong to the plan: its IR hash differs from the one the plan records."

## Data read by each function

The functions that this guide calls on the data differ in what they read
from it. Each of them first converts every column of the data, the
outcome included. In a data frame, a column whose values are not
numbers, strings or logical values, such as a column of dates, is
refused whether or not the formula names it.
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
also take a declaration. When the declaration has a table block, which
`design` does not, they apply its missing values, types and categories
to the columns. A value outside the declared categories of its column,
in the outcome as anywhere else, stops them with the code E5012, or
E5007 when the data are a comma-separated values (CSV) file.

Converting a column and checking it against the table block only accept
or refuse its values, or warn of how a file writes them. Such a warning
quotes no value apart from a code for a missing one. In the table below,
a function reads a column when its values enter what the function
returns, such as a finding or a commitment, or the commitments that it
recomputes. The outcome columns are the response, its trials column and
the columns declared as outcomes or as derived from one.

| Function | Columns it reads | Reads the outcome | Record in a results document |
|----|----|----|----|
| [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md) | the grouping columns | no | none |
| [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md) | the columns that the checks of tier T0 read | no | none, though the plan states the tier passed as `outcome_access` |
| [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) at T0 | the columns that the checks of tier T0 read, and every column but the outcome columns for the commitment to the analysis table | no, apart from the commitment to the bytes of a CSV file | an entry for T0 in the access log, with the mode ‘outcome_blind’ |
| [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) at T1 or T2 | as at T0, and the response and its trials column | yes | the entry for T0 and, for each tier from T1 to the one reached, an entry for each of these columns with the reason and a keyed commitment to the column |
| [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md) with a sidecar and data | the columns that the commitments of the document cover | when a commitment covers it | none |

The checks of tier T0 read the predictors, the grouping columns, any
offset, weights or sample columns and the other columns that the
declaration names, but never an outcome column.
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
and
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
refuse a formula, declaration or other argument that would make them
read one.
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
drafts from the grouping columns. It also builds the IR of the formula
and stops when a predictor cannot be coded, such as a categorical column
with one level, but the draft holds no value of a predictor. No value of
the outcome enters a draft, a plan or a finding of tier T0. A run of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
on a CSV file also commits to the bytes of the whole file. That
commitment changes with the outcome even at T0, although no check reads
the outcome.

The other functions that this guide calls take no data. They work on
declarations, plans, results documents and commitment keys, and
[`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
reads the bytes of whatever file it is given. Among the functions that
this guide does not call,
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md),
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
also take the data.
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
reads the predictors, as the levels of a categorical predictor enter the
IR that it returns.
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
keep no record of reading the outcome. Yet the analysis sample that both
give depends on which values of the response are missing, and
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
also returns the values of the response and of its trials column. While
the outcome must stay unread, an analyst calls them on data whose
response column, and trials column if any, holds only missing values, as
that of `layout` does. Finally, nothing in the package records what is
done with the data outside it, such as printing their first rows, as the
next section does.

## Reading the outcome

Once the study has run, the response times are in the data. Here they
are constructed from the layout by integer arithmetic, so that the R and
Python versions of this guide work on the same numbers. They combine a
participant effect, a congruency effect that varies between
participants, a practice effect and a remainder that changes from trial
to trial.

``` r

participant <- 4 * ((number * 37) %% 41 - 20)
congruency <- 40 + 3 * ((number * 13) %% 11 - 5)
remainder <- 2 * ((number * 7 + layout$trial * (29 + 3 * number)) %% 61 - 30)
experiment <- layout
experiment$rt <- 560 + participant - 2 * layout$trial +
  congruency * (layout$cond == "incongruent") + remainder
head(experiment, 3)
```

      subject trial      cond   group  rt
    1     s01     1 congruent younger 644
    2     s01     2 congruent younger 584
    3     s01     3 congruent younger 646

A read of the outcome takes its tier, here T1 for a check that reads the
outcome by grouping factor, and a reason, which the access log records
as given.
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
takes the data as a data frame, as here, or as the path of a CSV file,
which it reads by the strict rules of the shared specification.

``` r

results <- audit(
  experiment, rung_0, design, plan = plan, key = key, outcome_access = "T1",
  reason = "Check that response times vary within every participant."
)
jsonlite::toJSON(results$document$access_log, auto_unbox = TRUE, pretty = TRUE)
```

    {
      "entries": [
        {
          "mode": "outcome_blind",
          "tier": "T0",
          "time": "2026-12-30T02:30:17Z"
        },
        {
          "mode": "planned",
          "outcome": {
            "column": "rt",
            "commitment": {
              "algorithm": "hmac-sha256",
              "covers": "outcome_column",
              "digest": "3d9f28b32e43505fde877d11a77952cf87a09a865c1a79eaad887216fddf5170",
              "key_id": "630dcd2966c43366"
            }
          },
          "reason": "Check that response times vary within every participant.",
          "tier": "T1",
          "time": "2026-12-30T02:30:17Z"
        }
      ],
      "plan": {
        "design_plan_hash": "sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e",
        "outcome_access": "T0"
      }
    } 

The access log names the plan and records two entries, one for the
checks of tier T0, which read no outcome, and one for the read of the
outcome at T1. That entry is ‘planned’, because the run belongs to the
plan, and it carries a keyed commitment to the outcome column. Without a
plan, the same read would be recorded as ‘exploratory’.

The check of tier T1 counts the participants within whom the response
time does not vary. Its finding rests on that count of people. In a
shareable document, the privacy filter suppresses such a count below its
minimum count, 0 included. A finding of a check that reads the outcome
is then suppressed as a whole, since its status alone would give the
count away. Internal mode, which takes `privacy = "internal"`, writes
every value, and its documents must not leave the analyst’s machine.

``` r

results$document$privacy$min_count
```

    [1] 10

``` r

outcome_findings <- function(results) {
  keep <- vapply(results$document$findings, function(f) f$tier == "T1", NA)
  results$document$findings <- results$document$findings[keep]
  results
}
outcome_findings(results)
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    outcome.constant_clusters (factor 'subject'): not available (privacy_suppressed: decision).

``` r

internal <- audit(
  experiment, rung_0, design, plan = plan, key = key, outcome_access = "T1",
  reason = "Check that response times vary within every participant.",
  privacy = "internal"
)
outcome_findings(internal)
```

    INTERNAL: this report holds values that the privacy filter has not checked, such as small counts and labels. Do not share it.
    outcome.constant_clusters (factor 'subject'): consistent. The outcome varies within every level of 'subject' that has two or more rows.

## Results documents and their sidecars

A results document commits to the data that it describes with keyed
commitments, HMAC-SHA-256 digests of the data under the commitment key.
It does not use an unkeyed hash, which for a small data set can be
reversed by trying every possible value. Every document of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
commits to the analysis table, which holds every column of the data
other than the response, its trials column and the columns declared as
outcomes or as derived from one. A document of a run that read its data
from a CSV file also commits to the bytes of the file, as
[`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md)
computes it. The commitments name the key by its identifier, and the key
itself is kept in the internal sidecar of the document, never in a
shareable file.
[`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
creates a key from a secure source of random bytes, on Windows through
the suggested package openssl, and gives the code E1312 when it finds no
such source.

``` r

commitment_key_id(key)
```

    [1] "630dcd2966c43366"

``` r

results$document$inputs$data$analysis_table$digest
```

    [1] "a8b992aa19dd1d0fc03c712d5281488cb0d7d389dd7b4893d4a8bd30c77063fd"

``` r

fresh <- tryCatch(new_commitment_key(), mixedcheck_error = function(e) NULL)
names(fresh)
```

    [1] "created" "key"     "key_id" 

[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
writes the document as its canonical bytes and returns the hash of the
file it wrote. It also writes the internal sidecar, which holds the
commitment key, the pseudonyms of a shareable document and that hash.
The file names must show which files may be shared, so the name of the
sidecar, and of an internal document, ends in ‘.internal.json’, and the
name of a shareable document does not.

``` r

document_file <- file.path(tempdir(), "audit.json")
sidecar_file <- file.path(tempdir(), "audit.sidecar.internal.json")
file_hash <- write_results(results, document_file, sidecar_file)
file_hash == hash_file(document_file)
```

    [1] TRUE

[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
validates the document and, with the sidecar and the data of the run,
recomputes every commitment. Data whose outcome differs from that of the
run, here by one millisecond in one response time, no longer match the
commitment to the outcome column. The commitment to the analysis table,
which leaves out the outcome, still matches, so the documents of the
runs at T0 and T1 on the same data can be matched.

``` r

validate_results(document_file, sidecar_file, data = experiment,
                 declaration = design)$privacy$mode
```

    [1] "shareable"

``` r

changed <- experiment
changed$rt[1] <- changed$rt[1] + 1
problem <- tryCatch(
  validate_results(document_file, sidecar_file, data = changed,
                   declaration = design),
  mixedcheck_error = function(e) e
)
vapply(problem$issues, function(issue) issue$message, "")
```

    [1] "The data do not match the commitment at /access_log/entries/1/outcome/commitment."

## Reading a results document

Of the two files that
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
wrote, the shareable results document is the one that may leave the
analyst’s machine. Its reader, such as the reviewer of a Registered
Report, receives it without the sidecar and without the data.
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
reads and validates such a file on its own and returns it invisibly.

``` r

received <- validate_results(document_file)
names(received)
```

    [1] "access_log"      "created"         "findings"        "inputs"         
    [5] "privacy"         "results_version" "software"        "stream"         
    [9] "versions"       

The nine members of the document hold the following.

| Member | Content |
|----|----|
| `results_version` | the version of the document format, here 0.1.0 |
| `created` | the time at which [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md) made the document, in Coordinated Universal Time |
| `stream` | ‘B’, which marks an audit of a design |
| `versions` | the versions of the package, its registry, its schemas and its canonicaliser |
| `software` | the language and its version, and the package that normalises Unicode text, utf8, with its version |
| `privacy` | the privacy mode, here ‘shareable’, the parameters of the privacy filter and the unit whose members it counts, here `subject` |
| `inputs` | the hash of the registry, the hash and vocabulary version of the declaration, whether the declaration is a draft and whether it was validated as minimal, the formula with its family class and the hash of its IR, and the keyed commitment to the analysis table |
| `access_log` | the plan that the run belongs to, an entry for the checks of tier T0 and one for each read of the outcome, and whether the outcome had been seen before the run, when that was stated |
| `findings` | the findings, each with its check and the version of the check, its tier, the part of the design that the check looked at, its status and, when the finding is available, its message, statistics and support |

The access log names the plan by its design-plan hash, and `inputs`
names the declaration by its hash. A reader who has the files of the
plan and the declaration can compare their hashes with these.

``` r

jsonlite::toJSON(received$access_log, auto_unbox = TRUE, pretty = TRUE)
```

    {
      "entries": [
        {
          "mode": "outcome_blind",
          "tier": "T0",
          "time": "2026-12-30T02:30:17Z"
        },
        {
          "mode": "planned",
          "outcome": {
            "column": "rt",
            "commitment": {
              "algorithm": "hmac-sha256",
              "covers": "outcome_column",
              "digest": "3d9f28b32e43505fde877d11a77952cf87a09a865c1a79eaad887216fddf5170",
              "key_id": "630dcd2966c43366"
            }
          },
          "reason": "Check that response times vary within every participant.",
          "tier": "T1",
          "time": "2026-12-30T02:30:17Z"
        }
      ],
      "plan": {
        "design_plan_hash": "sha256:7e5959174c8d58e08cc839d82dd7f4b90ae1e30c565fbd6d2a8bf65762c4008e",
        "outcome_access": "T0"
      }
    } 

``` r

received$access_log$plan$design_plan_hash ==
  validate_plan(plan_file)$design_plan_hash
```

    [1] TRUE

``` r

received$inputs$declaration$hash ==
  canonical_hash(validate_declaration(declaration_file), "hashable")
```

    [1] TRUE

The member `plan` holds the design-plan hash and the tier at which the
outcome had been read when the plan was made, here T0, the tier of a
plan made without reading the outcome. The first entry records the
checks of tier T0, and the second the read of `rt` at T1, with its
reason and its commitment to the column. The log has no member
`outcome_seen`, because neither the declaration nor the call of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
stated whether the outcome had been seen before the run.

Without the sidecar and the data,
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
runs the five stages of the [results
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#results-document)
on the document alone. It reads the file by the strict rules of the
specification, checks its version and checks its structure against the
results schema. It then applies the rules on findings and on the access
log. Every available finding needs an entry of its tier in the access
log, and an entry marked ‘planned’ needs the plan. The times of the
entries must not go backwards. In a shareable document, the invariants
of the privacy filter must hold too, among them that no count of people
below the minimum count is written. When the document names the registry
of this release by its hash, each finding is then compared with the
registry entry of its check. A document made with another registry gets
the warning W7090 instead, and its findings are not compared.

A document whose access log has lost its plan, while its entry at T1 is
still marked ‘planned’, fails.

``` r

edited <- received
edited$access_log$plan <- NULL
problem <- tryCatch(validate_results(edited), mixedcheck_error = function(e) e)
problem$issues[[1]]$code
```

    [1] "E7004"

``` r

problem$issues[[1]]$message
```

    [1] "The member at /access_log/entries/1/mode requires the plan at /access_log/plan."

Validation thus confirms that the document is well formed and agrees
with itself and with the registry, but it says nothing about what lies
outside the document. Without the data and the key, which the sidecar
keeps, it cannot recompute the commitments as the previous section did.
Nor can it tell, without the sidecar, whether the file received is the
one that
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
wrote. An edited document that still meets every rule passes, and
changing the reason of the read at T1 is such an edit.

``` r

edited <- received
edited$access_log$entries[[2]]$reason <- "Another reason."
canonical_hash(validate_results(edited)) == file_hash
```

    [1] FALSE

The edited document passes, yet the hash of its canonical bytes, and so
of the file that would hold it, differs from the hash that
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
returned. The sidecar records that hash, and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
reports the difference with the code E1321 when it is given the sidecar.
A reader without the sidecar can compare the hash that
[`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
gives for the file received with a hash that the analyst reports.

The times of the document come from the clock of the analyst’s machine,
or from `MIXEDCHECK_TIME` when it is set, so they cannot prove when a
read took place. The access log records only the accesses of the run
that made the document. Earlier reads enter it only through the tier
that the plan records and through `outcome_seen`, statements of the
analyst that the package cannot verify. Reads outside the package, such
as printing the first rows of `experiment`, do not enter it at all.

## Further reading

The same functions plan and audit designs with more than one grouping
factor. [Nested designs: cluster-randomised and multisite
trials](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.md)
works through pupils in classes and schools, and [Crossed designs:
subjects and
items](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.md)
through participants who respond to items. The help page of each
function, also in the
[reference](https://pablobernabeu.github.io/mixedcheck/r/reference/),
gives its arguments, what it returns and the codes of its errors. The
[glossary](https://pablobernabeu.github.io/mixedcheck/r/articles/glossary.html)
defines the terms that the guides and the help pages use.
