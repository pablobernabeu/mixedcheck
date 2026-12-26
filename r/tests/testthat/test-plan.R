# design_plan(), validate_plan(), preregistration_text() and audit() bound
# to a plan (docs/spec/documents.md, Plan, version 0.1, and Access log).

plan_key_hex <- paste(sprintf("%02x", 0:31), collapse = "")

plan_at_zero <- function(...) {
  with_audit_time(design_plan(...), "0")
}

audit_at_zero <- function(data, formula, ..., privacy = "internal") {
  with_audit_time(audit(data, formula, ..., privacy = privacy, key = plan_key_hex), "0")
}

audit_issue <- function(...) {
  tryCatch({
    audit_at_zero(...)
    NULL
  }, mixedcheck_error = function(e) e$issues[[1L]])
}

plan_issue <- function(...) {
  tryCatch({
    plan_at_zero(...)
    NULL
  }, mixedcheck_error = function(e) e$issues[[1L]])
}

# Subjects crossed with items, a focal condition of two levels within both,
# a covariate that varies between items, a factor of three levels within
# subjects and a second row of every cell, so that every slope is identified.
crossed_data <- function() {
  grid <- expand.grid(item = sprintf("i%02d", 1:8), subject = sprintf("s%02d", 1:12),
                      rep = 1:2, stringsAsFactors = FALSE)
  grid$cond <- ifelse((match(grid$item, unique(grid$item)) + grid$rep) %% 2 == 0, "a", "b")
  grid$freq <- match(grid$item, unique(grid$item)) / 4
  grid$block <- c("x", "y", "z")[(match(grid$subject, unique(grid$subject)) + grid$rep +
                                    match(grid$item, unique(grid$item))) %% 3 + 1]
  grid$rt <- NA_real_
  grid
}

crossed_declaration <- function(estimands = TRUE) {
  declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item", "rep")),
    variables = list(rt = declare_variable("outcome", measurement = "continuous"),
                     cond = declare_variable("assigned")),
    estimands = if (estimands) list(declare_estimand("cond", "cond", kind = "total_effect")),
    features = "crossed_experiment"
  )
}

test_that("a protected plan validates, records its hashes and ends at the protected rung", {
  plan <- plan_at_zero(crossed_data(), "rt ~ cond + freq + (1 | subject) + (1 | item)",
                       crossed_declaration())
  expect_identical(validate_plan(plan), plan)
  expect_identical(plan$created, "1970-01-01T00:00:00Z")
  expect_identical(plan$design$ladder, "protected")
  expect_identical(plan$rule_evidence, "simulated_conditions_only")
  expect_false(plan$for_preregistration)
  expect_identical(plan$design_plan_hash, canonical_hash(plan$design, "hashable"))
  expect_identical(plan$design$declaration_hash,
                   canonical_hash(crossed_declaration(), "hashable"))
  # A continuous outcome implies no family, so the plan takes the default.
  expect_identical(plan$design$family,
                   list(link = "identity", name = "gaussian", source = "default"))
  # freq varies between items, so the ceiling gives it a slope by subject only.
  ceiling <- vapply(plan$ceiling$ir$random, function(t) t$name, "")
  expect_identical(ceiling, c("1 + cond + freq | subject", "1 + cond | item"))
  steps <- vapply(plan$design$rungs[-1L], function(r) r$step$kind, "")
  expect_identical(steps, c("decorrelate", "decorrelate", "drop_terms"))
  last <- plan$design$rungs[[length(plan$design$rungs)]]$ir
  expect_identical(vapply(last$random, function(t) t$name, ""),
                   c("1 | subject", "0 + cond | subject", "1 | item", "0 + cond | item"))
  reasons <- vapply(plan$design$protected, function(c) c$reason, "")
  expect_identical(reasons, c("replication_unit", "replication_unit", "focal_slope",
                              "focal_slope"))
  expect_length(plan$verdicts, length(plan$design$rungs))
})

# On CRAN, the second of the next three tests runs, since no other test
# there checks that no value of the outcome enters a plan, and the other
# two are skipped. The test above checks the ladder of a protected plan,
# the plans below without a declaration have exploratory ladders and the
# plots of block_plan() in test-plan-plot.R draw complex random intercepts.
# CI runs every test.
test_that("every rung freezes the factors and reads the columns of the ceiling", {
  skip_on_cran()
  plan <- plan_at_zero(crossed_data(), "rt ~ cond + freq + (1 | subject) + (1 | item)",
                       crossed_declaration())
  for (rung in plan$design$rungs) {
    expect_true(rung$ir$predictors$cond$frozen)
    expect_null(rung$ir$sample_columns)
  }
  dropped <- plan_at_zero(crossed_data(), "rt ~ cond + (1 | subject) + (1 | item)",
                          crossed_declaration(estimands = FALSE))
  expect_identical(dropped$design$ladder, "exploratory")
  expect_null(dropped$design$protected)
  expect_null(dropped$rule_evidence)
  # An exploratory ladder keeps every random intercept.
  last <- dropped$design$rungs[[length(dropped$design$rungs)]]$ir
  expect_identical(vapply(last$random, function(t) t$name, ""), c("1 | subject", "1 | item"))
})

test_that("the outcome is never read", {
  data <- crossed_data()
  formula <- "rt ~ cond + freq + (1 | subject) + (1 | item)"
  blind <- plan_at_zero(data, formula, crossed_declaration())
  data$rt <- seq_len(nrow(data)) * 1.5
  seen <- plan_at_zero(data, formula, crossed_declaration())
  expect_identical(seen$design_plan_hash, blind$design_plan_hash)
  expect_identical(seen$ceiling, blind$ceiling)
})

test_that("a factor slope of three levels becomes complex random intercepts", {
  skip_on_cran()
  plan <- plan_at_zero(crossed_data(), "rt ~ block + (1 | subject)")
  kinds <- vapply(plan$design$rungs[-1L], function(r) r$step$kind, "")
  expect_identical(kinds[1L], "complex_intercepts")
  second <- vapply(plan$design$rungs[[2L]]$ir$random, function(t) t$name, "")
  expect_identical(second, c("1 | subject", "1 | subject:block"))
  lines <- strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]
  expect_identical(lines[7:9], c(
    "The plan was built without a declaration.",
    "Family: gaussian, with the link identity, the default when no family is given.",
    paste("Coding of 'block': treatment contrasts against the reference level 'x', one numeric",
          "column for each other level in every formula below.")
  ))
})

