# describe_plan(): a plan in plain words (docs/spec/documents.md, The
# description and the plots of a plan). python/tests/test_plan_describe.py
# expects the same strings of the same plans, since both packages write the
# same text.

plan_at_zero <- function(...) {
  with_audit_time(design_plan(...), "0")
}

zoo_plan <- function(id, ...) {
  fixture <- pathology_zoo(id)
  plan_at_zero(fixture$data, fixture$formula, fixture$declaration, ...)
}

# A plan without its execution bindings, whose engines differ between the
# packages and with the engines installed.
unbound <- function(plan) {
  plan$bindings <- list()
  plan
}

# The description of a plan without its execution bindings, which both
# packages write identically.
describe_unbound <- function(plan) {
  describe_plan(unbound(plan))
}

description_lines <- function(text) {
  strsplit(text, "\n", fixed = TRUE)[[1L]]
}

# The blocks of a description, each with its lines joined by single spaces,
# and the first block that starts with a given text.
description_blocks <- function(text) {
  trimws(gsub("\\s+", " ", strsplit(text, "\n\n", fixed = TRUE)[[1L]]))
}

description_block <- function(text, start) {
  blocks <- description_blocks(text)
  blocks[startsWith(blocks, start)][1L]
}

layout_formula <- "y ~ cond + (1 | subject)"

# Twelve subjects of four rows each, with a condition that varies within
# subjects, a number of days, a number of trials, a weight and no outcome.
layout_data <- function() {
  grid <- expand.grid(t = 0:3, s = 1:12)
  data.frame(subject = sprintf("s%02d", grid$s),
             cond = ifelse((grid$s + grid$t) %% 2 == 1, "a", "b"),
             days = 1 + grid$t, n = 10, w = 1 + grid$t / 10, y = NA_real_,
             stringsAsFactors = FALSE)
}

# A declaration of the layout whose outcome 'y' has the given members.
outcome_declaration <- function(...) {
  declaration(units = list(declare_unit("subject", "subject", role = "participant")),
              variables = list(y = declare_variable("outcome", ...)))
}

# Ten subjects of three rows each, five in each condition, so that the
# condition is constant within subjects.
between_data <- function() {
  data <- expand.grid(rep = 1:3, subject = sprintf("s%02d", 1:10), stringsAsFactors = FALSE)
  data$cond <- ifelse(match(data$subject, unique(data$subject)) %% 2 == 1, "a", "b")
  data$y <- NA_real_
  data
}

# Twenty subjects of one row in each condition, so that a random slope of the
# condition cannot be told apart from the residual.
pair_data <- function() {
  data <- expand.grid(cond = c("a", "b"), subject = sprintf("s%02d", 1:20),
                      stringsAsFactors = FALSE)
  data$y <- NA_real_
  data
}

# Subjects crossed with items, as python/tests/plan_helpers.py builds them: a
# condition of two levels that varies within both, a frequency that varies
# between items, a block of three levels within subjects and a second row of
# every cell. The declaration names the effect of `term` as its focal
# estimand, with the predictor `focal` assigned.
crossed_data <- function() {
  grid <- expand.grid(i = 1:8, s = 1:12, rep = 1:2)
  data.frame(item = sprintf("i%02d", grid$i), subject = sprintf("s%02d", grid$s),
             rep = as.numeric(grid$rep),
             cond = ifelse((grid$i + grid$rep) %% 2 == 0, "a", "b"),
             freq = grid$i / 4,
             block = c("x", "y", "z")[(grid$s + grid$rep + grid$i) %% 3 + 1],
             rt = NA_real_, stringsAsFactors = FALSE)
}

crossed_declaration <- function(focal = "cond", term = focal) {
  variables <- list(rt = declare_variable("outcome", measurement = "continuous"))
  variables[[focal]] <- declare_variable("assigned")
  declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item", "rep")),
    variables = variables,
    estimands = list(declare_estimand(focal, term, kind = "total_effect")),
    features = "crossed_experiment"
  )
}

focal_interaction_plan <- function() {
  plan_at_zero(crossed_data(), "rt ~ cond * freq + (1 | subject) + (1 | item)",
               crossed_declaration(term = "cond:freq"))
}

# The two trials of the guide on nested designs: pupils in two classes of
# each of 12 schools, with the arm randomised between schools, and 20 pupils
# in each of 8 schools, with the arm randomised between pupils within
# schools.
guide_cluster_plan <- function(...) {
  cluster_trial <- expand.grid(pupil = 1:10, class = c("a", "b"),
                               school = sprintf("sch%02d", 1:12),
                               stringsAsFactors = FALSE)[, c("school", "class", "pupil")]
  row <- seq_len(nrow(cluster_trial))
  cluster_trial$pupil <- sprintf("p%03d", row)
  school_number <- as.integer(substring(cluster_trial$school, 4))
  cluster_trial$arm <- ifelse(school_number %% 2 == 1, "tutoring", "control")
  cluster_trial$pre <- 10 + (row * 7) %% 23
  cluster_trial$post <- NA_real_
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
  plan_at_zero(cluster_trial, "post ~ arm + pre + (1 | school/class)", cluster_design, ...)
}

guide_site_plan <- function(...) {
  site_trial <- expand.grid(pupil = 1:20, school = sprintf("sch%02d", 1:8),
                            stringsAsFactors = FALSE)[, c("school", "pupil")]
  row <- seq_len(nrow(site_trial))
  site_trial$arm <- ifelse(site_trial$pupil %% 2 == 1, "tutoring", "control")
  site_trial$pupil <- sprintf("p%03d", row)
  site_trial$pre <- 10 + (row * 7) %% 23
  site_trial$post <- NA_real_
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
  plan_at_zero(site_trial, "post ~ arm + pre + (1 | school)", site_design, ...)
}

# A copy of a plan with a binding for the engine `name` after its other
# bindings, holding the members given, as with_r_binding() of
# python/tests/plan_helpers.py writes one. The binding has the optimisers of
# lme4 and every rung available with a placeholder encoding, unless the
# members give others.
no_settings <- structure(list(), names = character())
available_rung <- list(availability = list(value = "available"), encoding = "y ~ 1 + (1 | g)")
unavailable_rung <- list(
  availability = list(value = "not_available", reason = "not_expressible", detail = "lme4")
)

with_binding <- function(plan, name, version, ...) {
  binding <- list(
    design_plan_hash = plan$design_plan_hash,
    language = "R",
    engine = list(name = name, version = version),
    optimisers = list(list(name = "nloptwrap", settings = no_settings),
                      list(name = "Nelder_Mead", settings = no_settings)),
    rungs = rep(list(available_rung), length(plan$design$rungs))
  )
  members <- list(...)
  binding[names(members)] <- members
  entry <- list(binding = binding, hash = canonical_hash(binding, "hashable"))
  plan$bindings <- c(plan$bindings, list(entry))
  plan
}

# The design-plan hashes of the plans described in full, which
# python/tests/test_plan_describe.py pins as well, so that both packages
# describe the same plans.
cluster_hash <- "sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43"
site_hash <- "sha256:4cf3ffb8f758d53af5714de2eee56c8241648f2567be414d035898c24b76d84a"
crossed_hash <- "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff"
one_rung_hash <- "sha256:84e5ea276a269cdcaf7f86d22d3c1704a64ac01b643cd9f934f11556bfa6da9d"

