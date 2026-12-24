# The execution bindings of a plan in R (docs/spec/documents.md, Execution
# bindings and The plan builder). The binding for brms is built with a given
# version, so that these tests need neither brms nor lme4.

bound_at_zero <- function(...) {
  with_audit_time(design_plan(...), "0")
}

# The binding for brms of a plan, with its hash.
brms_entry <- function(plan, version = "2.23.0") {
  mixedcheck:::brms_binding(plan$design, plan$design_plan_hash, version)
}

# Twelve subjects, each seen twice in each of two conditions, with a numeric
# predictor, an outcome that is never read, a number of trials, weights and
# outcomes of two categories.
binding_data <- function() {
  data <- expand.grid(rep = 1:2, cond = c("a", "b"), subject = sprintf("s%02d", 1:12),
                      stringsAsFactors = FALSE)
  data$x <- (seq_len(nrow(data)) * 7) %% 11
  data$y <- NA_real_
  data$n <- 10
  data$w <- 1 + seq_len(nrow(data)) %% 3
  data$acc <- NA_character_
  data$k <- NA_real_
  data
}

trials_declaration <- function() {
  declaration(variables = list(
    y = declare_variable("outcome", measurement = "binomial", trials = "n")
  ))
}

# Every test of this file runs on CRAN, where test-plan.R skips its tests
# of binomial responses and, except for the line of the weights, of the text
# of a plan. CI runs every test.
test_that("the brms binding calls brm with the plan's family and brms's defaults", {
  plan <- bound_at_zero(binding_data(), "y ~ x + (1 | subject)")
  entry <- brms_entry(plan)
  expect_identical(entry$hash, canonical_hash(entry$binding, "hashable"))
  binding <- entry$binding
  expect_identical(binding$design_plan_hash, plan$design_plan_hash)
  expect_identical(binding$language, "R")
  expect_identical(binding$engine, list(name = "brms", version = "2.23.0"))
  expect_identical(binding[["function"]], "brm")
  expect_identical(binding$family_call, "gaussian(link = \"identity\")")
  expect_identical(binding$priors, "engine_defaults")
  # NUTS, the sampler of Stan, with the default settings of brms.
  expect_identical(vapply(binding$optimisers, function(o) o$name, ""), "NUTS")
  expect_length(binding$optimisers[[1L]]$settings, 0L)
  # Every name is one that brms accepts, so none is renamed.
  expect_null(binding$names)
  expect_length(binding$rungs, length(plan$design$rungs))
  for (rung in binding$rungs) {
    expect_identical(rung$availability, list(value = "available"))
  }
  expect_identical(binding$rungs[[1L]]$encoding, "`y` ~ 1 + `x` + (1 + `x` | `subject`)")
  expect_identical(binding$rungs[[2L]]$encoding,
                   "`y` ~ 1 + `x` + (1 | `subject`) + (0 + `x` | `subject`)")
  # The plan validates with the binding.
  plan$bindings <- list(entry)
  expect_identical(validate_plan(plan), plan)
})

test_that("a binomial response is binomial with trials and bernoulli without", {
  data <- binding_data()
  random <- " ~ 1 + `cond.b.` + (1 + `cond.b.` | `subject`)"
  trials <- brms_entry(bound_at_zero(data, "y ~ cond + (1 | subject)", trials_declaration()))
  expect_identical(trials$binding$family_call, "binomial(link = \"logit\")")
  expect_identical(trials$binding$rungs[[1L]]$encoding, paste0("`y` | trials(`n`)", random))
  # Weights follow the trials after '|'.
  weighted <- brms_entry(bound_at_zero(data, "y ~ cond + (1 | subject)", trials_declaration(),
                                       weights = "w"))
  expect_identical(weighted$binding$rungs[[1L]]$encoding,
                   paste0("`y` | trials(`n`) + weights(`w`)", random))
  event <- declaration(variables = list(
    acc = declare_variable("outcome", measurement = "binary", event_level = "yes")
  ))
  binary <- brms_entry(bound_at_zero(data, "acc ~ cond + (1 | subject)", event))
  expect_identical(binary$binding$family_call, "bernoulli(link = \"logit\")")
  expect_identical(binary$binding$rungs[[1L]]$encoding, paste0("I(`acc` == \"yes\")", random))
  given <- brms_entry(bound_at_zero(data, "k ~ cond + (1 | subject)", family = "binomial",
                                    weights = "w"))
  expect_identical(given$binding$family_call, "bernoulli(link = \"logit\")")
  expect_identical(given$binding$rungs[[1L]]$encoding, paste0("`k` | weights(`w`)", random))
})