# Twelve subjects, each seen twice in each of two conditions, with an outcome
# that is never read, a number of trials and outcomes of two categories.
subject_data <- function() {
  data <- expand.grid(rep = 1:2, cond = c("a", "b"), subject = sprintf("s%02d", 1:12),
                      stringsAsFactors = FALSE)
  data$y <- NA_real_
  data$n <- 10
  data$acc <- NA_character_
  data$k <- NA_real_
  data
}

binary_declaration <- function(response = "acc", event_level = NULL) {
  variables <- list(declare_variable("outcome", measurement = "binary",
                                     event_level = event_level))
  names(variables) <- response
  declaration(variables = variables)
}

# On CRAN, the first of the next two tests is skipped, and the second runs
# as the one test of the line of the weights in the text of a plan. The
# plans of the lme4 binding below take their family from the argument,
# those of binomial responses in test-plan-bindings.R take it from the
# declaration, and the second test writes the default. CI runs every test.
test_that("the family of a plan comes from the argument, the declaration or the default", {
  skip_on_cran()
  formula <- "y ~ cond + (1 | subject)"
  default <- plan_at_zero(subject_data(), formula)
  expect_identical(default$design$family,
                   list(link = "identity", name = "gaussian", source = "default"))
  given <- plan_at_zero(subject_data(), formula, family = "gaussian")
  expect_identical(given$design$family$source, "argument")
  # The design-plan hash covers where the family came from.
  expect_false(identical(given$design_plan_hash, default$design_plan_hash))
  expect_identical(plan_at_zero(subject_data(), formula, family = "poisson")$design$family,
                   list(link = "log", name = "poisson", source = "argument"))
  declared <- plan_at_zero(subject_data(), "acc ~ cond + (1 | subject)", binary_declaration())
  expect_identical(declared$design$family,
                   list(link = "logit", name = "binomial", source = "declaration"))
  lines <- strsplit(preregistration_text(declared), "\n", fixed = TRUE)[[1L]]
  expect_identical(lines[8:9], c(
    paste("Family: binomial, with the link logit, which the declared measurement of the",
          "response implies."),
    paste("Coding of 'cond': treatment contrasts against the reference level 'a', one numeric",
          "column for each other level in every formula below.")
  ))
  # An inferred measurement counts as absent.
  inferred <- binary_declaration()
  inferred$provenance <- list(inferred = list("/variables/acc/measurement"))
  expect_identical(plan_at_zero(subject_data(), "acc ~ cond + (1 | subject)",
                                inferred)$design$family$source, "default")
})

test_that("the preregistration text names the weights, which no formula writes", {
  data <- subject_data()
  data$w <- 1 + seq_len(nrow(data)) %% 3
  formula <- "y ~ cond + (1 | subject)"
  text_lines <- function(plan) strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]
  lines <- text_lines(plan_at_zero(data, formula, weights = "w"))
  # The line of the weights follows the family and precedes the coding. Both
  # packages write it byte for byte as here.
  expect_identical(lines[8:10], c(
    "Family: gaussian, with the link identity, the default when no family is given.",
    "Weights: each observation is weighted by 'w', which no formula below writes.",
    paste("Coding of 'cond': treatment contrasts against the reference level 'a', one numeric",
          "column for each other level in every formula below.")
  ))
  # A plan without weights has no such line, and its rungs have the same
  # formulas.
  unweighted <- text_lines(plan_at_zero(data, formula))
  expect_false(any(startsWith(unweighted, "Weights")))
  expect_identical(lines[startsWith(lines, "Rung ")],
                   unweighted[startsWith(unweighted, "Rung ")])
})

test_that("the lme4 binding names the function that fits the family", {
  skip_if_not_installed("lme4")
  formula <- "y ~ cond + (1 | subject)"
  binding_of <- function(family) {
    plan_at_zero(subject_data(), formula, family = family)$bindings[[1L]]$binding
  }
  poisson <- binding_of("poisson")
  expect_identical(poisson[["function"]], "glmer")
  expect_identical(poisson$family_call, "poisson(link = \"log\")")
  negative <- binding_of("negative_binomial")
  expect_identical(negative[["function"]], "glmer.nb")
  expect_null(negative$family_call)
  # lme4 fits no beta model, so it can express no rung.
  beta <- binding_of("beta")
  expect_null(beta[["function"]])
  expect_null(beta$family_call)
  for (rung in beta$rungs) {
    expect_identical(rung, list(availability = list(
      detail = "lme4", reason = "not_expressible", value = "not_available"
    )))
  }
})

# On CRAN, the next two tests are skipped. The test of fixture Z30 below
# checks an lme4 encoding, test-plan-bindings.R encodes responses with
# trials, event levels and log() for brms, and the cells of 'random_effects'
# in test-plan-plot.R show a slope that rung 0 leaves out. CI runs every
# test.
test_that("the lme4 encoding writes the response as lme4 reads it", {
  skip_on_cran()
  skip_if_not_installed("lme4")
  data <- subject_data()
  encoding <- function(formula, declaration = NULL) {
    plan <- plan_at_zero(data, formula, declaration)
    plan$bindings[[1L]]$binding$rungs[[1L]]$encoding
  }
  random <- " ~ 1 + `cond[b]` + (1 + `cond[b]` | `subject`)"
  expect_identical(encoding("log(n) ~ cond + (1 | subject)"), paste0("log(`n`)", random))
  expect_identical(encoding("~ cond + (1 | subject)"), paste0("~", substring(random, 3L)))
  trials <- declaration(variables = list(
    y = declare_variable("outcome", measurement = "binomial", trials = "n")
  ))
  expect_identical(encoding("y ~ cond + (1 | subject)", trials),
                   paste0("cbind(`y`, `n` - `y`)", random))
  expect_identical(encoding("acc ~ cond + (1 | subject)", binary_declaration(event_level = "yes")),
                   paste0("I(`acc` == \"yes\")", random))
  expect_identical(encoding("k ~ cond + (1 | subject)", binary_declaration("k", 1)),
                   paste0("I(`k` == 1)", random))
  # The event level is an R literal, whatever characters it holds.
  level <- "say \"yes\" \\ now"
  lhs <- str2lang(encoding("acc ~ cond + (1 | subject)",
                           binary_declaration(event_level = level)))[[2L]]
  expect_identical(lhs[[2L]][[3L]], level)
})