# The description of the cluster-randomised trial of the guide 'Nested designs'.
cluster_text <- c(
    "The plan in plain language",
    "",
    "This description is written from the plan alone, and it says nothing",
    "about the study that the plan does not record. The plan sets out a",
    "sequence of models, called rungs, that share the fixed effects and",
    "differ only in their random effects. Rung 0 has the most random effects,",
    "and each later rung is a little simpler. The plan is marked as not for",
    "preregistration, as every plan written by a 0.x release of mixedcheck",
    "is. The plan records that the outcome had not been read when the plan",
    "was made.",
    "",
    "Fixed effects",
    "",
    "The model is a linear mixed-effects model of the Gaussian family, which",
    "treats the outcome as normally distributed around its prediction. No",
    "family was given, so the plan uses the Gaussian family, the default. The",
    "outcome is 'post'. The model estimates an intercept and the effects of",
    "'arm' and 'pre'. The categorical predictor 'arm', with the levels",
    "'control' and 'tutoring', enters the model as one column that compares",
    "'tutoring' with its reference level 'control', by treatment (dummy)",
    "coding.",
    "",
    "Groups",
    "",
    "The observations are grouped by 'school' (12 groups) and the",
    "combinations of 'school' and 'class' ('school:class', 24 groups). Each",
    "combination of 'school' and 'class' belongs to one group of 'school'.",
    "Observations in the same group may be more alike than observations in",
    "different groups, and random effects can allow for this. The fixed",
    "effects describe a typical group, one whose random effects are all zero.",
    "",
    "For 'school', 10 degrees of freedom remain between the groups: the",
    "number of groups less one for each independent combination of the",
    "fixed-effects columns, the intercept included, that does not vary within",
    "them. The effect of a predictor that does not vary within these groups,",
    "such as 'arm', can be estimated only from the differences between the",
    "groups, so these degrees of freedom limit its precision.",
    "",
    "For the combinations of 'school' and 'class', 22 degrees of freedom",
    "remain between the groups: the number of groups less one for each",
    "independent combination of the fixed-effects columns, the intercept",
    "included, that does not vary within them.",
    "",
    "Random effects of rung 0",
    "",
    "The plan starts from the most complex random effects that the design",
    "implies: for each grouping, a random intercept and a random slope of",
    "each fixed effect whose variables all vary within its groups. A random",
    "intercept lets the average level of 'post' differ between the groups,",
    "and a random slope lets the effect of a predictor differ between them.",
    "Where a grouping has several random effects, the model also estimates",
    "the correlations between them, that is, whether groups that differ in",
    "one tend to differ in the others. Rung 0 keeps those that the design",
    "holds enough information to estimate:",
    "",
    "- For 'school': a random intercept and a random slope of 'pre', and the",
    "  correlation between them.",
    "- For the combinations of 'school' and 'class': a random intercept and a",
    "  random slope of 'pre', and the correlation between them.",
    "",
    "There is no random slope of 'arm' for 'school' or for the combinations",
    "of 'school' and 'class', because the plan treats 'arm' as constant",
    "within these groups, so the data cannot show whether its effect differs",
    "between them.",
    "",
    "Simpler models",
    "",
    "Each later rung is a simpler model that makes one change to the rung",
    "before it, in an order that the plan fixes before any model is fitted:",
    "",
    "- Rung 1: the model no longer estimates the correlations between the",
    "  random effects for 'school', and treats them as unrelated.",
    "- Rung 2: the model no longer estimates the correlations between the",
    "  random effects for the combinations of 'school' and 'class', and",
    "  treats them as unrelated.",
    "- Rung 3: the random slope of 'pre' for 'school' is removed.",
    "- Rung 4: the random slope of 'pre' for the combinations of 'school' and",
    "  'class' is removed.",
    "",
    "Rung 4, the simplest model that the plan allows, is the protected rung.",
    "No rung removes these random effects:",
    "",
    "- The random intercept for 'school', because the declaration names these",
    "  groups as the units of a randomised assignment.",
    "- The random intercept for the combinations of 'school' and 'class',",
    "  because the declaration names these groups as one of the study's",
    "  units.",
    "",
    "A rule fixed in advance, 'localised_backoff' (version 1), chooses the",
    "rung for the confirmatory analysis. It starts at rung 0 and moves to the",
    "next rung when a fit does not converge. When a fit finds no variation",
    "between the groups in random effects that the plan does not protect, it",
    "moves to the next rung that removes them, and otherwise it keeps the",
    "rung. It never moves past the protected rung. How well the rule works is",
    "known only from simulations until its validation study has run. If even",
    "the protected rung cannot be estimated, no confirmatory model is",
    "reported.",
    "",
    "Engines",
    "",
    "The plan records no engine, so it does not say which software can",
    "express each rung.",
    "",
    "This description belongs to the plan with the design-plan hash",
    "sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43,",
    "whose formal text, written by preregistration_text(), gives the formula",
    "of every rung."
)

# The description of the multisite trial of the guide 'Nested designs'.
site_text <- c(
    "The plan in plain language",
    "",
    "This description is written from the plan alone, and it says nothing",
    "about the study that the plan does not record. The plan sets out a",
    "sequence of models, called rungs, that share the fixed effects and",
    "differ only in their random effects. Rung 0 has the most random effects,",
    "and each later rung is a little simpler. The plan is marked as not for",
    "preregistration, as every plan written by a 0.x release of mixedcheck",
    "is. The plan records that the outcome had not been read when the plan",
    "was made.",
    "",
    "Fixed effects",
    "",
    "The model is a linear mixed-effects model of the Gaussian family, which",
    "treats the outcome as normally distributed around its prediction. No",
    "family was given, so the plan uses the Gaussian family, the default. The",
    "outcome is 'post'. The model estimates an intercept and the effects of",
    "'arm' and 'pre'. The categorical predictor 'arm', with the levels",
    "'control' and 'tutoring', enters the model as one column that compares",
    "'tutoring' with its reference level 'control', by treatment (dummy)",
    "coding.",
    "",
    "Groups",
    "",
    "The observations are grouped by 'school' (8 groups). Observations in the",
    "same group may be more alike than observations in different groups, and",
    "random effects can allow for this. The fixed effects describe a typical",
    "group, one whose random effects are all zero.",
    "",
    "For 'school', 7 degrees of freedom remain between the groups: the number",
    "of groups less one for each independent combination of the fixed-effects",
    "columns, the intercept included, that does not vary within them.",
    "",
    "Random effects of rung 0",
    "",
    "The plan starts from the most complex random effects that the design",
    "implies: for each grouping, a random intercept and a random slope of",
    "each fixed effect whose variables all vary within its groups. A random",
    "intercept lets the average level of 'post' differ between the groups,",
    "and a random slope lets the effect of a predictor differ between them.",
    "Where a grouping has several random effects, the model also estimates",
    "the correlations between them, that is, whether groups that differ in",
    "one tend to differ in the others. Rung 0 keeps those that the design",
    "holds enough information to estimate:",
    "",
    "- For 'school': a random intercept and random slopes of 'arm' and 'pre',",
    "  and the correlations between them.",
    "",
    "Simpler models",
    "",
    "Each later rung is a simpler model that makes one change to the rung",
    "before it, in an order that the plan fixes before any model is fitted:",
    "",
    "- Rung 1: the model no longer estimates the correlations between the",
    "  random effects for 'school', and treats them as unrelated.",
    "- Rung 2: the random slope of 'pre' for 'school' is removed.",
    "",
    "Rung 2, the simplest model that the plan allows, is the protected rung.",
    "A focal estimand is a quantity that the study sets out to estimate. No",
    "rung removes these random effects:",
    "",
    "- The random intercept for 'school', because the declaration names these",
    "  groups as one of the study's units.",
    "- The random slope of 'arm' for 'school', because the declaration names",
    "  a focal estimand for 'arm', and 'arm' varies within these groups.",
    "",
    "A rule fixed in advance, 'localised_backoff' (version 1), chooses the",
    "rung for the confirmatory analysis. It starts at rung 0 and moves to the",
    "next rung when a fit does not converge. When a fit finds no variation",
    "between the groups in random effects that the plan does not protect, it",
    "moves to the next rung that removes them, and otherwise it keeps the",
    "rung. It never moves past the protected rung. How well the rule works is",
    "known only from simulations until its validation study has run. If even",
    "the protected rung cannot be estimated, no confirmatory model is",
    "reported.",
    "",
    "Engines",
    "",
    "The plan records no engine, so it does not say which software can",
    "express each rung.",
    "",
    "This description belongs to the plan with the design-plan hash",
    "sha256:4cf3ffb8f758d53af5714de2eee56c8241648f2567be414d035898c24b76d84a,",
    "whose formal text, written by preregistration_text(), gives the formula",
    "of every rung."
)