test_that("no rung is available to brms where it would fit another model", {
  data <- binding_data()
  values <- function(...) {
    binding <- brms_entry(bound_at_zero(data, ...))$binding
    expect_null(binding$rungs[[1L]]$encoding)
    expect_null(binding$names)
    unique(lapply(binding$rungs, function(rung) rung$availability))
  }
  refused <- list(list(detail = "brms", reason = "not_expressible", value = "not_available"))
  # Precision weights of a family with a dispersion.
  for (family in c("gaussian", "gamma", "inverse_gaussian")) {
    expect_identical(values("k ~ cond + (1 | subject)", weights = "w", family = family), refused,
                     label = family)
  }
  # Trials and event levels outside the binomial family.
  expect_identical(values("y ~ cond + (1 | subject)", trials_declaration(), family = "gaussian"),
                   refused)
  event <- declaration(variables = list(
    acc = declare_variable("outcome", measurement = "binary", event_level = "yes")
  ))
  expect_identical(values("acc ~ cond + (1 | subject)", event, family = "gaussian"), refused)
  # The weights of a count multiply its log-likelihood in lme4 and in brms.
  count <- brms_entry(bound_at_zero(data, "k ~ cond + (1 | subject)", weights = "w",
                                    family = "poisson"))
  expect_identical(count$binding$rungs[[1L]]$encoding,
                   "`k` | weights(`w`) ~ 1 + `cond.b.` + (1 + `cond.b.` | `subject`)")
})

test_that("the brms family follows the plan's family with its link", {
  plan <- bound_at_zero(binding_data(), "k ~ cond + (1 | subject)", family = "cumulative")
  entry <- brms_entry(plan)
  expect_identical(entry$binding$family_call, "cumulative(link = \"logit\")")
  expect_identical(entry$binding$rungs[[1L]]$encoding,
                   "`k` ~ 1 + `cond.b.` + (1 + `cond.b.` | `subject`)")
  calls <- c(poisson = "poisson(link = \"log\")",
             negative_binomial = "negbinomial(link = \"log\")",
             beta = "Beta(link = \"logit\")", gamma = "Gamma(link = \"inverse\")",
             inverse_gaussian = "inverse.gaussian(link = \"1/mu^2\")")
  links <- c(poisson = "log", negative_binomial = "log", beta = "logit", gamma = "inverse",
             inverse_gaussian = "1/mu^2")
  for (family in names(calls)) {
    design <- plan$design
    design$family <- list(link = links[[family]], name = family, source = "argument")
    binding <- mixedcheck:::brms_binding(design, plan$design_plan_hash, "2.23.0")$binding
    expect_identical(binding$family_call, calls[[family]], label = family)
  }
})

test_that("names that brms refuses are renamed in the order of first appearance", {
  data <- binding_data()
  names(data)[names(data) == "subject"] <- "subject id"
  # Eight groups that cross the subjects, within which the condition is
  # constant.
  data$`if` <- sprintf("i%d", (seq_len(nrow(data)) - 1L) %% 8L + 1L)
  plan <- bound_at_zero(data, "log(n) ~ cond + offset(log(w)) + (1 | `subject id`) + (1 | `if`)")
  binding <- brms_entry(plan)$binding
  # The canonical order of the members is the order of their names.
  expect_identical(binding$names, list(`cond[b]` = "cond.b.", `if` = "if.",
                                       `subject id` = "subject.id"))
  expect_identical(binding$rungs[[1L]]$encoding, paste(
    "log(`n`) ~ 1 + `cond.b.` + offset(log(`w`)) + (1 + `cond.b.` | `subject.id`) +",
    "(1 | `if.`)"
  ))
  # Each rule of the renaming, and a new name that a name of the encoding
  # already holds. The accented name is written by its code points, so that
  # the file stays ASCII.
  accented <- intToUtf8(c(0xe9, 0x74, 0xe9))
  columns <- c("(Intercept)", "cond[b]", "cond.b.", "TRUE", "1x", ".5", "_u", "..1", "...",
               "x y", "x.y", accented, ".x", "a_b", "a__b", "b_", "Intercept")
  rungs <- list(list(ir = list(
    response = list(variable = "y", transform = "identity"),
    fixed = list(columns = lapply(columns, function(name) list(name = name))),
    offsets = list(),
    random = list(list(columns = list(list(name = "(Intercept)")), grouping = list("x y")))
  )))
  expect_identical(mixedcheck:::brms_names(rungs), stats::setNames(
    c("cond.b..1", "TRUE.", "X1x", "X.5", "X_u", "..1.", "....", "x.y.1", ".t.", "a._b", "b.",
      "Intercept."),
    c("cond[b]", "TRUE", "1x", ".5", "_u", "..1", "...", "x y", accented, "a__b", "b_",
      "Intercept")
  ))
})