test_that("rung 0 leaves out what the design does not identify", {
  skip_on_cran()
  # One row for each subject and condition: the slope is confounded with the
  # residual.
  data <- expand.grid(cond = c("a", "b"), subject = sprintf("s%02d", 1:20),
                      stringsAsFactors = FALSE)
  data$y <- NA_real_
  plan <- plan_at_zero(data, "y ~ cond + (1 | subject)")
  expect_identical(plan$ceiling$excluded,
                   list(list(factor = "subject", term = "0 + cond | subject")))
  expect_identical(vapply(plan$design$rungs[[1L]]$ir$random, function(t) t$name, ""),
                   "1 | subject")
})

test_that("the counts of the ceiling follow the privacy filter", {
  fixture <- pathology_zoo("Z05N")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration)
  subject <- plan$ceiling$factors[[1L]]
  expect_identical(subject$levels, 16)
  expect_identical(subject$terms[[1L]]$informative_groups, list(suppressed = "secondary"))
})

test_that("design_plan() refuses what it cannot plan", {
  data <- crossed_data()
  expect_identical(plan_issue(data, "rt ~ cond")$code, "E7315")
  bad <- crossed_declaration()
  bad$estimands[[1L]]$term <- "freq"
  expect_identical(plan_issue(data, "rt ~ cond + (1 | subject)", bad)$code, "E7314")
  draft <- crossed_declaration()
  draft$provenance <- list(inferred = list("/units/0"))
  expect_identical(plan_issue(data, "rt ~ cond + (1 | subject)", draft)$code, "E2032")
  expect_identical(plan_issue(data, "rt ~ cond + (1 | subject) + (1 | item)",
                              crossed_declaration(), terminal = "cluster_robust_cr2")$code,
                   "E7309")
  expect_error(design_plan(data, "rt ~ cond + (1 | subject)", rule = "aic"), "'rule'")
  # The randomisation unit of fixture Z08 is not a grouping factor.
  fixture <- pathology_zoo("Z08")
  expect_identical(plan_issue(fixture$data, fixture$formula, fixture$declaration)$code, "E7316")
  # The school of fixture Z21 has no degrees of freedom left.
  fixture <- pathology_zoo("Z21")
  issue <- plan_issue(fixture$data, fixture$formula, fixture$declaration)
  expect_identical(issue$code, "E7311")
  expect_match(issue$message, "'1' of 'school'")
})

# On CRAN, this test is skipped. The other protected plans record the
# default rule and terminal state, the test above refuses an unknown rule
# and a terminal state that the design does not allow, and
# test-plan-describe.R states plans with the other rules and with the
# terminal state cluster_robust_cr2. CI runs every test.
test_that("the stopping rules and terminal states are written with their parameters", {
  skip_on_cran()
  fixture <- pathology_zoo("Z30N")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration,
                       rule = "protected_lrt", outcome_access = "T1")
  expect_identical(plan$design$rule, list(id = "protected_lrt", parameters = list(alpha = "0.2"),
                                          version = 1))
  expect_identical(plan$outcome_access, "T1")
  nested <- plan_at_zero(pathology_zoo("Z02N")$data, "y ~ wave + (1 | school/pupil)",
                         terminal = "cluster_robust_cr2")
  expect_identical(nested$design$ladder, "exploratory")
})

test_that("the lme4 binding encodes every rung over the columns of X", {
  skip_if_not_installed("lme4")
  fixture <- pathology_zoo("Z30")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration)
  binding <- plan$bindings[[1L]]
  expect_identical(binding$hash, canonical_hash(binding$binding, "hashable"))
  expect_identical(binding$binding$engine$name, "lme4")
  expect_identical(binding$binding[["function"]], "lmer")
  expect_null(binding$binding$family_call)
  expect_identical(binding$binding$rungs[[2L]]$encoding,
                   "`y` ~ 1 + `arm[treatment]` + (1 | `site`) + (0 + `arm[treatment]` | `site`)")
  # The line of the binding, which the line of brms follows when brms is
  # installed.
  lines <- strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]
  expect_identical(lines[startsWith(lines, "lme4 ")],
                   paste0("lme4 ", binding$binding$engine$version, " (R), lmer: ", binding$hash))
})

test_that("validate_plan() reports the rules in code", {
  fixture <- pathology_zoo("Z30")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration)
  codes <- function(p) {
    tryCatch({
      validate_plan(p)
      character(0)
    }, mixedcheck_error = function(e) vapply(e$issues, function(i) paste(i$code, i$pointer), ""))
  }
  edited <- plan
  edited$design$rule$parameters <- list(alpha = "0.05")
  expect_identical(codes(edited), "E1321 /design_plan_hash")
  edited <- plan
  edited$verdicts <- edited$verdicts[1L]
  expect_identical(codes(edited), "E7303 /verdicts")
  edited <- plan
  edited$verdicts[[1L]]$value <- "not_identified"
  expect_identical(codes(edited), "E7304 /verdicts/0")
  edited <- plan
  edited$ceiling$factors[[2L]] <- edited$ceiling$factors[[1L]]
  # A repeated factor also gives E7318, since the ceiling must list the
  # factors of its IR once each.
  expect_identical(codes(edited),
                   c("E7318 /ceiling/factors", "E7308 /ceiling/factors/1/factor"))
  edited <- plan
  edited$ceiling$ir$fixed$terms[[2L]]$name <- "arms"
  expect_identical(codes(edited), "E6101 /ceiling/ir/fixed/terms/1/name")
  # Without lme4 or brms, the plan has no binding to edit.
  if (length(plan$bindings)) {
    edited <- plan
    edited$bindings[[1L]]$binding$rungs <- edited$bindings[[1L]]$binding$rungs[1L]
    edited$bindings[[1L]]$hash <- canonical_hash(edited$bindings[[1L]]$binding, "hashable")
    expect_identical(codes(edited), "E7301 /bindings/0/binding/rungs")
  }
  edited <- plan
  edited$plan_version <- "0.2.0"
  expect_identical(codes(edited), "E1441 /plan_version")
})

