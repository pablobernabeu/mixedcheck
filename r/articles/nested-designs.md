# Nested designs: cluster-randomised and multisite trials

In a nested design, each unit belongs to one unit of the level above, as
each pupil belongs to one class and each class to one school. This guide
plans and audits two nested designs that differ in the level at which
the treatment varies. In a cluster-randomised trial, whole schools are
assigned to an arm, so the treatment is constant within each school. In
a multisite trial, pupils are assigned within each school, so the
treatment varies within schools and its effect can differ between them.
The guide [Get
started](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.md)
introduces the functions used here, and the
[glossary](https://pablobernabeu.github.io/mixedcheck/r/articles/glossary.html)
defines the terms. The [Python version of this
guide](https://pablobernabeu.github.io/mixedcheck/python/nested-designs/)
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

## A cluster-randomised trial

Twelve schools take part in a trial of a tutoring programme, and six of
them are randomised to tutoring and the others to the control arm. In
the layout below, the allocation fell on the schools with an odd number.
Each school has two classes, which its own records label ‘a’ and ‘b’,
with 10 pupils in each. Every pupil sits a test before the programme,
`pre`, and after it, `post`, which is the outcome and is still empty.
The pre-test scores are constructed by integer arithmetic, so that the R
and Python versions of this guide hold the same data.

``` r

cluster_trial <- expand.grid(pupil = 1:10, class = c("a", "b"),
                             school = sprintf("sch%02d", 1:12),
                             stringsAsFactors = FALSE)[, c("school", "class", "pupil")]
row <- seq_len(nrow(cluster_trial))
cluster_trial$pupil <- sprintf("p%03d", row)
school_number <- as.integer(substring(cluster_trial$school, 4))
cluster_trial$arm <- ifelse(school_number %% 2 == 1, "tutoring", "control")
cluster_trial$pre <- 10 + (row * 7) %% 23
cluster_trial$post <- NA_real_
head(cluster_trial, 3)
```

      school class pupil      arm pre post
    1  sch01     a  p001 tutoring  17   NA
    2  sch01     a  p002 tutoring  24   NA
    3  sch01     a  p003 tutoring  31   NA

### Labels reused within schools

The formula `post ~ arm + pre + (1 | school/class)` gives a random
intercept for the schools and one for the classes within schools.
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
drafts the units from the grouping columns.

``` r

cluster_formula <- "post ~ arm + pre + (1 | school/class)"
draft <- draft_design(cluster_trial, cluster_formula)
jsonlite::toJSON(draft[c("units", "crossings")], auto_unbox = TRUE, pretty = TRUE)
```

    {
      "units": [
        {
          "columns": [
            "school"
          ],
          "name": "school"
        },
        {
          "columns": [
            "class"
          ],
          "name": "class"
        }
      ],
      "crossings": [
        {
          "units": [
            "school",
            "class"
          ]
        }
      ]
    } 

The draft records the schools and the classes as crossed, because the
labels ‘a’ and ‘b’ occur in every school, as the labels of crossed units
would. That a label names a class only within its school is a fact about
the study, which the data cannot show, so the draft never infers it. Nor
does the formula settle it, since its grouping `school/class` stands for
the factors `school` and `school:class`, which a model of crossed units
can hold as well. The declaration states it, with the classes nested in
the schools and the scope of their labels ‘within_parent’. The pupils
are nested in the classes, and their labels are unique across the study.

``` r

cluster_design <- declaration(
  units = list(
    declare_unit("school", "school", role = "cluster"),
    declare_unit("class", "class", nested_in = "school",
                 id_scope = "within_parent", role = "cluster"),
    declare_unit("pupil", "pupil", nested_in = "class",
                 id_scope = "global", role = "participant")
  ),
  observation = declare_observation(key = "pupil", unit = "pupil"),
  assignment = list(
    declare_assignment("arm", "school", randomised = TRUE, level = "between_unit")
  ),
  variables = list(
    post = declare_variable("outcome", measurement = "continuous"),
    arm = declare_variable("assigned"),
    pre = declare_variable("baseline_covariate", measurement = "continuous")
  ),
  estimands = list(declare_estimand("itt", "arm", kind = "total_effect")),
  features = "cluster_randomised",
  goal = "confirmatory"
)
```

A row is a pupil, and the arm was randomised between schools. The
feature ‘cluster_randomised’ records the kind of design, and it requires
a minimal declaration whatever the goal.

### The plan

[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
plans the random effects of the trial from its layout, the formula and
the declaration.

``` r

cluster_plan <- design_plan(cluster_trial, cluster_formula, cluster_design)
cat(preregistration_text(cluster_plan))
```

    Analysis plan

    Design-plan hash: sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43
    Plan version 0.1.0, written by mixedcheck 0.1.1 (R) with registry 0.1.0, schemas 0.1.0 and canonicaliser 0.1.0.
    This plan is not for preregistration: plans written by 0.x releases are not, until the plan schema and the canonicaliser carry versions that later releases can verify.
    The plan was frozen without reading the outcome (T0).
    Declaration hash: sha256:aec8bb2a2fb9a471aea82345a74bdde178dd1676a82945b70aaa80b387785ca7
    Family: gaussian, with the link identity, the default when no family is given.
    Coding of 'arm': treatment contrasts against the reference level 'control', one numeric column for each other level in every formula below.

    Ceiling

    The design-implied ceiling is post ~ 1 + arm + pre + (1 + pre | school) + (1 + pre | school:class), and its identifiability verdict is identified.
    Grouping factor 'school': 12 levels, 10 degrees of freedom between levels and 12 informative groups behind '1 + pre | school'.
    Grouping factor 'school:class': 24 levels, 22 degrees of freedom between levels and 24 informative groups behind '1 + pre | school:class'.

    Ladder (protected)

    Rung 0: post ~ 1 + arm + pre + (1 + pre | school) + (1 + pre | school:class) (identified).
    Rung 1, decorrelating '1 + pre | school': post ~ 1 + arm + pre + (1 | school) + (0 + pre | school) + (1 + pre | school:class) (identified).
    Rung 2, decorrelating '1 + pre | school:class': post ~ 1 + arm + pre + (1 | school) + (0 + pre | school) + (1 | school:class) + (0 + pre | school:class) (identified).
    Rung 3, dropping '0 + pre | school': post ~ 1 + arm + pre + (1 | school) + (1 | school:class) + (0 + pre | school:class) (identified).
    Rung 4, dropping '0 + pre | school:class': post ~ 1 + arm + pre + (1 | school) + (1 | school:class) (identified).
    The ladder never removes the protected set: the random intercept by 'school' (randomisation unit) and the random intercept by 'school:class' (replication unit).
    Rung 4 is the protected rung.

    Stopping rule and terminal state

    The confirmatory model is the rung that the stopping rule localised_backoff, version 1, selects from this ladder.
    The operating characteristics of the rule are known only for simulated conditions until its validation study has run.
    If the protected rung fails, the analysis ends in the terminal state no confirmatory model, which reports the failure.
    The selected rung is reported with the protected rung and the adjacent rung as pre-declared sensitivity analyses.

    Execution bindings

    lme4 2.1-0 (R), lmer: sha256:1578244cbb7db0e6c9a3900a04e46a4389d2123ce4a0620a52f1a1f3f6f8d67b

As in ‘Get started’, no family is given, so the plan takes the Gaussian
family by default. Its line ‘Coding of’ states that `arm` enters every
formula as one numeric column, which contrasts ‘tutoring’ with the
reference level ‘control’.

The arm is constant within schools and within classes, so the ceiling
holds no slope of the arm. The pre-test varies within both, so each
factor has a correlated slope of `pre`. The 12 schools leave 10 degrees
of freedom between them once the intercept and the arm, the fixed
effects that are constant within schools, are taken out. The comparison
of the arms rests on those 10 degrees of freedom. The ladder
decorrelates the terms of the schools and then those of the classes, and
it drops the slope of `pre` by school and then by class. What is left is
the protected set. The random intercept of the schools is protected
because the schools are the randomisation unit, and without it the arms
would be compared as if the classes had been randomised one by one. The
random intercept of the classes is protected because the classes are a
declared unit of replication.

When lme4 is installed, the plan carries a binding for lme4, which
records for each rung whether lme4 can express it. Every rung of this
ladder is available in lme4. When brms is installed, the plan also
carries a binding for brms, which can express every rung of any plan.
The MixedLM model that the Python package binds cannot express a rung
with correlated terms for one grouping factor beside the terms of
another factor above it, so rungs 0 and 1 are not available there.

``` r

binding <- cluster_plan$bindings[[1]]$binding
vapply(binding$rungs, function(rung) rung$availability$value, "")
```

    [1] "available" "available" "available" "available" "available"

If even the protected rung fails, this plan ends in
‘no_confirmatory_model’. A plan for a design whose grouping factors are
nested can instead declare the terminal state ‘cluster_robust_cr2’. It
stands for cluster-robust inference with the CR2 small-sample
correction, clustered on the grouping factor that holds all the others,
here the schools. The plan labels that state engine-specific. The
terminal state is part of the design section of the plan, so the two
plans have different design-plan hashes.

``` r

cr2_plan <- design_plan(cluster_trial, cluster_formula, cluster_design,
                        terminal = "cluster_robust_cr2")
text <- strsplit(preregistration_text(cr2_plan), "\n")[[1]]
text[startsWith(text, "If the protected rung fails")]
```

    [1] "If the protected rung fails, the analysis ends in the terminal state CR2 cluster-robust inference, clustered on 'school', which is engine-specific."

``` r

c(cluster_plan$design_plan_hash, cr2_plan$design_plan_hash)
```

    [1] "sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43"
    [2] "sha256:f3163ce2731f27654dde6c7033fcf58dab06c16361f359f8a0495bddb7766487"

The Python package does not offer this terminal state. Its
`mixedcheck.design_plan()` refuses it with the code E7307, so a plan
that declares it can be made in R alone. Every other plan has the same
design section, and so the same design-plan hash, in both packages.

### The plan in plain language

[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
states the plan of the trial in plain words. It names each grouping by
the variables that form it, so the classes appear as the combinations of
‘school’ and ‘class’. It states only what the variables of the groupings
imply about how they relate, such as that each of these combinations
belongs to one group of ‘school’. It never calls the classes nested in
the schools, because the plan does not record the nesting that the
declaration states.

``` r

cat(describe_plan(cluster_plan))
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
    outcome is 'post'. The model estimates an intercept and the effects of
    'arm' and 'pre'. The categorical predictor 'arm', with the levels
    'control' and 'tutoring', enters the model as one column that compares
    'tutoring' with its reference level 'control', by treatment (dummy)
    coding.

    Groups

    The observations are grouped by 'school' (12 groups) and the
    combinations of 'school' and 'class' ('school:class', 24 groups). Each
    combination of 'school' and 'class' belongs to one group of 'school'.
    Observations in the same group may be more alike than observations in
    different groups, and random effects can allow for this. The fixed
    effects describe a typical group, one whose random effects are all zero.

    For 'school', 10 degrees of freedom remain between the groups: the
    number of groups less one for each independent combination of the
    fixed-effects columns, the intercept included, that does not vary within
    them. The effect of a predictor that does not vary within these groups,
    such as 'arm', can be estimated only from the differences between the
    groups, so these degrees of freedom limit its precision.

    For the combinations of 'school' and 'class', 22 degrees of freedom
    remain between the groups: the number of groups less one for each
    independent combination of the fixed-effects columns, the intercept
    included, that does not vary within them.

    Random effects of rung 0

    The plan starts from the most complex random effects that the design
    implies: for each grouping, a random intercept and a random slope of
    each fixed effect whose variables all vary within its groups. A random
    intercept lets the average level of 'post' differ between the groups,
    and a random slope lets the effect of a predictor differ between them.
    Where a grouping has several random effects, the model also estimates
    the correlations between them, that is, whether groups that differ in
    one tend to differ in the others. Rung 0 keeps those that the design
    holds enough information to estimate:

    - For 'school': a random intercept and a random slope of 'pre', and the
      correlation between them.
    - For the combinations of 'school' and 'class': a random intercept and a
      random slope of 'pre', and the correlation between them.

    There is no random slope of 'arm' for 'school' or for the combinations
    of 'school' and 'class', because the plan treats 'arm' as constant
    within these groups, so the data cannot show whether its effect differs
    between them.

    Simpler models

    Each later rung is a simpler model that makes one change to the rung
    before it, in an order that the plan fixes before any model is fitted:

    - Rung 1: the model no longer estimates the correlations between the
      random effects for 'school', and treats them as unrelated.
    - Rung 2: the model no longer estimates the correlations between the
      random effects for the combinations of 'school' and 'class', and
      treats them as unrelated.
    - Rung 3: the random slope of 'pre' for 'school' is removed.
    - Rung 4: the random slope of 'pre' for the combinations of 'school' and
      'class' is removed.

    Rung 4, the simplest model that the plan allows, is the protected rung.
    No rung removes these random effects:

    - The random intercept for 'school', because the declaration names these
      groups as the units of a randomised assignment.
    - The random intercept for the combinations of 'school' and 'class',
      because the declaration names these groups as one of the study's
      units.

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
    sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43,
    whose formal text, written by preregistration_text(), gives the formula
    of every rung.

The plot of the random effects shows that rung 0 holds a random
intercept and a slope of `pre` for both groupings, with the intercepts
framed as protected. The plan treats the arm as constant within both
groupings.

``` r

plot_plan(cluster_plan)
```

![Random effects of rung 0 for 'school' and 'school:class'. For both
groupings, rung 0 holds the intercept, framed as protected, and the
slope of 'pre'. The term 'arm' is constant within both
groupings.](nested-designs_files/figure-html/cluster-plan-rung-0-1.png)

The ladder plot follows the four steps from rung 0 to the protected rung
4, which make the random effects of each grouping uncorrelated and then
remove the slopes of `pre`.

``` r

plot_plan(cluster_plan, which = "ladder")
```

![Random effects of rungs 0 to 4 for 'school' and 'school:class'. Rung 0
holds the intercept and the slope of 'pre' of both groupings as
correlated. Rung 1 makes those of 'school' uncorrelated, and rung 2
those of 'school:class'. Rungs 3 and 4 leave out the slope of 'pre' for
'school' and then that for 'school:class', whose cells are blank from
then on. Both intercepts are framed as protected in every rung. A row
for each engine reads 'yes' under every
rung.](nested-designs_files/figure-html/cluster-plan-ladder-1.png)

### Auditing the formula

An audit of rung 0 reads the design alone. Its checks of the assignment
find that the arm is constant within every school and that the schools
leave 10 degrees of freedom for the effect of the arm. They also find
that the random part holds an intercept for the schools, the unit of
randomisation.

``` r

cluster_rung_0 <- "post ~ 1 + arm + pre + (1 + pre | school) + (1 + pre | school:class)"
results <- audit(cluster_trial, cluster_rung_0, cluster_design,
                 plan = cluster_plan, key = key)
only(results, function(f) startsWith(f$check, "assignment."))
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    assignment.constant_within_unit (column 'arm', unit 'school'): consistent. 'arm' is constant within every level of 'school' (12 in all), the unit to which it was assigned between units, a level that is declared.
    assignment.design_df (column 'arm', unit 'school'): consistent. 'school', the unit to which 'arm' was assigned at a level between units that is declared, has 12 levels and leaves 10 degrees of freedom between them after the fixed effects.
    assignment.unit_in_random_part (column 'arm', unit 'school'): consistent. A random term on a grouping factor that matches 'school', the unit by which 'arm' was randomised, at a level between units that is declared, has an intercept or equivalent columns.

A formula that gives the classes a factor of their own, `(1 | class)`,
pools the classes labelled ‘a’ in all 12 schools into one level, and
those labelled ‘b’ into another. Such a formula is not a rung of the
plan, so it is audited without the plan, and the audit finds the error.

``` r

pooled <- audit(cluster_trial, "post ~ arm + pre + (1 | school) + (1 | class)",
                cluster_design, key = key)
only(pooled, function(f) !identical(f$status$finding$value, "consistent"))
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    structure.label_incidence (first 'class', second 'school'): consequential. Labels of 'class' that occur under more than one level of 'school': 2. The declaration states that these labels are unique only within 'school', but the model uses 'class' without 'school' in a grouping factor and so treats units with the same label as one unit. Nest 'class' in 'school' in the formula.

## A multisite trial

In a multisite trial, the arms are assigned within each site. Eight
schools take part, and within each school, half of the 20 pupils are
randomised to tutoring. In the layout below, they are the pupils with an
odd number within their school.

``` r

site_trial <- expand.grid(pupil = 1:20, school = sprintf("sch%02d", 1:8),
                          stringsAsFactors = FALSE)[, c("school", "pupil")]
row <- seq_len(nrow(site_trial))
site_trial$arm <- ifelse(site_trial$pupil %% 2 == 1, "tutoring", "control")
site_trial$pupil <- sprintf("p%03d", row)
site_trial$pre <- 10 + (row * 7) %% 23
site_trial$post <- NA_real_
head(site_trial, 3)
```

      school pupil      arm pre post
    1  sch01  p001 tutoring  17   NA
    2  sch01  p002  control  24   NA
    3  sch01  p003 tutoring  31   NA

The schools are the sites, and the pupils are nested in them. The arm
was randomised between pupils, in blocks formed by the schools.

``` r

site_design <- declaration(
  units = list(
    declare_unit("school", "school", role = "site"),
    declare_unit("pupil", "pupil", nested_in = "school",
                 id_scope = "global", role = "participant")
  ),
  observation = declare_observation(key = "pupil", unit = "pupil"),
  assignment = list(
    declare_assignment("arm", "pupil", randomised = TRUE, level = "between_unit",
                       blocks = "school")
  ),
  variables = list(
    post = declare_variable("outcome", measurement = "continuous"),
    arm = declare_variable("assigned"),
    pre = declare_variable("baseline_covariate", measurement = "continuous")
  ),
  estimands = list(declare_estimand("itt", "arm", kind = "total_effect")),
  features = "multisite",
  goal = "confirmatory"
)
site_plan <- design_plan(site_trial, "post ~ arm + pre + (1 | school)", site_design)
cat(preregistration_text(site_plan))
```

    Analysis plan

    Design-plan hash: sha256:4cf3ffb8f758d53af5714de2eee56c8241648f2567be414d035898c24b76d84a
    Plan version 0.1.0, written by mixedcheck 0.1.1 (R) with registry 0.1.0, schemas 0.1.0 and canonicaliser 0.1.0.
    This plan is not for preregistration: plans written by 0.x releases are not, until the plan schema and the canonicaliser carry versions that later releases can verify.
    The plan was frozen without reading the outcome (T0).
    Declaration hash: sha256:87334496b981bad703c6b100beda160c00c0f4512a1a8c64ae9ed5e2e38ed9b1
    Family: gaussian, with the link identity, the default when no family is given.
    Coding of 'arm': treatment contrasts against the reference level 'control', one numeric column for each other level in every formula below.

    Ceiling

    The design-implied ceiling is post ~ 1 + arm + pre + (1 + arm + pre | school), and its identifiability verdict is identified.
    Grouping factor 'school': 8 levels, 7 degrees of freedom between levels and 8 informative groups behind '1 + arm + pre | school'.

    Ladder (protected)

    Rung 0: post ~ 1 + arm + pre + (1 + arm + pre | school) (identified).
    Rung 1, decorrelating '1 + arm + pre | school': post ~ 1 + arm + pre + (1 | school) + (0 + arm | school) + (0 + pre | school) (identified).
    Rung 2, dropping '0 + pre | school': post ~ 1 + arm + pre + (1 | school) + (0 + arm | school) (identified).
    The ladder never removes the protected set: the random intercept by 'school' (replication unit) and the slope of 'arm' by 'school' (focal slope).
    Rung 2 is the protected rung.

    Stopping rule and terminal state

    The confirmatory model is the rung that the stopping rule localised_backoff, version 1, selects from this ladder.
    The operating characteristics of the rule are known only for simulated conditions until its validation study has run.
    If the protected rung fails, the analysis ends in the terminal state no confirmatory model, which reports the failure.
    The selected rung is reported with the protected rung and the adjacent rung as pre-declared sensitivity analyses.

    Execution bindings

    lme4 2.1-0 (R), lmer: sha256:262f41bdba523a90a448b4622eeb8fbd5c2d0413321f77221ff8552d5f686ec9

Here the arm varies within schools, so the ceiling holds a slope of the
arm by school. Since the arm is the focal effect, its slope is protected
together with the random intercept of the schools. The effect of
tutoring can differ between schools, and a model without that slope
would count the 160 pupils as independent evidence about an effect that
was replicated in eight schools. The ladder decorrelates the three terms
and drops the slope of `pre`, and it keeps the slope of the arm. The
identifiability checks of an audit of rung 0 show what the eight schools
support. They leave 7 degrees of freedom between them, and in every
school all three columns of the random term vary.

``` r

site_rung_0 <- "post ~ 1 + arm + pre + (1 + arm + pre | school)"
site_results <- audit(site_trial, site_rung_0, site_design, plan = site_plan,
                      key = key)
only(site_results, function(f) startsWith(f$check, "identifiability."))
```

    Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data.
    identifiability.df_budget (factor 'school'): consistent. 'school' has 8 levels and 7 degrees of freedom between levels after the fixed effects.
    identifiability.gram_rank: consistent. The design identifies every covariance parameter, the residual variance included (7 in all).
    identifiability.levels_vs_dimension (factor 'school', term '1 + arm + pre | school'): consistent. In 8 of the 8 levels of 'school', all columns of '1 + arm + pre | school' vary, and the term has 3 random effects for each level.

With the plan written before the outcome is collected, the
random-effects structures of either analysis, and the rule that will
choose among them, are fixed in advance. ‘Get started’ shows how the
outcome is then read under the plan, and how the results document
records each read.