test_that("design_plan() writes the binding for brms after the one for lme4", {
  data <- binding_data()
  # Which engines count as installed, whatever the machine has.
  installed <- c("lme4", "brms")
  local_mocked_bindings(
    engine_installed = function(package) package %in% installed,
    engine_version = function(package) if (package == "brms") "2.23.0" else "1.1-37"
  )
  plan <- bound_at_zero(data, "y ~ x + (1 | subject)")
  engines <- vapply(plan$bindings, function(entry) entry$binding$engine$name, "")
  expect_identical(engines, c("lme4", "brms"))
  expect_identical(plan$bindings[[2L]], brms_entry(plan))
  installed <- "brms"
  plan <- bound_at_zero(data, "y ~ x + (1 | subject)")
  expect_identical(vapply(plan$bindings, function(entry) entry$binding$engine$name, ""), "brms")
  installed <- character(0)
  expect_length(bound_at_zero(data, "y ~ x + (1 | subject)")$bindings, 0L)
})

test_that("the texts of a plan state the binding for brms and its priors", {
  plan <- bound_at_zero(binding_data(), "y ~ x + (1 | subject)")
  entry <- brms_entry(plan)
  plan$bindings <- list(entry)
  lines <- strsplit(preregistration_text(plan), "\n", fixed = TRUE)[[1L]]
  expect_identical(lines[length(lines)], paste0(
    "brms 2.23.0 (R), brm with the family gaussian(link = \"identity\"), with the default ",
    "priors of brms: ", entry$hash
  ))
  text <- describe_plan(plan)
  flat <- gsub(" +", " ", paste(trimws(strsplit(text, "\n", fixed = TRUE)[[1L]]),
                                collapse = " "))
  expect_true(grepl(paste(
    "Engines An engine is the software that fits the models, and it can express a rung when",
    "it can fit that model as the plan writes it. brms 2.23.0 (R) can express every rung.",
    "brms fits models by Bayesian estimation, which needs prior distributions for the",
    "parameters. The plan records none, so brms would use its default priors."
  ), flat, fixed = TRUE))
})

test_that("lme4 can express no rung of a response with trials outside the binomial family", {
  skip_if_not_installed("lme4")
  data <- binding_data()
  for (family in c("gaussian", "poisson", "gamma")) {
    plan <- bound_at_zero(data, "y ~ x + (1 | subject)", trials_declaration(), family = family)
    binding <- plan$bindings[[1L]]$binding
    expect_identical(binding$engine$name, "lme4")
    expect_identical(binding[["function"]], if (family == "gaussian") "lmer" else "glmer")
    for (rung in binding$rungs) {
      expect_identical(rung, list(availability = list(detail = "lme4", reason = "not_expressible",
                                                      value = "not_available")))
    }
  }
  plan <- bound_at_zero(data, "y ~ x + (1 | subject)", trials_declaration())
  expect_match(plan$bindings[[1L]]$binding$rungs[[1L]]$encoding, "cbind(`y`, `n` - `y`)",
               fixed = TRUE)
})

test_that("the brms encodings leave out the fixed columns that depend on others", {
  data <- binding_data()
  data$x2 <- 2 * data$x
  expect_warning(plan <- bound_at_zero(data, "y ~ x + x2 + (1 | subject)"),
                 "depend on earlier columns: 'x2'", fixed = TRUE)
  expect_length(plan$design$rungs[[1L]]$ir$fixed$columns, 3L)
  bindings <- with_mocked_bindings(
    mixedcheck:::plan_bindings(plan$design, plan$design_plan_hash, "x2"),
    engine_installed = function(package) package == "brms",
    engine_version = function(package) "2.23.0", .package = "mixedcheck"
  )
  expect_length(bindings, 1L)
  expect_match(bindings[[1L]]$binding$rungs[[1L]]$encoding, "^`y` ~ 1 \\+ `x` \\+ \\(")
})