# On CRAN, this test is skipped, and the test of the lme4 binding above and
# test-plan-bindings.R check the lines of the text that name the engines. CI
# runs every test.
test_that("the preregistration text states the plan", {
  skip_on_cran()
  fixture <- pathology_zoo("Z30")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration)
  text <- preregistration_text(plan)
  expect_match(text, plan$design_plan_hash, fixed = TRUE)
  expect_match(text, "Rung 1, decorrelating '1 + arm | site': y ~ 1 + arm + (1 | site) + (0 + arm | site) (identified).",
               fixed = TRUE)
  expect_match(text, "is not for preregistration", fixed = TRUE)
  expect_true(endsWith(text, "\n"))
  # The family and the coding follow the line of the declaration hash.
  lines <- strsplit(text, "\n", fixed = TRUE)[[1L]]
  expect_identical(lines[8:9], c(
    "Family: gaussian, with the link identity, the default when no family is given.",
    paste("Coding of 'arm': treatment contrasts against the reference level 'control', one",
          "numeric column for each other level in every formula below.")
  ))
  # The binding of an engine that takes priors names them.
  if (length(plan$bindings)) {
    entry <- plan$bindings[[1L]]
    entry$binding$engine <- list(name = "brms", version = "2.21.0")
    entry$binding[["function"]] <- "brm"
    entry$binding$family_call <- "gaussian(link = \"identity\")"
    entry$binding$priors <- "engine_defaults"
    entry$hash <- canonical_hash(entry$binding, "hashable")
    plan$bindings <- list(entry)
    lines <- strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]
    expect_identical(lines[length(lines)], paste0(
      "brms 2.21.0 (R), brm with the family gaussian(link = \"identity\"), with the default ",
      "priors of brms: ", entry$hash
    ))
  }
})

test_that("an audit bound to a plan is planned only when it belongs to the plan", {
  fixture <- pathology_zoo("Z30")
  plan <- plan_at_zero(fixture$data, fixture$formula, fixture$declaration)
  results <- audit_at_zero(fixture$data, "y ~ arm + (1 + arm || site)", fixture$declaration,
                           plan = plan, outcome_access = "T1", reason = "planned",
                           privacy = "shareable")
  log <- results$document$access_log
  expect_identical(log$plan, list(design_plan_hash = plan$design_plan_hash,
                                  outcome_access = "T0"))
  expect_identical(log$entries[[2L]]$mode, "planned")
  validate_results(results)
  other <- audit_issue(fixture$data, "y ~ arm + (1 | site)", fixture$declaration, plan = plan)
  expect_identical(other$message,
                   "The run does not belong to the plan: its IR hash differs from the one the plan records.")
  undeclared <- audit_issue(fixture$data, fixture$formula, plan = plan)
  expect_identical(undeclared$code, "E7310")
})

test_that("an audit bound to a plan with weights takes the weights that the text names", {
  data <- subject_data()
  data$w <- 1 + seq_len(nrow(data)) %% 3
  plan <- plan_at_zero(data, "y ~ cond + (1 | subject)", weights = "w")
  formula <- mixedcheck:::ir_formula(plan$design$rungs[[1L]]$ir)
  # The formula of the rung leaves out the weights, so without them the IR
  # of the run is not the rung's.
  expect_identical(audit_issue(data, formula, plan = plan)$code, "E7310")
  results <- audit_at_zero(data, formula, plan = plan, weights = "w")
  expect_identical(results$document$access_log$plan$design_plan_hash, plan$design_plan_hash)
})

# Pupils in classes with labels unique across schools, classes randomised.
school_data <- function() {
  data <- expand.grid(pupil = 1:6, class = 1:4, school = 1:6)
  data$class <- sprintf("c%02d", (data$school - 1) * 4 + data$class)
  data$school <- sprintf("s%d", data$school)
  data$pupil <- sprintf("%s-p%d", data$class, data$pupil)
  data$arm <- ifelse(as.integer(substr(data$class, 2, 3)) %% 2 == 0, "control", "tutoring")
  data$y <- NA_real_
  data
}

school_declaration <- function() {
  declaration(
    units = list(declare_unit("school", "school", role = "cluster"),
                 declare_unit("class", "class", nested_in = "school", id_scope = "global",
                              role = "cluster"),
                 declare_unit("pupil", "pupil", nested_in = "class", id_scope = "global",
                              role = "participant")),
    observation = declare_observation(key = "pupil", unit = "pupil"),
    assignment = list(declare_assignment("arm", "class", randomised = TRUE,
                                         level = "between_unit", blocks = "school")),
    variables = list(y = declare_variable("outcome", measurement = "continuous"),
                     arm = declare_variable("assigned")),
    estimands = list(declare_estimand("itt", "arm", kind = "total_effect")),
    features = "cluster_randomised"
  )
}

test_that("a unit written as school/class is the factor school:class", {
  plan <- plan_at_zero(school_data(), "y ~ arm + (1 | school/class)", school_declaration())
  protected <- vapply(plan$design$protected, function(c) paste(c$factor, c$reason), "")
  # The arm varies within schools, so its slope by school is protected too.
  expect_identical(protected, c("school replication_unit", "school:class randomisation_unit",
                                "school focal_slope"))
  last <- plan$design$rungs[[length(plan$design$rungs)]]$ir
  expect_identical(vapply(last$random, function(t) t$name, ""),
                   c("1 | school", "0 + arm | school", "1 | school:class"))
})

# On CRAN, the next three tests are skipped. The tests above check the
# protected sets of crossed and nested designs, audits bound to a plan and
# an lme4 encoding. CI runs every test.
test_that("focal slopes are protected only by declared units", {
  skip_on_cran()
  data <- crossed_data()
  plan <- plan_at_zero(data, "rt ~ cond + (1 | subject:item) + (1 | subject)",
                       crossed_declaration())
  factors <- vapply(plan$design$protected, function(c) c$factor, "")
  expect_false("subject:item" %in% factors)
})

test_that("a caller's coding keeps the plan's frozen factors", {
  skip_on_cran()
  coding <- list(cond = list(contrast = "simple"))
  plan <- plan_at_zero(crossed_data(), "rt ~ cond + freq + (1 | subject) + (1 | item)",
                       crossed_declaration(), coding = coding)
  formula <- mixedcheck:::ir_formula(plan$design$rungs[[2L]]$ir)
  results <- audit_at_zero(crossed_data(), formula, crossed_declaration(), plan = plan,
                           coding = coding)
  expect_identical(results$document$access_log$plan$design_plan_hash, plan$design_plan_hash)
})

test_that("the lme4 encoding escapes backquotes and backslashes", {
  skip_on_cran()
  skip_if_not_installed("lme4")
  data <- crossed_data()
  data$cond <- ifelse(data$cond == "a", "a`x", "b\\y")
  plan <- plan_at_zero(data, "rt ~ cond + (1 | subject)")
  for (rung in plan$bindings[[1L]]$binding$rungs) {
    expect_true(is.call(str2lang(rung$encoding)))
  }
  expect_match(plan$bindings[[1L]]$binding$rungs[[1L]]$encoding, "`cond[b\\\\y]`", fixed = TRUE)
})