# The description of the crossed fixture Z05N of the pathology zoo.
crossed_text <- c(
    "The plan in plain language",
    "",
    "This description is written from the plan alone, and it says nothing",
    "about the study that the plan does not record. The plan sets out a",
    "sequence of models, called rungs, that share the fixed effects and",
    "differ only in their random effects. Rung 0 has the most random effects,",
    "and each later rung is a little simpler. The plan is marked as not for",
    "preregistration, as every plan written by a 0.x release of mixedcheck",
    "is. The plan records that the outcome had not been read when the plan",
    "was made.",
    "",
    "Fixed effects",
    "",
    "The model is a linear mixed-effects model of the Gaussian family, which",
    "treats the outcome as normally distributed around its prediction. No",
    "family was given, so the plan uses the Gaussian family, the default. The",
    "outcome is 'y'. The model estimates an intercept and the effect of",
    "'cond'. The categorical predictor 'cond', with the levels 'a' and 'b',",
    "enters the model as one column that compares 'b' with its reference",
    "level 'a', by treatment (dummy) coding.",
    "",
    "Groups",
    "",
    "The observations are grouped by 'subject' (16 groups) and 'item' (12",
    "groups). Observations in the same group may be more alike than",
    "observations in different groups, and random effects can allow for this.",
    "The fixed effects describe a typical group, one whose random effects are",
    "all zero.",
    "",
    "For 'subject', 15 degrees of freedom remain between the groups: the",
    "number of groups less one for each independent combination of the",
    "fixed-effects columns, the intercept included, that does not vary within",
    "them.",
    "",
    "For 'item', 11 degrees of freedom remain between the groups: the number",
    "of groups less one for each independent combination of the fixed-effects",
    "columns, the intercept included, that does not vary within them.",
    "",
    "Random effects of rung 0",
    "",
    "The plan starts from the most complex random effects that the design",
    "implies: for each grouping, a random intercept and a random slope of",
    "each fixed effect whose variables all vary within its groups. A random",
    "intercept lets the average level of 'y' differ between the groups, and a",
    "random slope lets the effect of a predictor differ between them. Where a",
    "grouping has several random effects, the model also estimates the",
    "correlations between them, that is, whether groups that differ in one",
    "tend to differ in the others. Rung 0 keeps those that the design holds",
    "enough information to estimate:",
    "",
    "- For 'subject': a random intercept and a random slope of 'cond', and",
    "  the correlation between them.",
    "- For 'item': a random intercept and a random slope of 'cond', and the",
    "  correlation between them.",
    "",
    "Simpler models",
    "",
    "Each later rung is a simpler model that makes one change to the rung",
    "before it, in an order that the plan fixes before any model is fitted:",
    "",
    "- Rung 1: the model no longer estimates the correlations between the",
    "  random effects for 'subject', and treats them as unrelated.",
    "- Rung 2: the model no longer estimates the correlations between the",
    "  random effects for 'item', and treats them as unrelated.",
    "- Rung 3: the random slope of 'cond' for 'subject' is removed.",
    "- Rung 4: the random slope of 'cond' for 'item' is removed.",
    "",
    "The declaration names no focal estimand for this model, so no random",
    "effect is protected and no rule chooses between the rungs. The rungs are",
    "simpler models to compare, and every rung keeps the random intercept of",
    "each grouping of rung 0.",
    "",
    "Engines",
    "",
    "The plan records no engine, so it does not say which software can",
    "express each rung.",
    "",
    "This description belongs to the plan with the design-plan hash",
    "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff,",
    "whose formal text, written by preregistration_text(), gives the formula",
    "of every rung."
)

# The description of a plan of one rung without a declaration, whose condition
# is constant within subjects.
one_rung_text <- c(
    "The plan in plain language",
    "",
    "This description is written from the plan alone, and it says nothing",
    "about the study that the plan does not record. The plan sets out one",
    "model, called rung 0. The plan is marked as not for preregistration, as",
    "every plan written by a 0.x release of mixedcheck is. The plan records",
    "that the outcome had not been read when the plan was made.",
    "",
    "Fixed effects",
    "",
    "The model is a linear mixed-effects model of the Gaussian family, which",
    "treats the outcome as normally distributed around its prediction. No",
    "family was given, so the plan uses the Gaussian family, the default. The",
    "outcome is 'y'. The model estimates an intercept and the effect of",
    "'cond'. The categorical predictor 'cond', with the levels 'a' and 'b',",
    "enters the model as one column that compares 'b' with its reference",
    "level 'a', by treatment (dummy) coding.",
    "",
    "Groups",
    "",
    "The observations are grouped by 'subject' (10 groups). Observations in",
    "the same group may be more alike than observations in different groups,",
    "and random effects can allow for this. The fixed effects describe a",
    "typical group, one whose random effects are all zero.",
    "",
    "Random effects of rung 0",
    "",
    "The plan starts from the most complex random effects that the design",
    "implies: for each grouping, a random intercept and a random slope of",
    "each fixed effect whose variables all vary within its groups. A random",
    "intercept lets the average level of 'y' differ between the groups, and a",
    "random slope lets the effect of a predictor differ between them. Rung 0",
    "keeps those that the design holds enough information to estimate:",
    "",
    "- For 'subject': a random intercept.",
    "",
    "There is no random slope of 'cond' for 'subject', because the plan",
    "treats 'cond' as constant within these groups, so the data cannot show",
    "whether its effect differs between them.",
    "",
    "Simpler models",
    "",
    "The plan has no simpler model than rung 0.",
    "",
    "The plan was built without a declaration, so no random effect is",
    "protected.",
    "",
    "Engines",
    "",
    "The plan records no engine, so it does not say which software can",
    "express each rung.",
    "",
    "This description belongs to the plan with the design-plan hash",
    "sha256:84e5ea276a269cdcaf7f86d22d3c1704a64ac01b643cd9f934f11556bfa6da9d,",
    "whose formal text, written by preregistration_text(), gives the formula",
    "of every rung."
)

# On CRAN, twelve of the tests below run, which between them reach every
# section of the description: the exact texts of the cluster-randomised trial
# and of a plan of one rung, the text of the multisite trial read from a plan
# file, the phrases of terms, counts and numbers, the sentences of every
# family, the access to the outcome, a protected slope that complex_intercepts
# replaces, the reasons for the protected slopes of a focal interaction, a
# protected plan of one rung, the sentences of every rule, those of the
# terminal state cluster_robust_cr2 and the engines. The others, which state
# further cases of the same sections, are skipped there. CI runs every test.
test_that("the description of the guide's cluster-randomised trial is exact", {
  plan <- guide_cluster_plan()
  expect_identical(plan$design_plan_hash, cluster_hash)
  text <- describe_unbound(plan)
  expect_identical(description_lines(text), cluster_text)
  expect_true(endsWith(text, "\n"))
})

test_that("the description of the guide's multisite trial is exact", {
  skip_on_cran()
  plan <- guide_site_plan()
  expect_identical(plan$design_plan_hash, site_hash)
  expect_identical(description_lines(describe_unbound(plan)), site_text)
})

test_that("the description of a crossed fixture is exact", {
  skip_on_cran()
  plan <- zoo_plan("Z05N")
  expect_identical(plan$design_plan_hash, crossed_hash)
  expect_identical(description_lines(describe_unbound(plan)), crossed_text)
})