test_that("a design that identifies no random intercept gives E7317", {
  data <- expand.grid(subject = sprintf("s%02d", 1:8), item = sprintf("i%d", 1:4),
                      stringsAsFactors = FALSE)
  data$cond <- ifelse(seq_len(nrow(data)) %% 2 == 0, "a", "b")
  data$y <- NA_real_
  expect_identical(plan_issue(data, "y ~ cond + (1 | item:subject)")$code, "E7317")
})

# On CRAN, this test runs as the one test of a plan built with a caller's
# coding, and the others, above and in test-plan-describe.R, are skipped.
# CI runs every test.
test_that("a caller's centring replaces the plan's with its members", {
  data <- crossed_data()
  plan <- plan_at_zero(data, "rt ~ freq + (1 | subject)",
                       coding = list(freq = list(centring = "mean")))
  issue <- audit_issue(data, "rt ~ freq + (1 | subject)", plan = plan,
                       coding = list(freq = list(centring = "none")))
  expect_identical(issue$code, "E7310")
})

test_that("rung 0 leaves out the slopes of within-unit factors observed once per level", {
  # Barr et al. (2013) and Barr (2013) add a by-unit slope only when each
  # unit has several observations at each level, since with one the slope
  # cannot be told apart from the residual (02-decisions.md, Q3). The
  # ceiling includes such slopes, and identifiability.gram_rank leaves them
  # out of rung 0.
  by_subject <- function(vars, key) {
    declaration(
      units = list(declare_unit("subject", "subject", role = "participant")),
      observation = declare_observation(key = key),
      variables = c(list(y = declare_variable("outcome", measurement = "continuous")), vars)
    )
  }
  rung0 <- function(data, formula, declaration) {
    plan <- plan_at_zero(data, formula, declaration)
    list(rung0 = ir_formula(plan$design$rungs[[1L]]$ir),
         excluded = vapply(plan$ceiling$excluded, function(e) e$term, ""))
  }
  subjects <- sprintf("s%02d", 1:20)
  one <- expand.grid(subject = subjects, cond = c("a", "b"), stringsAsFactors = FALSE)
  one$y <- NA_real_
  cond <- list(cond = declare_variable("assigned"))
  expect_identical(rung0(one, "y ~ cond + (1 | subject)", by_subject(cond, c("subject", "cond"))),
                   list(rung0 = "y ~ 1 + cond + (1 | subject)", excluded = "0 + cond | subject"))
  # With two observations at each level, the slope stays.
  two <- rbind(transform(one, rep = 1L), transform(one, rep = 2L))
  expect_identical(rung0(two, "y ~ cond + (1 | subject)",
                         by_subject(cond, c("subject", "cond", "rep"))),
                   list(rung0 = "y ~ 1 + cond + (1 + cond | subject)", excluded = character(0)))
  # A factor of three levels, once per level.
  three <- expand.grid(subject = subjects, cond = c("a", "b", "c"), stringsAsFactors = FALSE)
  three$y <- NA_real_
  expect_identical(rung0(three, "y ~ cond + (1 | subject)",
                         by_subject(cond, c("subject", "cond")))$excluded,
                   "0 + cond | subject")
  # Two factors of two levels, once per cell: each level of A and of B is
  # observed twice, so their slopes stay, and the interaction's slope goes.
  cells <- expand.grid(subject = subjects, A = c("a1", "a2"), B = c("b1", "b2"),
                       stringsAsFactors = FALSE)
  cells$y <- NA_real_
  expect_identical(rung0(cells, "y ~ A * B + (1 | subject)",
                         by_subject(list(A = declare_variable("assigned"),
                                         B = declare_variable("assigned")),
                                    c("subject", "A", "B"))),
                   list(rung0 = "y ~ 1 + A + B + A:B + (1 + A + B | subject)",
                        excluded = "0 + A:B | subject"))
  # Subjects crossed with items, each pair in both conditions once: the
  # slopes by subject and by item stay, and the slope by subject:item goes.
  crossed <- expand.grid(item = sprintf("i%02d", 1:8), subject = sprintf("s%02d", 1:12),
                         cond = c("a", "b"), stringsAsFactors = FALSE)
  crossed$y <- NA_real_
  declaration <- declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item", "cond")),
    variables = list(y = declare_variable("outcome", measurement = "continuous"),
                     cond = declare_variable("assigned")),
    features = "crossed_experiment"
  )
  expect_identical(
    rung0(crossed, "y ~ cond + (1 | subject) + (1 | item) + (1 | subject:item)", declaration),
    list(rung0 = paste("y ~ 1 + cond + (1 + cond | subject) + (1 + cond | item) +",
                       "(1 | subject:item)"),
         excluded = "0 + cond | subject:item")
  )
})

test_that("a fixed part whose contrasts would leave columns out gives E7320", {
  data <- crossed_data()
  refused <- list(
    list("0 + cond", "the intercept", "cond", "cond"),
    list("block/cond", "the term 'cond'", "block", "block:cond"),
    list("block:cond", "the term 'cond'", "block", "block:cond"),
    list("cond + cond:freq", "the term 'freq'", "cond", "cond:freq")
  )
  for (case in refused) {
    issue <- plan_issue(data, paste("rt ~", case[[1L]], "+ (1 | subject)"))
    expect_identical(issue$code, "E7320", info = case[[1L]])
    expect_match(issue$message, paste("without", case[[2L]], "in the fixed part"), fixed = TRUE)
    expect_match(issue$message, sprintf("the contrasts of '%s' in the term '%s'", case[[3L]],
                                        case[[4L]]), fixed = TRUE)
  }
  # Predictors that the caller froze have their contrasts already, as in the
  # model without the main effect of cond against which it is tested.
  frozen <- list(contrast = "simple", frozen = TRUE)
  plan <- plan_at_zero(data, "rt ~ block + block:cond + (1 | subject)",
                       coding = list(block = frozen, cond = frozen))
  expect_identical(vapply(plan$design$rungs[[1L]]$ir$fixed$columns, function(c) c$name, ""),
                   c("(Intercept)", "block[y]", "block[z]", "block[y]:cond[b]", "block[z]:cond[b]"))
  # These formulas keep every dimension under contrasts.
  for (fixed in c("block * cond", "cond * freq", "freq + freq:cond", "0 + freq + freq:cond")) {
    expect_null(plan_issue(data, paste("rt ~", fixed, "+ (1 | subject)")), info = fixed)
  }
})

test_that("only the focal estimands of the model's outcome protect slopes", {
  skip_on_cran()
  data <- crossed_data()
  data$acc <- NA_real_
  two_outcomes <- function(...) {
    declaration(
      units = list(declare_unit("subject", "subject", role = "participant"),
                   declare_unit("item", "item", role = "item")),
      observation = declare_observation(key = c("subject", "item", "rep")),
      variables = list(rt = declare_variable("outcome", measurement = "continuous"),
                       acc = declare_variable("outcome", measurement = "binary"),
                       cond = declare_variable("assigned")),
      estimands = list(...)
    )
  }
  rt <- declare_estimand("speed", "cond", kind = "total_effect", outcome = "rt")
  acc <- declare_estimand("accuracy", "block", kind = "total_effect", outcome = "acc")
  formula <- "rt ~ cond + block + (1 | subject)"
  both <- plan_at_zero(data, formula, two_outcomes(rt, acc))
  alone <- plan_at_zero(data, formula, two_outcomes(rt))
  expect_identical(both$design$protected, alone$design$protected)
  expect_identical(length(both$design$rungs), length(alone$design$rungs))
  # An estimand of the other outcome need not be a term of the formula.
  expect_null(plan_issue(data, "rt ~ cond + (1 | subject)", two_outcomes(rt, acc)))
  # Without an estimand of the outcome, the ladder is exploratory, and a
  # warning says so.
  expect_warning(plan <- plan_at_zero(data, formula, two_outcomes(acc)),
                 "No focal estimand of the declaration concerns the outcome 'rt'", fixed = TRUE)
  expect_identical(plan$design$ladder, "exploratory")
  expect_null(plan$design$protected)
  expect_match(preregistration_text(plan), "Without a focal estimand for this model, ",
               fixed = TRUE)
})

test_that("a variable that only a random slope holds does not enter the plan", {
  data <- crossed_data()
  data$order <- seq_len(nrow(data))
  data$order[data$subject == "s01"] <- NA
  plain <- plan_at_zero(data, "rt ~ freq + (1 | subject)")
  for (slope in c("cond", "order", "freq:block")) {
    formula <- paste0("rt ~ freq + (1 + ", slope, " | subject)")
    expect_identical(plan_at_zero(data, formula)$design_plan_hash, plain$design_plan_hash)
  }
  coded <- plan_at_zero(data, "rt ~ freq + (1 + cond | subject)",
                        coding = list(cond = list(contrast = "sum")))
  expect_identical(coded$design_plan_hash, plain$design_plan_hash)
  # The formula is still checked as written.
  expect_identical(plan_issue(data, "rt ~ freq + (1 + ordr | subject)")$code, "E6051")
})

test_that("log() accepts an outcome without values, whatever its type", {
  data <- crossed_data()
  numeric <- plan_at_zero(data, "log(rt) ~ cond + (1 | subject)")
  data$rt <- NA
  expect_identical(plan_at_zero(data, "log(rt) ~ cond + (1 | subject)")$design_plan_hash,
                   numeric$design_plan_hash)
  data$rt <- NA_character_
  expect_identical(plan_at_zero(data, "log(rt) ~ cond + (1 | subject)")$design_plan_hash,
                   numeric$design_plan_hash)
  # A predictor or an offset without values stays an error, as does text.
  data$none <- NA
  expect_identical(plan_issue(data, "rt ~ cond + offset(log(none)) + (1 | subject)")$code, "E6052")
  data$rt[1L] <- "fast"
  expect_identical(plan_issue(data, "log(rt) ~ cond + (1 | subject)")$code, "E6052")
})

test_that("a protected slope refused for levels without rows names them", {
  data <- crossed_data()
  declared <- crossed_declaration()
  types <- c(item = "string", subject = "string", rep = "number", cond = "string",
             freq = "number", block = "string", rt = "number")
  declared$table <- list(fields = unname(Map(function(n, t) list(name = n, type = t),
                                             names(types), types)))
  declared$table$fields[[4L]]$categories <- list("a", "b", "filler")
  for (contrast in c("treatment", "sum", "simple")) {
    issue <- plan_issue(data, "rt ~ cond + (1 | subject)", validate_declaration(declared),
                        coding = list(cond = list(contrast = contrast)))
    expect_identical(issue$code, "E7311")
    expect_match(issue$message, "because the category 'filler' of 'cond' has no rows: drop it.",
                 fixed = TRUE)
  }
  # A combination without rows, under a declaration of the interaction.
  data <- data[!(data$cond == "b" & data$block == "y"), ]
  declared <- crossed_declaration()
  declared$estimands[[1L]]$term <- "cond:block"
  for (contrast in c("treatment", "sum")) {
    issue <- plan_issue(data, "rt ~ cond * block + (1 | subject)", declared,
                        coding = list(cond = list(contrast = contrast)))
    expect_identical(issue$code, "E7311")
    expect_match(issue$message, paste("because no row combines 'b' of 'cond' with 'y' of 'block':",
                                      "recode the combinations of levels that have rows as one",
                                      "factor."), fixed = TRUE)
  }
  # Rows that the table has, but the design sample has not.
  data <- crossed_data()
  data$freq[data$cond == "b"] <- NA
  issue <- plan_issue(data, "rt ~ block + cond + freq + (1 | subject)", crossed_declaration())
  expect_identical(issue$code, "E7322")
  expect_match(issue$message, "0 in every row of the design sample", fixed = TRUE)
  declared <- crossed_declaration()
  declared$estimands[[1L]]$term <- "cond:block"
  data <- crossed_data()
  data$cond[data$rep == 1] <- "c"
  data$freq[data$cond == "c"] <- NA
  issue <- plan_issue(data, "rt ~ cond + freq + (1 | subject)", crossed_declaration())
  expect_identical(issue$code, "E7311")
  expect_match(issue$message,
               "because every row of the category 'c' of 'cond' lacks a value of 'freq'.",
               fixed = TRUE)
  data <- crossed_data()
  data$freq[data$cond == "b" & data$block == "y"] <- NA
  issue <- plan_issue(data, "rt ~ freq + cond * block + (1 | subject)", declared)
  expect_identical(issue$code, "E7311")
  expect_match(issue$message, paste("because every row that combines 'b' of 'cond' with 'y' of",
                                    "'block' lacks a value of 'freq'."), fixed = TRUE)
})