test_that("the description of a plan of one rung is exact", {
  plan <- plan_at_zero(between_data(), layout_formula)
  expect_identical(plan$design_plan_hash, one_rung_hash)
  expect_identical(description_lines(describe_unbound(plan)), one_rung_text)
})

test_that("the text is wrapped at spaces into lines of at most 72 code points", {
  skip_on_cran()
  texts <- list(paste0(paste(cluster_text, collapse = "\n"), "\n"),
                describe_unbound(zoo_plan("Z07N")), describe_unbound(zoo_plan("Z14N")))
  for (text in texts) {
    lines <- description_lines(text)
    expect_true(endsWith(text, ".\n"))
    expect_false(grepl("\n\n\n", text, fixed = TRUE))
    expect_true(all(nchar(lines, type = "chars") <= 72L))
    expect_true(all(lines == trimws(lines) | startsWith(lines, "  ")))
  }
  # A word longer than a line stands on a line of its own, an item of a list
  # continues after two spaces, and a line counts code points, not bytes.
  wrap <- mixedcheck:::wrap_text
  expect_identical(wrap("a bb ccc", 4L), c("a bb", "ccc"))
  long <- strrep("x", 80L)
  expect_identical(wrap(paste("a", long, "b"), 72L), c("a", long, "b"))
  expect_identical(wrap(paste(strrep("ü", 69L), "ab"), 72L),
                   paste(strrep("ü", 69L), "ab"))
  expect_identical(mixedcheck:::plan_list("one line"), "- one line")
  lines <- mixedcheck:::plan_list(paste(rep("word", 30L), collapse = " "))
  expect_true(startsWith(lines[1L], "- word") && all(startsWith(lines[-1L], "  word")))
  expect_true(all(nchar(lines, type = "chars") <= 72L))
})

test_that("a description validates its plan first and reads a plan file", {
  plan <- unbound(guide_site_plan())
  path <- tempfile(fileext = ".json")
  on.exit(unlink(path), add = TRUE)
  writeBin(canonical_bytes(plan, "hashable"), path)
  expect_identical(description_lines(describe_plan(path)), site_text)
  # The design-plan hash covers the rule and its parameters.
  plan$design$rule$parameters <- list(alpha = "0.05")
  issue <- tryCatch(describe_plan(plan), mixedcheck_error = function(e) e$issues[[1L]])
  expect_identical(paste(issue$code, issue$pointer), "E1321 /design_plan_hash")
})

test_that("terms, counts and numbers are written as the specification phrases them", {
  # The terms that '||' splits from one term carry a level for each variable,
  # also in an interaction, so that they read apart.
  term_text <- function(...) {
    parts <- mixedcheck:::plan_term_parts(list(variables = list(...)))
    mixedcheck:::plan_term_text(parts$variables, parts$labels)
  }
  expect_identical(term_text(list(variable = "cond", level = "b")), "'cond' at level 'b'")
  expect_identical(term_text(list(variable = "cond", level = 2L), list(variable = "freq")),
                   "the interaction of 'cond' at level '2' and 'freq'")
  expect_identical(term_text(list(variable = "cond", level = "b"),
                             list(variable = "task", level = TRUE)),
                   "the interaction of 'cond' at level 'b' and 'task' at level 'true'")
  counts <- vapply(list(1L, 12L, list(below = 5L), list(suppressed = "dominance")),
                   mixedcheck:::plan_groups_text, "")
  expect_identical(counts, c("1 group", "12 groups", "fewer than 5 groups",
                             "a withheld number of groups"))
  expect_identical(vapply(c(1L, 3L, 9L, 10L, 12L), mixedcheck:::plan_words, ""),
                   c("one", "three", "nine", "10", "12"))
})

# The sentences of each family that open the paragraph on the fixed effects.
family_sentences <- list(
  gaussian = paste(
    "The model is a linear mixed-effects model of the Gaussian family, which treats the",
    "outcome as normally distributed around its prediction."
  ),
  binomial = paste(
    "The model is a generalised linear mixed-effects model of the binomial family, which",
    "suits an outcome of events out of a number of trials or of two categories. With the",
    "logit link, its effects act on the log-odds of the event, the logarithm of the odds",
    "that it occurs, so a positive effect makes the event more likely."
  ),
  poisson = paste(
    "The model is a generalised linear mixed-effects model of the Poisson family, which",
    "suits a count. With the log link, its effects act on the logarithm of the expected",
    "count, so a positive effect raises the expected count."
  ),
  negative_binomial = paste(
    "The model is a generalised linear mixed-effects model of the negative binomial",
    "family, which suits a count. With the log link, its effects act on the logarithm of",
    "the expected count, so a positive effect raises the expected count."
  ),
  beta = paste(
    "The model is a generalised linear mixed-effects model of the beta family, which suits",
    "a proportion between 0 and 1. With the logit link, its effects act on the log-odds of",
    "the expected proportion, so a positive effect raises the expected proportion."
  ),
  gamma = paste(
    "The model is a generalised linear mixed-effects model of the gamma family, which",
    "suits a positive continuous outcome. With the inverse link, its effects act on the",
    "reciprocal of the expected outcome, so a positive effect lowers the expected",
    "outcome."
  ),
  inverse_gaussian = paste(
    "The model is a generalised linear mixed-effects model of the inverse Gaussian family,",
    "which suits a positive continuous outcome. With the 1/mu^2 link, its effects act on",
    "the reciprocal of the square of the expected outcome, so a positive effect lowers",
    "the expected outcome."
  ),
  cumulative = paste(
    "The model is a cumulative link mixed-effects model for an ordered outcome. With the",
    "logit link, its effects act on the log-odds of the outcome lying above each",
    "threshold between two adjacent categories, so a positive effect makes higher",
    "categories more likely."
  )
)

# What a random intercept lets differ between the groups, for each family.
family_levels <- list(
  gaussian = "the average level of 'y'",
  binomial = "the log-odds of the event",
  poisson = "the logarithm of the expected count",
  negative_binomial = "the logarithm of the expected count",
  beta = "the log-odds of the expected proportion",
  gamma = "the reciprocal of the expected outcome",
  inverse_gaussian = "the reciprocal of the square of the expected outcome",
  cumulative = "the log-odds of the outcome lying above each threshold"
)

cond_coding <- paste(
  "The categorical predictor 'cond', with the levels 'a' and 'b', enters the model as one",
  "column that compares 'b' with its reference level 'a', by treatment (dummy) coding."
)
intercept_and_cond <- "The model estimates an intercept and the effect of 'cond'."
by_default <- "No family was given, so the plan uses the Gaussian family, the default."
from_declaration <- paste(
  "No family was given, so the plan takes it from the measurement that the declaration",
  "gives 'y'."
)
subject_groups <- paste(
  "The observations are grouped by 'subject' (12 groups). Observations in the same group",
  "may be more alike than observations in different groups, and random effects can allow",
  "for this."
)
typical_group <- paste(
  "The fixed effects describe a typical group, one whose random effects are all",
  "zero."
)
not_gaussian <- paste(
  "For this family, the effects in a typical group can differ from the average effects over",
  "all groups."
)
rung_0 <- paste(
  "The plan starts from the most complex random effects that the design implies: for each",
  "grouping, a random intercept and a random slope of each fixed effect whose variables",
  "all vary within its groups."
)
correlations <- paste(
  "Where a grouping has several random effects, the model also estimates the correlations",
  "between them, that is, whether groups that differ in one tend to differ in the others."
)
identified <- "Rung 0 keeps those that the design holds enough information to estimate:"
not_ruled_out <- paste(
  "For this family, the check of the design can show that it holds too little information",
  "to estimate a random effect, but not that it holds enough, so rung 0 keeps those that",
  "the check does not rule out:"
)