test_that("a declared level decides for a unit written with '/' as for its own column", {
  skip_on_cran()
  data <- expand.grid(pupil = 1:8, class = 1:4, school = 1:6)
  data$class <- sprintf("s%dc%d", data$school, data$class)
  data$arm <- ifelse(match(data$class, unique(data$class)) %% 2 == 0, "new", "usual")
  # Miscoded rows, more than the parameter agreement allows.
  data$arm[c(1, 2, 90, 91)] <- "new"
  data$arm[c(9, 10)] <- "usual"
  data$score <- NA_real_
  declared <- declaration(
    units = list(declare_unit("school", "school"),
                 declare_unit("class", "class", nested_in = "school", id_scope = "global")),
    variables = list(score = declare_variable("outcome", measurement = "continuous"),
                     arm = declare_variable("assigned")),
    assignment = list(declare_assignment("arm", "class", randomised = TRUE, level = "between_unit"))
  )
  ceiling <- function(random) {
    expect_warning(plan <- plan_at_zero(data, paste("score ~ arm +", random), declared),
                   "'between_unit', but it varies within the members", fixed = TRUE)
    vapply(plan$ceiling$ir$random, function(term) length(term$columns), 0L)
  }
  expect_identical(ceiling("(1 | school) + (1 | class)"), c(2L, 1L))
  expect_identical(ceiling("(1 | school/class)"), c(2L, 1L))
})

# The lines of the preregistration text of a plan.
plan_text_lines <- function(plan) strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]

test_that("the texts name the centring and the sample columns, which no formula writes", {
  data <- crossed_data()
  data$vocab <- as.numeric(match(data$subject, unique(data$subject)))
  data$vocab[1:2] <- NA
  formula <- "rt ~ freq + (1 + freq | subject)"
  written <- function(plan) grep("^(Centring|Sample)", plan_text_lines(plan), value = TRUE)
  expect_length(written(plan_at_zero(data, formula)), 0L)
  centred <- plan_at_zero(data, formula, sample_columns = "vocab",
                          coding = list(freq = list(centring = "mean")))
  expect_identical(written(centred), c(
    paste("Centring of 'freq': at its mean over the design sample, rounded to 6 significant",
          "digits, in every formula below."),
    paste("Sample: every rung leaves out the rows with a missing value in 'vocab', which rung 0",
          "does not read.")
  ))
  text <- gsub("\n", " ", describe_plan(centred), fixed = TRUE)
  expect_match(text, paste("The numeric predictor 'freq' is centred at its mean over the design",
                           "sample, rounded to 6 significant digits, so that 0 stands for that",
                           "value."), fixed = TRUE)
  expect_match(text, paste("Every model of the plan leaves out the observations with a missing",
                           "value in 'vocab', which rung 0 does not use."), fixed = TRUE)
  fixed <- plan_at_zero(data, formula, coding = list(freq = list(centring = "value", value = "2.5")))
  expect_identical(written(fixed), "Centring of 'freq': at 2.5, in every formula below.")
})

test_that("the preregistration text names the trials and the event level", {
  data <- subject_data()
  data$hits <- 1
  data$tries <- 10
  response <- function(plan) grep("^Response", plan_text_lines(plan), value = TRUE)
  trials <- declaration(units = list(declare_unit("subject", "subject")), variables = list(
    hits = declare_variable("outcome", measurement = "binomial", trials = "tries")))
  expect_identical(
    response(plan_at_zero(data, "hits ~ cond + (1 | subject)", trials)),
    "Response: 'hits' counts the events out of the trials in 'tries', which no formula below writes."
  )
  data$ans <- rep(c("yes", "no"), length.out = nrow(data))
  event <- function(level) {
    plan_at_zero(data, "ans ~ cond + (1 | subject)", binary_declaration("ans", level))
  }
  expect_identical(response(event("yes")),
                   "Response: 'yes' is the modelled event of 'ans', which no formula below writes.")
  expect_identical(response(event("no")),
                   "Response: 'no' is the modelled event of 'ans', which no formula below writes.")
  expect_length(response(plan_at_zero(data, "tries ~ cond + (1 | subject)")), 0L)
})

test_that("a ladder of one rung has no other rung to select or report", {
  data <- expand.grid(trial = 1:9, id = 1:20)
  data$grp <- ifelse(data$id %% 2 == 0, "old", "young")
  data$id <- sprintf("p%02d", data$id)
  data$rt <- NA_real_
  declared <- declaration(
    units = list(declare_unit("id", "id", role = "participant")),
    observation = declare_observation(key = c("id", "trial")),
    features = "observational",
    variables = list(rt = declare_variable("outcome", measurement = "continuous")),
    estimands = list(declare_estimand("age", "grp", kind = "association"))
  )
  plan <- plan_at_zero(data, "rt ~ grp + (1 | id)", declared)
  expect_length(plan$design$rungs, 1L)
  text <- preregistration_text(plan)
  expect_match(text, paste("The ladder has one rung, so the confirmatory model is rung 0 and the",
                           "stopping rule localised_backoff, version 1, has no other to select."),
               fixed = TRUE)
  expect_no_match(text, "sensitivity analyses", fixed = TRUE)
})

test_that("a step to complex random intercepts names the factor whose slope it replaces", {
  data <- expand.grid(rep = 1:6, accent = c("a", "b", "c", "d"), who = 1:18,
                      stringsAsFactors = FALSE)
  data$dur <- (data$rep * 7 + data$who * 3) %% 11
  data$who <- sprintf("w%02d", data$who)
  data$rt <- NA_real_
  lines <- plan_text_lines(plan_at_zero(data, "rt ~ accent + dur + (1 | who)"))
  expect_match(grep("^Rung 1", lines, value = TRUE), paste(
    "replacing the slope of 'accent' in '1 + accent + dur | who' by complex random intercepts,",
    "which restrict the correlations between the levels of 'accent' to be non-negative"
  ), fixed = TRUE)
})