# For each case, the family, how the plan is built and the sentences that
# follow those of the family.
family_cases <- list(
  gaussian_by_default = list(
    family = "gaussian",
    build = function() plan_at_zero(layout_data(), layout_formula),
    sentences = paste(by_default, "The outcome is 'y'.", intercept_and_cond, cond_coding)
  ),
  binomial_with_an_event_level = list(
    family = "binomial",
    build = function() {
      plan_at_zero(layout_data(), layout_formula,
                   outcome_declaration(measurement = "binary", event_level = 1),
                   family = "binomial")
    },
    sentences = paste("The outcome is 'y', with '1' counted as the event.", intercept_and_cond,
                      cond_coding)
  ),
  binomial_with_trials = list(
    family = "binomial",
    build = function() {
      plan_at_zero(layout_data(), layout_formula,
                   outcome_declaration(measurement = "binomial", trials = "n"))
    },
    sentences = paste(from_declaration,
                      "The outcome is 'y', a number of events out of the trials in 'n'.",
                      intercept_and_cond, cond_coding)
  ),
  poisson_from_the_declaration = list(
    family = "poisson",
    build = function() {
      plan_at_zero(layout_data(), layout_formula,
                   outcome_declaration(measurement = "count", exposure_column = "days",
                                       exposure_scale = "raw"))
    },
    sentences = paste(
      from_declaration, "The outcome is 'y'.", intercept_and_cond, cond_coding,
      "It also adds the natural logarithm of 'days' to the logarithm of the expected count",
      "as an offset, with a coefficient fixed at 1."
    )
  ),
  negative_binomial = list(
    family = "negative_binomial",
    build = function() plan_at_zero(layout_data(), layout_formula, family = "negative_binomial"),
    sentences = paste("The outcome is 'y'.", intercept_and_cond, cond_coding)
  ),
  beta = list(
    family = "beta",
    build = function() plan_at_zero(layout_data(), layout_formula, family = "beta"),
    sentences = paste("The outcome is 'y'.", intercept_and_cond, cond_coding)
  ),
  gamma = list(
    family = "gamma",
    build = function() plan_at_zero(layout_data(), layout_formula, family = "gamma"),
    sentences = paste("The outcome is 'y'.", intercept_and_cond, cond_coding)
  ),
  inverse_gaussian = list(
    family = "inverse_gaussian",
    build = function() plan_at_zero(layout_data(), layout_formula, family = "inverse_gaussian"),
    sentences = paste("The outcome is 'y'.", intercept_and_cond, cond_coding)
  ),
  cumulative = list(
    family = "cumulative",
    build = function() plan_at_zero(layout_data(), layout_formula, family = "cumulative"),
    sentences = paste(
      "The outcome is 'y'. The model estimates a threshold between each pair of adjacent",
      "categories of the outcome and the effect of 'cond'.", cond_coding
    )
  )
)

test_that("each family has its sentences", {
  for (case in names(family_cases)) {
    entry <- family_cases[[case]]
    plan <- entry$build()
    family <- entry$family
    expect_identical(plan$design$family$name, family, info = case)
    text <- describe_unbound(plan)
    expect_identical(description_block(text, "The model is"),
                     paste(family_sentences[[family]], entry$sentences), info = case)
    typical <- if (family == "gaussian") typical_group else paste(typical_group, not_gaussian)
    expect_identical(description_block(text, "The observations"),
                     paste(subject_groups, typical), info = case)
    keeps <- if (family == "gaussian") identified else not_ruled_out
    expect_identical(description_block(text, "The plan starts"), paste(
      rung_0, "A random intercept lets", family_levels[[family]],
      "differ between the groups, and a random slope lets the effect of a predictor differ",
      "between them.", correlations, keeps
    ), info = case)
  }
})

test_that("the degrees of freedom of a cumulative model count its thresholds as one", {
  skip_on_cran()
  df_paragraph <- function(family) {
    description_block(describe_unbound(plan_at_zero(layout_data(), layout_formula,
                                                    family = family)), "For 'subject'")
  }
  expect_identical(df_paragraph("gaussian"), paste(
    "For 'subject', 11 degrees of freedom remain between the groups: the number of groups",
    "less one for each independent combination of the fixed-effects columns, the intercept",
    "included, that does not vary within them."))
  expect_identical(df_paragraph("cumulative"), paste(
    "For 'subject', 11 degrees of freedom remain between the groups: the number of groups",
    "less one for each independent combination of the fixed-effects columns, the thresholds",
    "counted as one, that does not vary within them."))
})

test_that("the outcome and the fixed effects are stated", {
  skip_on_cran()
  fixed <- function(formula, ...) {
    description_block(describe_unbound(plan_at_zero(layout_data(), formula, ...)),
                      "The model is")
  }
  opening <- paste(family_sentences$gaussian, by_default)
  expect_identical(fixed("~ cond + (1 | subject)"), paste(
    opening, "The formula names no outcome.", intercept_and_cond, cond_coding))
  expect_identical(fixed("log(n) ~ cond + (1 | subject)"), paste(
    opening, "The outcome is the natural logarithm of 'n'.", intercept_and_cond, cond_coding))
  expect_identical(fixed("y ~ 1 + (1 | subject)"), paste(
    opening, "The outcome is 'y'. The model estimates an intercept and no other fixed effect."))
  expect_identical(fixed("y ~ 0 + (1 | subject)"), paste(
    opening, "The outcome is 'y'. The model has no fixed effects."))
  expect_identical(fixed("y ~ 1 + (1 | subject)", family = "cumulative"), paste(
    family_sentences$cumulative, "The outcome is 'y'. The model estimates a threshold",
    "between each pair of adjacent categories of the outcome and no other fixed effect."))
  expect_identical(fixed("y ~ cond + offset(days) + offset(log(n)) + (1 | subject)"), paste(
    opening, "The outcome is 'y'.", intercept_and_cond, cond_coding,
    "It also adds 'days' and the natural logarithm of 'n' to its prediction as offsets,",
    "each with a coefficient fixed at 1."))
  # A logged offset comes after the others, whatever the order of the formula.
  expect_identical(fixed("y ~ cond + offset(log(n)) + offset(days) + (1 | subject)"), paste(
    opening, "The outcome is 'y'.", intercept_and_cond, cond_coding,
    "It also adds 'days' and the natural logarithm of 'n' to its prediction as offsets,",
    "each with a coefficient fixed at 1."))
  expect_identical(fixed(layout_formula, weights = "w"), paste(
    opening, "The outcome is 'y'.", intercept_and_cond, cond_coding,
    "Each observation is weighted by 'w'."))
  expect_true(startsWith(description_block(describe_unbound(zoo_plan("Z14N")), "The model is"),
                         paste(opening, "The outcome is 'y'. The model estimates an intercept",
                               "and the effects of 'A', 'B' and the interaction of 'A' and 'B'.",
                               "The categorical predictor 'A'")))
  # The sentence on a random intercept names the outcome as the formula
  # writes it.
  outcomes <- c("~ cond + (1 | subject)" = "the outcome",
                "log(n) ~ cond + (1 | subject)" = "the natural logarithm of 'n'")
  for (formula in names(outcomes)) {
    text <- describe_unbound(plan_at_zero(layout_data(), formula))
    expect_true(grepl(paste("A random intercept lets the average level of", outcomes[[formula]],
                            "differ"), description_block(text, "The plan starts"), fixed = TRUE))
  }
  # Without fixed effects, no typical group is described.
  text <- describe_unbound(plan_at_zero(layout_data(), "y ~ 0 + (1 | subject)"))
  expect_identical(description_block(text, "The observations"), subject_groups)
})