test_that("a slope lost beside another random term is refused with that term's factor", {
  data <- expand.grid(rep = 1:6, cond = c("a", "b", "c"), subject = 1:16, stringsAsFactors = FALSE)
  data$subject <- sprintf("s%02d", data$subject)
  data$rt <- NA_real_
  declared <- function(estimands = NULL) {
    declaration(
      units = list(declare_unit("subject", "subject", role = "participant")),
      observation = declare_observation(key = c("subject", "cond", "rep")),
      variables = list(rt = declare_variable("outcome", measurement = "continuous"),
                       cond = declare_variable("assigned")),
      estimands = estimands
    )
  }
  formula <- "rt ~ cond + (1 | subject) + (1 | subject:cond)"
  focal <- list(declare_estimand("effect", "cond", kind = "total_effect"))
  issue <- plan_issue(data, formula, declared(focal))
  expect_identical(issue$code, "E7311")
  expect_match(issue$message, paste0("the design identifies it only without the random effects of ",
                                     "'subject:cond'"), fixed = TRUE)
  # Without a focal estimand, the description states the budget of the finer
  # groups, 48 - 3, and that 'cond' is compared within the subjects.
  text <- gsub("\n", " ", describe_plan(plan_at_zero(data, formula, declared())), fixed = TRUE)
  expect_match(text, "45 degrees of freedom remain between the groups", fixed = TRUE)
  expect_match(text, paste("The effect of 'cond', which does not vary within these groups but",
                           "varies within those of 'subject', has fewer degrees of freedom than",
                           "these."), fixed = TRUE)
  expect_match(text, "because this design cannot determine every parameter", fixed = TRUE)
})

test_that("cluster_robust_cr2 needs a linear mixed model and names its clusters", {
  data <- school_data()
  formula <- "y ~ arm + (1 | school/class)"
  plan <- plan_at_zero(data, formula, school_declaration(), terminal = "cluster_robust_cr2")
  expect_match(preregistration_text(plan), paste("CR2 cluster-robust inference, clustered on",
                                                 "'school', which is engine-specific"),
               fixed = TRUE)
  issue <- plan_issue(data, formula, school_declaration(), family = "gamma",
                      terminal = "cluster_robust_cr2")
  expect_identical(issue$code, "E7321")
})

test_that("a run bound to a plan has the family of the plan", {
  data <- subject_data()
  data$acc <- rep(c(1, 0, 1, 1, 0), length.out = nrow(data))
  formula <- "acc ~ cond + (1 | subject)"
  plan <- plan_at_zero(data, formula, family = "binomial")
  rung <- plan_text_lines(plan)
  rung <- sub("^Rung 0: (.*) \\([a-z_ ]*\\)\\.$", "\\1", grep("^Rung 0", rung, value = TRUE)[1L])
  bound <- audit_at_zero(data, rung, plan = plan)
  expect_identical(bound$document$inputs$model$family_class, "bernoulli")
  issue <- audit_issue(data, rung, family = "poisson", plan = plan)
  expect_identical(issue$code, "E7310")
  expect_match(issue$message, "its family differs", fixed = TRUE)
})

test_that("fixed-effects columns that the engines leave out are named", {
  data <- school_data()
  data$region <- ifelse(data$school %in% c("s1", "s2"), "north", "south")
  data$place <- paste("the", data$region)
  expect_warning(
    plan <- design_plan(data, "y ~ region + place + (1 | school)"),
    paste("The engines fit every rung without the columns of the fixed part that are 0 in every",
          "row of the design sample or depend on earlier columns, and the coefficients of any",
          "columns on which they depend include their effects. Columns left out:",
          "'place[the south]'."),
    fixed = TRUE
  )
  expect_length(plan$design$rungs[[1L]]$ir$fixed$columns, 3L)
  # A focal term that the others determine, whatever the order of the formula.
  for (fixed in c("class + arm", "arm + class")) {
    issue <- plan_issue(data, paste("y ~", fixed, "+ (1 | school) + (1 | class)"),
                        school_declaration())
    expect_identical(issue$code, "E7322")
    expect_match(issue$message, "cannot separate the focal term 'arm' from the other fixed effects",
                 fixed = TRUE)
  }
  # A factor of which the others determine one column.
  data <- crossed_data()
  data$type <- ifelse(data$cond == "b" & data$rep == 1, "c", data$cond)
  declared <- crossed_declaration()
  declared$estimands[[1L]]$term <- "type"
  expect_warning(design_plan(data, "rt ~ type + cond + (1 | subject)", declared),
                 "depend on the other fixed effects: 'type'. Columns left out: 'cond[b]'.",
                 fixed = TRUE)
  # An arm that loses every row to a missing covariate gives a column of 0,
  # which no other effect determines.
  schools <- school_data()
  schools$arm <- c("control", "mentoring", "tutoring")[as.integer(substr(schools$class, 2, 3)) %%
                                                         3 + 1]
  schools$base <- ifelse(schools$arm == "tutoring", NA, seq_len(nrow(schools)) %% 7)
  expect_warning(design_plan(schools, "y ~ arm + base + (1 | class)", school_declaration()),
                 paste("that are 0 in every row or depend on the other fixed effects: 'arm'.",
                       "Columns left out: 'arm[tutoring]'."), fixed = TRUE)
  # The main effects of an incomplete factorial are not refused.
  data <- data[!(data$cond == "b" & data$block == "y"), ]
  expect_warning(design_plan(data, "rt ~ cond * block + (1 | subject)", crossed_declaration()),
                 "effects. Columns left out: 'cond[b]:block[y]'.", fixed = TRUE)
})

test_that("the budget of classes with unique labels is not that of an effect within schools", {
  # Twelve schools, whose number the privacy filter shows.
  data <- rbind(school_data(), school_data())
  second <- rep(c("", "b"), each = nrow(data) / 2)
  data$school <- paste0(data$school, second)
  data$class <- paste0(data$class, second)
  data$region <- ifelse(second == "b", "north", "south")
  text <- function(formula) {
    gsub("\n", " ", describe_plan(plan_at_zero(data, formula)), fixed = TRUE)
  }
  expect_match(text("y ~ arm + (1 | school) + (1 | class)"),
               paste("so these degrees of freedom limit its precision. If these groups lie within",
                     "those of 'school', it has fewer degrees of freedom than these."), fixed = TRUE)
  expect_match(text("y ~ arm + region + (1 | school) + (1 | class)"),
               paste("such as 'arm' and 'region', can be estimated only from the differences",
                     "between the groups, so these degrees of freedom limit their precision. If",
                     "these groups lie within those of 'school', they have fewer degrees of",
                     "freedom than these."), fixed = TRUE)
  # Schools do not lie within classes, of which there are more.
  region <- text("y ~ region + (1 | school) + (1 | class)")
  expect_length(gregexpr("If these groups lie within", region, fixed = TRUE)[[1L]], 1L)
  expect_match(region, "If these groups lie within those of 'school', it has fewer", fixed = TRUE)
})