test_that("the coding of each categorical predictor is stated", {
  skip_on_cran()
  fixed <- function(plan) description_block(describe_unbound(plan), "The model is")
  sum_coding <- list(cond = list(contrast = "sum"))
  two_levels <- plan_at_zero(layout_data(), layout_formula, coding = sum_coding)
  expect_true(endsWith(fixed(two_levels), paste(
    intercept_and_cond, "The categorical predictor 'cond', with the levels 'a' and 'b',",
    "enters the model as one column that compares 'b' with the average of its two levels,",
    "by sum (effect) coding, the reference level 'a' taking -1.")))
  expect_true(endsWith(fixed(zoo_plan("Z07N", coding = sum_coding)), paste(
    "The model estimates an intercept and the effects of 'cond'. The categorical predictor",
    "'cond', with the levels 'A', 'B' and 'C', enters the model as two columns that",
    "compare each of its levels other than 'A' with the average of all its levels, by sum",
    "(effect) coding, the reference level taking -1 in every column.")))
  simple <- plan_at_zero(layout_data(), layout_formula,
                         coding = list(cond = list(contrast = "simple")))
  expect_true(endsWith(fixed(simple), paste(
    "enters the model as one column that compares 'b' with its reference level 'a', by",
    "simple coding.")))
  expect_true(endsWith(fixed(zoo_plan("Z07N")), paste(
    "enters the model as two columns that compare each of its other levels with its",
    "reference level 'A', by treatment (dummy) coding.")))
  # The predictors follow the order of the fixed terms.
  expect_true(endsWith(fixed(zoo_plan("Z08N")), paste(
    "The model estimates an intercept and the effects of 'arm' and 'school'. The",
    "categorical predictor 'arm', with the levels 'control' and 'tutoring', enters the",
    "model as one column that compares 'tutoring' with its reference level 'control', by",
    "treatment (dummy) coding. The categorical predictor 'school', with the levels 'S1',",
    "'S2', 'S3' and 'S4', enters the model as three columns that compare each of its other",
    "levels with its reference level 'S1', by treatment (dummy) coding.")))
})

test_that("a model without an intercept is stated as such", {
  skip_on_cran()
  formula <- "y ~ 0 + days + cond:days + (1 | subject)"
  text <- describe_unbound(plan_at_zero(layout_data(), formula))
  expect_true(endsWith(description_block(text, "The model is"), paste(
    "The outcome is 'y'. The model has no intercept and estimates the effects of 'days' and",
    "the interaction of 'days' and 'cond'. The categorical predictor 'cond', with the levels",
    "'a' and 'b', enters the model as one column of treatment (dummy) coding with the",
    "reference level 'a'.")))
  expect_identical(description_block(text, "For 'subject'"), paste(
    "For 'subject', 12 degrees of freedom remain between the groups: the number of groups",
    "less one for each independent combination of the fixed-effects columns that does not",
    "vary within them."))
  summed <- plan_at_zero(layout_data(), formula,
                         coding = list(cond = list(contrast = "sum")))
  expect_true(endsWith(description_block(describe_unbound(summed), "The model is"), paste(
    "enters the model as one column of sum (effect) coding with the reference level",
    "'a'.")))
})

t1_opening <- paste(
  "This description is written from the plan alone, and it says nothing about the study",
  "that the plan does not record. The plan sets out a sequence of models, called rungs,",
  "that share the fixed effects and differ only in their random effects. Rung 0 has the",
  "most random effects, and each later rung is a little simpler. The plan is marked as",
  "not for preregistration, as every plan written by a 0.x release of mixedcheck is.",
  "The plan records that the outcome had been read on its own or by group (tier T1)",
  "when the plan was made, so its choices may reflect the outcome."
)

t2_opening <- paste(
  "This description is written from the plan alone, and it says nothing about the study",
  "that the plan does not record. The plan sets out a sequence of models, called rungs,",
  "that share the fixed effects and differ only in their random effects. Rung 0 has the",
  "most random effects, and each later rung is a little simpler. The plan is marked as",
  "not for preregistration, as every plan written by a 0.x release of mixedcheck is.",
  "The plan records that the outcome had been related to the predictors (tier T2) when",
  "the plan was made, so its choices may reflect the outcome."
)

counts_blocks <- c(
  paste(
    "The observations are grouped by 'subject' (fewer than 10 groups) and 'item' (a",
    "withheld number of groups). The privacy filter withholds the numbers of groups",
    "marked as withheld. Observations in the same group may be more alike than",
    "observations in different groups, and random effects can allow for this. The fixed",
    "effects describe a typical group, one whose random effects are all zero."
  ),
  paste(
    "For 'item', 1 degree of freedom remains between the groups: the number of groups",
    "less one for each independent combination of the fixed-effects columns, the intercept",
    "included, that does not vary within them."
  )
)

nested_groups <- paste(
  "The observations are grouped by 'subject' (12 groups), the combinations of 'subject'",
  "and 'item' ('subject:item', 96 groups) and the combinations of 'subject', 'item' and",
  "'rep' ('subject:item:rep', 192 groups). Each combination of 'subject' and 'item'",
  "belongs to one group of 'subject'. Each combination of 'subject', 'item' and 'rep'",
  "belongs to one group of 'subject' and one combination of 'subject' and 'item'.",
  "Observations in the same group may be more alike than observations in different",
  "groups, and random effects can allow for this. The fixed effects describe a typical",
  "group, one whose random effects are all zero."
)

crossed_groups <- paste(
  "The observations are grouped by 'subject' (12 groups), 'item' (12 groups) and the",
  "combinations of 'subject' and 'item' ('subject:item', 144 groups). Each combination",
  "of 'subject' and 'item' belongs to one group of 'subject' and one group of 'item'.",
  "Observations in the same group may be more alike than observations in different",
  "groups, and random effects can allow for this. The fixed effects describe a typical",
  "group, one whose random effects are all zero."
)

subject_rep_groups <- paste(
  "The observations are grouped by 'subject' (12 groups) and the combinations of",
  "'subject' and 'rep' ('subject:rep', 24 groups). Each combination of 'subject' and",
  "'rep' belongs to one group of 'subject'. Observations in the same group may be more",
  "alike than observations in different groups, and random effects can allow for this.",
  "The fixed effects describe a typical group, one whose random effects are all zero."
)

combination_groups <- paste(
  "The observations are grouped by the combinations of 'subject' and 'item'",
  "('subject:item', 96 groups). Observations in the same group may be more alike than",
  "observations in different groups, and random effects can allow for this. The fixed",
  "effects describe a typical group, one whose random effects are all zero."
)

nested_left_out <- paste(
  "Rung 0 leaves out the random slope of 'cond' for the combinations of 'subject' and",
  "'item' and any random effect for the combinations of 'subject', 'item' and 'rep',",
  "because the design cannot tell them apart from the other parts of the model: the",
  "fixed effects, the random effects kept before and the residual variation."
)

crossed_left_out <- paste(
  "Rung 0 leaves out any random effect for the combinations of 'subject' and 'item',",
  "because the design cannot tell it apart from the other parts of the model: the",
  "fixed effects, the random effects kept before and the residual variation."
)

slope_left_out <- paste(
  "Rung 0 leaves out the random slope of 'cond' for 'subject', because the design cannot",
  "tell it apart from the other parts of the model: the fixed effects, the random effects",
  "kept before and the residual variation."
)

class_constant <- paste(
  "There are no random slopes of 'arm' and 'school' for 'class', because the plan",
  "treats them as constant within these groups, so the data cannot show whether their",
  "effects differ between them."
)

interaction_constant <- paste(
  "There is no random slope of 'A' for 'subject', because the plan treats 'A' as",
  "constant within these groups, so the data cannot show whether its effect differs",
  "between them. There is no random slope of the interaction of 'A' and 'B' for",
  "'subject', because the plan gives a random slope only to a term whose variables all",
  "vary within the groups."
)

item_constant <- paste(
  "There is no random slope of 'freq' for 'item', because the plan treats 'freq' as",
  "constant within these groups, so the data cannot show whether its effect differs",
  "between them. There is no random slope of the interaction of 'cond' and 'freq' for",
  "'item', because the plan gives a random slope only to a term whose variables all",
  "vary within the groups."
)

complex_steps <- paste(
  "- Rung 1: the random slope of 'cond' for 'subject' takes a simpler form, a random",
  "intercept for each level of 'cond' within each group. The effect of 'cond' can still",
  "differ between the groups, but a group that lies above the average at one level of",
  "'cond' can no longer tend to lie below it at another. - Rung 2: the random slope of",
  "'cond' for 'item' takes a simpler form, a random intercept for each level of 'cond'",
  "within each group. The effect of 'cond' can still differ between the groups, but a",
  "group that lies above the average at one level of 'cond' can no longer tend to lie",
  "below it at another. - Rung 3: the random intercepts for the levels of 'cond' within",
  "the groups of 'subject' are removed. - Rung 4: the random intercepts for the levels",
  "of 'cond' within the groups of 'item' are removed."
)

level_steps <- paste(
  "- Rung 1: the random slope of 'block' for 'subject' takes a simpler form, a random",
  "intercept for each level of 'block' within each group. The effect of 'block' can",
  "still differ between the groups, but a group that lies above the average at one",
  "level of 'block' can no longer tend to lie below it at another. - Rung 2: the model",
  "no longer estimates the correlations between the random effects for 'subject', and",
  "treats them as unrelated. - Rung 3: the random slope of the interaction of 'block'",
  "at level 'y' and 'freq' for 'subject' and the random slope of the interaction of",
  "'block' at level 'z' and 'freq' for 'subject' are removed. - Rung 4: the random",
  "slope of 'freq' for 'subject' is removed. - Rung 5: the random intercepts for the",
  "levels of 'block' within the groups of 'subject' are removed."
)

complex_protected <- c(
  paste(
    "- Rung 1: the random slope of 'block' for 'subject' takes a simpler form, a random",
    "intercept for each level of 'block' within each group. The effect of 'block' can",
    "still differ between the groups, but a group that lies above the average at one",
    "level of 'block' can no longer tend to lie below it at another. - Rung 2: the random",
    "slope of 'block' for 'item' takes a simpler form, a random intercept for each level",
    "of 'block' within each group. The effect of 'block' can still differ between the",
    "groups, but a group that lies above the average at one level of 'block' can no",
    "longer tend to lie below it at another."
  ),
  paste(
    "Rung 2, the simplest model that the plan allows, is the protected rung. A focal",
    "estimand is a quantity that the study sets out to estimate. No rung removes these",
    "random effects:"
  ),
  paste(
    "- The random intercept for 'subject', because the declaration names these groups as",
    "one of the study's units. - The random intercept for 'item', because the declaration",
    "names these groups as one of the study's units. - The random slope of 'block' for",
    "'subject', which rung 1 and the later rungs hold as random intercepts for the levels",
    "of 'block' within each group, because the declaration names a focal estimand for",
    "'block', and 'block' varies within these groups. - The random slope of 'block' for",
    "'item', which rung 2 and the later rungs hold as random intercepts for the levels of",
    "'block' within each group, because the declaration names a focal estimand for",
    "'block', and 'block' varies within these groups."
  )
)

focal_protected <- c(
  paste(
    "Rung 4, the simplest model that the plan allows, is the protected rung. A focal",
    "estimand is a quantity that the study sets out to estimate. No rung removes these",
    "random effects:"
  ),
  paste(
    "- The random intercept for 'subject', because the declaration names these groups as",
    "one of the study's units. - The random intercept for 'item', because the declaration",
    "names these groups as one of the study's units. - The random slope of the",
    "interaction of 'cond' and 'freq' for 'subject', because the declaration names a",
    "focal estimand for this interaction, and all of its variables vary within these",
    "groups. - The random slope of 'cond' for 'item', because the declaration names as a",
    "focal estimand an interaction of 'cond' with one or more variables that do not vary",
    "within these groups."
  )
)

one_rung_protected <- c(
  "Simpler models",
  "The plan has no simpler model than rung 0.",
  paste(
    "Rung 0, the simplest model that the plan allows, is the protected rung. No rung",
    "removes this random effect:"
  ),
  paste(
    "- The random intercept for 'class', because the declaration names these groups as",
    "the units of a randomised assignment."
  ),
  paste(
    "The confirmatory analysis uses rung 0. If it cannot be estimated, no confirmatory",
    "model is reported."
  )
)

lrt_rule <- paste(
  "A rule fixed in advance, 'protected_lrt' (version 1 with alpha 0.2), chooses the",
  "rung for the confirmatory analysis. It starts at rung 0 and moves to the next rung",
  "for as long as the likelihood-ratio test of a rung against the next is not",
  "significant at the level alpha. It never moves past the protected rung. How well the",
  "rule works is known only from simulations until its validation study has run. If",
  "even the protected rung cannot be estimated, no confirmatory model is reported."
)

no_reduction_rule <- paste(
  "A rule fixed in advance, 'no_reduction' (version 1), chooses the rung for the",
  "confirmatory analysis. It keeps rung 0. How well the rule works is known only from",
  "simulations until its validation study has run. If even the protected rung cannot be",
  "estimated, no confirmatory model is reported."
)

cr2_rule <- paste(
  "A rule fixed in advance, 'localised_backoff' (version 1), chooses the rung for the",
  "confirmatory analysis. It starts at rung 0 and moves to the next rung when a fit",
  "does not converge. When a fit finds no variation between the groups in random",
  "effects that the plan does not protect, it moves to the next rung that removes them,",
  "and otherwise it keeps the rung. It never moves past the protected rung. How well",
  "the rule works is known only from simulations until its validation study has run. If",
  "even the protected rung cannot be estimated, the analysis instead uses",
  "cluster-robust standard errors with the small-sample correction called CR2, clustered",
  "on 'school', which allow for observations in the same group being alike, and which",
  "the R package clubSandwich computes."
)

cr2_one_rung <- paste(
  "The confirmatory analysis uses rung 0. If it cannot be estimated, the analysis",
  "instead uses cluster-robust standard errors with the small-sample correction called",
  "CR2, clustered on 'group', which allow for observations in the same group being",
  "alike, and which the R package clubSandwich computes."
)

declared_exploratory <- paste(
  "The declaration names no focal estimand for this model, so no random effect is protected",
  "and no rule chooses between the rungs. The rungs are simpler models to compare, and every",
  "rung keeps the random intercept of each grouping of rung 0."
)

undeclared_exploratory <- paste(
  "The plan was built without a declaration, so no random effect is protected and no",
  "rule chooses between the rungs. The rungs are simpler models to compare, and every",
  "rung keeps the random intercept of each grouping of rung 0."
)

test_that("counts below the minimum and withheld counts are written as such", {
  skip_on_cran()
  # The counts of the ceiling lie outside the design-plan hash. A df budget
  # below the minimum count gives no paragraph on the degrees of freedom.
  plan <- zoo_plan("Z05N")
  plan$ceiling$factors[[1L]]$levels <- list(below = 10L)
  plan$ceiling$factors[[1L]]$df_budget <- list(below = 10L)
  plan$ceiling$factors[[2L]]$levels <- list(suppressed = "dominance")
  plan$ceiling$factors[[2L]]$df_budget <- 1L
  blocks <- description_blocks(describe_unbound(plan))
  expect_identical(blocks[startsWith(blocks, "The observations")], counts_blocks[[1L]])
  expect_identical(blocks[startsWith(blocks, "For ")], counts_blocks[[2L]])
})

test_that("the access to the outcome is stated", {
  for (tier in c("T1", "T2")) {
    plan <- plan_at_zero(layout_data(), layout_formula, outcome_access = tier)
    expected <- if (tier == "T1") t1_opening else t2_opening
    expect_identical(description_blocks(describe_unbound(plan))[[2L]], expected)
  }
})

test_that("the groupings are named by their grouping variables alone", {
  skip_on_cran()
  groups <- function(formula) {
    description_block(describe_unbound(plan_at_zero(crossed_data(), formula)),
                      "The observations")
  }
  # The text states only what follows from the grouping variables, never that
  # one grouping is nested in another or crossed with it.
  expect_identical(groups("rt ~ cond + (1 | subject:item)"), combination_groups)
  expect_identical(groups("rt ~ cond + (1 | subject) + (1 | subject:rep)"), subject_rep_groups)
  expect_identical(groups("rt ~ cond + (1 | subject/item/rep)"), nested_groups)
  expect_identical(description_block(describe_unbound(zoo_plan("Z07")), "The observations"),
                   crossed_groups)
})

test_that("the random effects of rung 0 and those it lacks are stated", {
  skip_on_cran()
  nested <- describe_unbound(plan_at_zero(crossed_data(), "rt ~ cond + (1 | subject/item/rep)"))
  expect_identical(description_block(nested, "Rung 0 leaves out"), nested_left_out)
  # A factor whose intercept rung 0 lacks has no sentence on constant terms.
  crossed <- describe_unbound(zoo_plan("Z07"))
  expect_identical(description_block(crossed, "Rung 0 leaves out"), crossed_left_out)
  expect_false(any(startsWith(description_blocks(crossed), "There ")))
  pairs <- describe_unbound(plan_at_zero(pair_data(), layout_formula))
  expect_identical(description_block(pairs, "Rung 0 leaves out"), slope_left_out)
  expect_identical(description_block(describe_unbound(zoo_plan("Z08N")), "There are no"),
                   class_constant)
  expect_identical(description_block(describe_unbound(zoo_plan("Z14N")), "There is no"),
                   interaction_constant)
  expect_identical(description_block(describe_unbound(focal_interaction_plan()), "There is no"),
                   item_constant)
  # A grouping with two random effects has one correlation, and one with more
  # has several.
  text <- describe_unbound(plan_at_zero(crossed_data(),
                                        "rt ~ cond + (1 | subject) + (1 | subject:rep)"))
  expect_identical(description_block(text, "- For"), paste(
    "- For 'subject': a random intercept and a random slope of 'cond', and the correlation",
    "between them. - For the combinations of 'subject' and 'rep': a random intercept and a",
    "random slope of 'cond', and the correlation between them."))
})

test_that("each step of the ladder is stated", {
  skip_on_cran()
  expect_identical(description_block(describe_unbound(zoo_plan("Z07N")), "- Rung 1"),
                   complex_steps)
  # The terms that decorrelate splits by level name their levels.
  by_level <- describe_unbound(plan_at_zero(crossed_data(),
                                            "rt ~ block * freq + (1 | subject)"))
  expect_identical(description_block(by_level, "- Rung 1"), level_steps)
  expect_identical(description_block(by_level, "The plan was built"), undeclared_exploratory)
  expect_identical(description_block(describe_unbound(zoo_plan("Z07")), "The declaration names"),
                   declared_exploratory)
})

test_that("a protected slope that complex_intercepts replaces stays protected", {
  # complex_intercepts replaces each protected slope of 'block' by the random
  # intercepts of its levels, which no later rung removes.
  plan <- plan_at_zero(crossed_data(), "rt ~ block + (1 | subject) + (1 | item)",
                       crossed_declaration(focal = "block"))
  blocks <- description_blocks(describe_unbound(plan))
  start <- match("Simpler models", blocks) + 2L
  expect_identical(blocks[start + 0:2], complex_protected)
})

test_that("each reason for a protected slope is stated", {
  blocks <- description_blocks(describe_unbound(focal_interaction_plan()))
  start <- match(focal_protected[[1L]], blocks)
  expect_identical(blocks[start + 0:1], focal_protected)
})

test_that("a protected plan of one rung is stated", {
  blocks <- description_blocks(describe_unbound(zoo_plan("Z08N")))
  start <- match("Simpler models", blocks)
  expect_identical(blocks[start + 0:4], one_rung_protected)
})

test_that("each rule has its sentences", {
  # localised_backoff is the rule of the full texts above.
  rules <- list(protected_lrt = lrt_rule, no_reduction = no_reduction_rule)
  for (rule in names(rules)) {
    text <- describe_unbound(guide_site_plan(rule = rule))
    expect_identical(description_block(text, "A rule fixed in advance"), rules[[rule]],
                     info = rule)
  }
})

test_that("the terminal state cluster_robust_cr2 is stated", {
  # Only this package runs cluster_robust_cr2, for which the Python package
  # reports E7307, as python/tests/test_plan_describe.py checks.
  text <- describe_unbound(guide_cluster_plan(terminal = "cluster_robust_cr2"))
  expect_identical(description_block(text, "A rule fixed in advance"), cr2_rule)
  text <- describe_unbound(zoo_plan("Z10", terminal = "cluster_robust_cr2"))
  expect_identical(description_block(text, "The confirmatory analysis"), cr2_one_rung)
})

engines_opening <- paste(
  "An engine is the software that fits the models, and it can express a rung when it can",
  "fit that model as the plan writes it."
)
engines_closing <- "Whether the data can estimate a model is known only when it is fitted."

test_that("the engines and the rungs they can express are stated", {
  plan <- unbound(guide_site_plan())
  plan <- with_binding(plan, "lme4", "2.1-0", `function` = "lmer")
  plan <- with_binding(plan, "lme4", "2.1-0", `function` = "lmer",
                       rungs = list(available_rung, unavailable_rung, available_rung))
  plan <- with_binding(plan, "lme4", "2.1-0", `function` = "lmer",
                       rungs = rep(list(unavailable_rung), 3L))
  plan <- with_binding(plan, "brms", "2.22.0", `function` = "brm",
                       family_call = 'gaussian(link = "identity")',
                       priors = "engine_defaults",
                       optimisers = list(list(name = "NUTS", settings = no_settings)))
  expect_identical(validate_plan(plan), plan)
  expect_identical(description_block(describe_plan(plan), "An engine"), paste(
    engines_opening,
    "lme4 2.1-0 (R) can express every rung. lme4 2.1-0 (R) can express rungs 0 and 2,",
    "but not rung 1. lme4 2.1-0 (R) cannot express any rung. brms 2.22.0 (R) can express",
    "every rung. brms fits models by Bayesian estimation, which needs prior distributions",
    "for the parameters. The plan records none, so brms would use its default priors.",
    engines_closing))
})

test_that("a binding without a function cannot express any rung", {
  skip_on_cran()
  # This package writes a binding for lme4, which has no function for the
  # beta family, and the Python package one for statsmodels, which has none
  # for the binomial family.
  local_mocked_bindings(engine_installed = function(package) package == "lme4",
                        engine_version = function(package) "2.1-0")
  beta <- plan_at_zero(layout_data(), layout_formula, family = "beta")
  binding <- beta$bindings[[1L]]$binding
  expect_identical(binding$engine$name, "lme4")
  expect_null(binding[["function"]])
  expect_identical(description_block(describe_plan(beta), "An engine"), paste(
    engines_opening,
    "lme4 2.1-0 (R) has no function for the beta family, so it cannot express any rung.",
    engines_closing))
  binomial <- unbound(plan_at_zero(layout_data(), layout_formula,
                                   outcome_declaration(measurement = "binary", event_level = 1),
                                   family = "binomial"))
  not_expressible <- list(availability = list(value = "not_available",
                                              reason = "not_expressible",
                                              detail = "statsmodels"))
  binomial <- with_binding(
    binomial, "statsmodels", "0.15.0", language = "Python",
    optimisers = list(list(name = "lbfgs", settings = no_settings),
                      list(name = "nm", settings = no_settings)),
    rungs = rep(list(not_expressible), length(binomial$design$rungs))
  )
  expect_identical(description_block(describe_plan(binomial), "An engine"), paste(
    engines_opening,
    "statsmodels 0.15.0 (Python) has no function for the binomial family, so it cannot",
    "express any rung.", engines_closing))
})
