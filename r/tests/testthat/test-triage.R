# The convergence-triage core of M3b (docs/spec/documents.md, Executing a
# plan in R): the probe, the optimisation statuses, the restart, the
# boundary directions and the stopping rules of plan_walk().

# Subjects crossed with items, a focal condition of two levels within both
# by a Latin square, so that each subject meets each item once, and a
# simulated outcome with random intercepts and condition slopes.
walk_data <- function(seed = 1, slope_sd = 0.3, subjects = 12L, items = 8L, scale = 1) {
  d <- expand.grid(item = sprintf("i%02d", seq_len(items)),
                   subject = sprintf("s%02d", seq_len(subjects)), stringsAsFactors = FALSE)
  s <- match(d$subject, unique(d$subject))
  i <- match(d$item, unique(d$item))
  d$cond <- c("a", "b")[(s + i) %% 2L + 1L]
  # A numeric covariate within subjects and items, in units that the scale
  # changes.
  d$x <- ((s * 7L + i * 3L) %% 5L - 2) * scale
  withr_seed(seed, {
    x <- ifelse(d$cond == "b", 0.5, -0.5)
    d$rt <- stats::rnorm(subjects, sd = 0.6)[s] + stats::rnorm(items, sd = 0.4)[i] +
      x * (stats::rnorm(subjects, sd = slope_sd)[s] + stats::rnorm(items, sd = slope_sd)[i]) +
      0.2 * d$x / scale + stats::rnorm(nrow(d))
  })
  d
}

# Evaluates an expression with the random-number generator seeded and then
# restored to its state before.
withr_seed <- function(seed, expr) {
  old <- if (exists(".Random.seed", globalenv())) get(".Random.seed", globalenv())
  on.exit(if (is.null(old)) rm(".Random.seed", envir = globalenv()) else
    assign(".Random.seed", old, globalenv()))
  set.seed(seed)
  expr
}

walk_declaration <- function(term = "cond",
                             outcome = declare_variable("outcome", measurement = "continuous")) {
  declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item")),
    variables = list(rt = outcome, cond = declare_variable("assigned")),
    estimands = list(declare_estimand("focal", term, kind = "total_effect")),
    features = "crossed_experiment"
  )
}

walk_plan <- function(data, formula = "rt ~ cond + (1 | subject) + (1 | item)",
                      declaration = walk_declaration(), ...) {
  with_audit_time(design_plan(data, formula, declaration, ...), "0")
}

statuses <- c("at_optimum", "near_optimum", "not_converged", "not_certified",
              "objective_unavailable")

test_that("the lme4 binding records its optimisers with their settings", {
  skip_if_not_installed("lme4")
  plan <- walk_plan(walk_data())
  optimisers <- plan$bindings[[1L]]$binding$optimisers
  expect_identical(vapply(optimisers, function(o) o$name, ""), c("nloptwrap", "Nelder_Mead"))
  expect_identical(optimisers[[1L]]$settings$algorithm, "NLOPT_LN_BOBYQA")
  expect_equal(optimisers[[1L]]$settings$maxeval, 100000)
  expect_identical(optimisers[[2L]]$settings$FtolAbs, "0.00001")
  # A plan of another family names the same optimisers without settings.
  plan <- walk_plan(walk_data(), family = "gamma")
  optimisers <- plan$bindings[[1L]]$binding$optimisers
  expect_identical(vapply(optimisers, function(o) o$name, ""), c("nloptwrap", "Nelder_Mead"))
  expect_identical(lengths(lapply(optimisers, function(o) o$settings)), c(0L, 0L))
})

test_that("the probe certifies a minimum, finds a lower point and refuses a saddle", {
  quadratic <- function(theta) sum((theta - c(1, 2))^2 * c(3, 5)) + 10
  at_minimum <- objective_probe(quadratic, c(1, 2), c(0, -Inf))
  expect_true(at_minimum$certified)
  values <- vapply(at_minimum$points, function(p) p$value, 0)
  expect_gte(min(values), 10)
  # Away from the minimum, the Newton step finds a lower objective.
  away <- objective_probe(quadratic, c(1.5, 1.2), c(0, -Inf))
  expect_true(away$certified)
  expect_lt(min(vapply(away$points, function(p) p$value, 0)), 10 + 1e-6)
  # A parameter at its bound with a positive derivative stays there.
  bounded <- function(theta) (theta[1] + 1)^2 + (theta[2] - 2)^2
  probe <- objective_probe(bounded, c(0, 2), c(0, -Inf))
  expect_true(probe$certified)
  expect_true(all(vapply(probe$points, function(p) p$theta[1] >= 0, NA)))
  # A parameter at its bound with a negative derivative is released.
  released <- objective_probe(function(theta) (theta[1] - 1)^2, 0, 0)
  expect_lt(min(vapply(released$points, function(p) p$value, 0)), 0.01)
  # A saddle is not certified.
  saddle <- objective_probe(function(theta) theta[1]^2 - theta[2]^2, c(0.5, 0.5), c(-Inf, -Inf))
  expect_false(saddle$certified)
  # Above max_probe_parameters, no derivatives are computed.
  q <- triage_settings$max_probe_parameters + 1L
  large <- objective_probe(function(theta) sum(theta^2), rep(1, q), rep(0, q))
  expect_false(large$certified)
  expect_length(large$points, 0L)
})

test_that("the probe certifies no fit with a value that is not finite or an evaluation that fails", {
  # The differences are finite, and every Newton step falls where the
  # objective is not.
  cliff <- objective_probe(function(t) if (t < 1.99) NaN else (t - 1)^2, 2, -Inf)
  expect_false(cliff$certified)
  expect_true(all(is.finite(vapply(cliff$points, function(p) p$value, 0))))
  # An error of the deviance function in a difference or in a Newton step is
  # reported as a warning at each evaluation, which triage_rung() logs.
  probe <- function(devfun) {
    reported <- character(0)
    value <- withCallingHandlers(objective_probe(devfun, 2, -Inf), warning = function(w) {
      reported <<- c(reported, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
    expect_identical(unique(reported), "not positive")
    value
  }
  failing <- probe(function(t) if (t > 2) stop("not positive") else t^2)
  expect_false(failing$certified)
  expect_length(failing$points, 1L)
  failing <- probe(function(t) if (t < 1.99) stop("not positive") else (t - 1)^2)
  expect_false(failing$certified)
})

test_that("a walk triages every rung it visits and selects a rung or the terminal state", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  plan <- walk_plan(data)
  walk <- plan_walk(plan, data, walk_declaration())
  expect_identical(walk$rule, "localised_backoff")
  expect_identical(vapply(walk$rungs, function(f) f$rung, 0L), walk$visited)
  for (fit in walk$rungs) {
    expect_true(fit$status %in% statuses)
    expect_gte(fit$gap, 0)
    expect_lte(fit$objective$best, fit$objective$engine)
  }
  expect_true(is.null(walk$selected) != is.null(walk$terminal))
  # A forced walk fits every rung and gives the decisions of every rule.
  forced <- plan_walk(plan, data, walk_declaration(), force = TRUE)
  expect_length(forced$rungs, length(plan$design$rungs))
  expect_named(forced$rules, c("localised_backoff", "protected_lrt", "no_reduction"))
  expect_identical(forced$rules$localised_backoff$selected, walk$selected)
  expect_true(all(vapply(forced$rungs, function(f) !is.na(f$objective$restart), NA)))
  expect_identical(forced$rules$no_reduction$visited, 0L)
})

test_that("a walk refuses exploratory plans and plans without an lme4 binding", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  exploratory <- walk_plan(data, declaration = NULL)
  expect_error(plan_walk(exploratory, data), "exploratory")
  plan <- walk_plan(data)
  plan$bindings <- list()
  expect_error(plan_walk(plan, data, walk_declaration()), "no lme4 binding")
  # A run without the plan's declaration gives E7310.
  plan <- walk_plan(data)
  expect_error(plan_walk(plan, data), class = "mixedcheck_error")
})

test_that("a walk takes the family from the plan and not from the declaration", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  # A continuous outcome planned with another family, given as an argument.
  plan <- walk_plan(data, family = "gamma")
  expect_error(plan_walk(plan, data, walk_declaration()), "Gaussian models only")
  # An outcome declared a count, whose family the argument sets to gaussian.
  data$rt <- round(exp(data$rt / 4) * 5)
  counts <- walk_declaration(outcome = declare_variable("outcome", measurement = "count"))
  expect_error(plan_walk(walk_plan(data, declaration = counts), data, counts),
               "Gaussian models only")
  plan <- walk_plan(data, declaration = counts, family = "gaussian")
  walk <- plan_walk(plan, data, counts)
  expect_true(is.null(walk$selected) != is.null(walk$terminal))
  # lmer() fits no response with trials.
  data$n <- max(data$rt)
  trials <- walk_declaration(outcome = declare_variable("outcome", measurement = "binomial",
                                                        trials = "n"))
  plan <- walk_plan(data, declaration = trials, family = "gaussian")
  expect_error(plan_walk(plan, data, trials), "no response with trials")
})

test_that("a response with an event level is fitted as its indicator", {
  skip_if_not_installed("lme4")
  data <- walk_data(seed = 9)
  # The event is written in the data with a combining accent and in the
  # declaration with the composed letter, which are one string after NFC
  # normalisation.
  event <- intToUtf8(c(0x73, 0xed))
  hit <- data$rt > stats::median(data$rt)
  data$rt <- ifelse(hit, intToUtf8(c(0x73, 0x69, 0x301)), "no")
  binary <- walk_declaration(outcome = declare_variable("outcome", measurement = "binary",
                                                        event_level = event))
  plan <- walk_plan(data, declaration = binary, family = "gaussian")
  setting <- walk_setting(plan, data, binary)
  last <- length(plan$design$rungs) - 1L
  fit <- triage_rung(setting, last, plan_lme4_binding(plan))
  expect_true(fit$converged)
  data$hit <- as.numeric(hit)
  data$x_cond <- as.numeric(data$cond == "b")
  direct <- suppressWarnings(suppressMessages(lme4::lmer(
    hit ~ x_cond + (1 | subject) + (0 + x_cond | subject) + (1 | item) + (0 + x_cond | item),
    data = data, REML = TRUE)))
  expect_lt(abs(fit$objective$best - lme4::REMLcrit(direct)), 1e-4)
})

test_that("the grouping levels of a rung are those that the plan counts", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  # One subject is written with a composed letter in half of its rows and
  # with a combining accent in the others, which are one level after NFC.
  rows <- which(data$subject == "s01")
  data$subject[rows] <- rep(c(intToUtf8(c(0x73, 0xe9)), intToUtf8(c(0x73, 0x65, 0x301))),
                            length.out = length(rows))
  # Numbers that agree to 15 significant digits are two levels.
  number <- match(data$item, unique(data$item))
  data$item <- ifelse(number == 1L, 0.3, ifelse(number == 2L, 0.1 + 0.2, number))
  plan <- walk_plan(data)
  setting <- walk_setting(plan, data, walk_declaration())
  frame <- rung_frame(setting$rungs[[1L]]$ir, setting$table)$frame
  expect_identical(nlevels(factor(frame$g1)), 12L)
  expect_identical(nlevels(factor(frame$g2)), 8L)
  expect_length(unique(frame$g1[rows]), 1L)
})

test_that("a rung is refused when the binding encodes another", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  plan <- walk_plan(data)
  binding <- plan_lme4_binding(plan)
  binding$rungs[[1L]]$encoding <- binding$rungs[[2L]]$encoding
  expect_error(triage_rung(walk_setting(plan, data, walk_declaration()), 0L, binding),
               "Rung 0 of the data is not the rung")
})

test_that("a first optimiser stopped early is not converged or restarted", {
  skip_if_not_installed("lme4")
  data <- walk_data(slope_sd = 0.5)
  plan <- walk_plan(data, "rt ~ cond + x + (1 | subject) + (1 | item)")
  setting <- walk_setting(plan, data, walk_declaration())
  binding <- plan_lme4_binding(plan)
  # The decorrelated rung has few enough parameters for the probe.
  k <- which(vapply(plan$design$rungs, function(r) identical(r$step$kind, "decorrelate"), NA))[1L] - 1L
  good <- triage_rung(setting, k, binding)
  expect_true(good$certified)
  expect_identical(good$status, "at_optimum")
  stopped <- binding
  stopped$optimisers[[1L]]$settings <- list(maxeval = 3L, restart_edge = FALSE,
                                            boundary_tol = "0")
  starts <- list()
  optimise <- lme4_optimise
  local_mocked_bindings(lme4_optimise = function(devfun, optimiser, start) {
    result <- optimise(devfun, optimiser, start)
    starts[[optimiser$name]] <<- list(start = start, end = result$theta)
    result
  })
  early <- triage_rung(setting, k, stopped, force = TRUE)
  # The restart begins where the first optimiser stopped.
  expect_null(starts$nloptwrap$start)
  expect_identical(starts$Nelder_Mead$start, starts$nloptwrap$end)
  # Three evaluations leave the fit far from the optimum. Either the probe
  # certifies the point and finds a gap beyond near_optimum, or it cannot
  # certify it and the restart reaches another objective. Either way the
  # fit has not converged and the walk would step on.
  expect_gt(early$objective$engine, good$objective$best + triage_settings$near_optimum)
  expect_gt(early$gap, triage_settings$near_optimum)
  expect_identical(early$gap, early$objective$engine - early$objective$best)
  expect_true(early$status %in% c("not_converged", "not_certified"))
  expect_false(early$converged)
  # Rung 0, with 12 covariance parameters, has more than the probe takes, so
  # the second optimiser restarts it and decides its convergence.
  zero <- triage_rung(setting, 0L, binding)
  expect_identical(zero$status, "not_certified")
  expect_false(is.na(zero$objective$restart))
  expect_identical(zero$converged,
                   abs(zero$objective$restart - zero$objective$engine) <=
                     objective_tolerance(zero$objective$best))
})

test_that("the rank criterion does not depend on the units of a predictor", {
  skip_if_not_installed("lme4")
  formula <- "rt ~ cond + x + (1 | subject) + (1 | item)"
  walks <- lapply(c(1, 10, 0.1), function(scale) {
    data <- walk_data(seed = 3, slope_sd = 0, scale = scale)
    plan <- walk_plan(data, formula)
    plan_walk(plan, data, walk_declaration(), force = TRUE)
  })
  summary <- function(walk) {
    lapply(walk$rungs, function(f) {
      list(f$status, lapply(f$directions, function(d) list(d$term, d$dimension, d$protected)))
    })
  }
  expect_identical(summary(walks[[2L]]), summary(walks[[1L]]))
  expect_identical(summary(walks[[3L]]), summary(walks[[1L]]))
  expect_identical(walks[[2L]]$rules, walks[[1L]]$rules)
})

test_that("the boundary directions are the null spaces of the relative covariances", {
  skip_if_not_installed("lme4")
  data <- walk_data()
  plan <- walk_plan(data, "rt ~ cond + x + (1 | subject) + (1 | item)")
  setting <- walk_setting(plan, data, walk_declaration())
  ir <- setting$rungs[[1L]]$ir
  prepared <- rung_frame(ir, setting$table)
  blocks <- lme4_objective(prepared)$blocks
  # The blocks of rung 0 have the columns of the intercept, cond and x, and
  # theta holds the lower triangle of each Lambda by columns.
  expect_identical(vapply(blocks, function(b) b$columns, 0L), c(3L, 3L))
  directions <- function(subject, item) {
    theta <- list(subject = subject, item = item)
    order <- vapply(blocks, function(b) ir$random[[block_term(b, prepared, ir)]]$factor, "")
    lapply(boundary_directions(unlist(theta[order], use.names = FALSE), blocks, prepared, ir,
                               setting$protected), function(d) {
      list(factor = d$factor, dimension = d$dimension, protected = d$protected,
           variables = lapply(d$components, function(c) c$variables))
    })
  }
  full <- c(1, 0.3, 0.2, 0.5, 0.1, 0.4)
  expect_length(directions(full, full), 0L)
  # No variance of x by item, whose components are unprotected.
  expect_identical(directions(full, c(1, 0.3, 0, 0.5, 0, 0)),
                   list(list(factor = "item", dimension = 1L, protected = FALSE,
                             variables = list("x"))))
  # No variance of the focal slope by subject, which is protected.
  expect_identical(directions(c(1, 0, 0.2, 0, 0, 0.4), full),
                   list(list(factor = "subject", dimension = 1L, protected = TRUE,
                             variables = list("cond"))))
  # A slope of x that is a multiple of the intercept loads on both.
  expect_identical(directions(c(1, 0.5, 1, 0.6, 0, 0), full),
                   list(list(factor = "subject", dimension = 1L, protected = TRUE,
                             variables = list(character(0), "x"))))
})

test_that("a factor whose name needs quoting is walked as any other", {
  skip_if_not_installed("lme4")
  accented <- intToUtf8(c(0x66, 0xe9))
  combining <- intToUtf8(c(0x66, 0x65, 0x301))
  target <- function(name) {
    data <- expand.grid(trial = 1:4, f = c("u", "v", "w"), subject = sprintf("s%02d", 1:16),
                        stringsAsFactors = FALSE)
    s <- match(data$subject, unique(data$subject))
    data$cond <- c("a", "b")[s %% 2L + 1L]
    withr_seed(1, data$rt <- stats::rnorm(16)[s] + stats::rnorm(nrow(data)))
    names(data)[2L] <- name
    declared <- declaration(
      units = list(declare_unit("subject", "subject", role = "participant")),
      observation = declare_observation(key = c("subject", name, "trial")),
      variables = list(rt = declare_variable("outcome", measurement = "continuous"),
                       cond = declare_variable("assigned")),
      estimands = list(declare_estimand("focal", "cond", kind = "total_effect"))
    )
    plan <- walk_plan(data, paste0("rt ~ cond + `", name, "` + (1 | subject)"), declared)
    setting <- walk_setting(plan, data, declared)
    # The slope of the factor becomes the random intercept of subject by the
    # factor, which a later rung drops.
    dropping_rung(setting, 0L, list(list(factor = "subject", variables = name)))
  }
  expected <- target("f")
  expect_type(expected, "integer")
  for (name in c("my f", "if", accented)) {
    expect_identical(target(name), expected)
  }
  slope <- function(name) list(list(factor = "subject", variables = list(name)))
  intercept <- function(name) list(factor = paste0("subject:`", name, "`"), variables = character(0))
  expect_true(component_protected(intercept("my f"), slope("my f")))
  expect_false(component_protected(intercept("my f"), slope("my g")))
  # Names that differ only in their Unicode form are one name.
  expect_true(component_protected(intercept(combining), slope(accented)))
  expect_true(component_protected(list(factor = "subject", variables = combining), slope(accented)))
})

test_that("a zero-variance unprotected slope sends the localised walk to the rung that drops it", {
  skip_if_not_installed("lme4")
  data <- walk_data(seed = 5, slope_sd = 0)
  plan <- walk_plan(data, "rt ~ cond + x + (1 | subject) + (1 | item)")
  setting <- walk_setting(plan, data, walk_declaration())
  # The components of the slope of x by item, unprotected, are dropped by
  # the first rung whose step removes the term '0 + x | item'.
  target <- dropping_rung(setting, 0L, list(list(factor = "item", variables = "x")))
  step <- plan$design$rungs[[target + 1L]]$step
  expect_identical(step$kind, "drop_terms")
  expect_identical(step$factor, "item")
  expect_null(dropping_rung(setting, length(plan$design$rungs) - 1L,
                            list(list(factor = "item", variables = "x"))))
  expect_true(component_protected(list(factor = "subject", variables = "cond"),
                                  plan$design$protected))
  expect_false(component_protected(list(factor = "item", variables = "x"),
                                   plan$design$protected))
  # The localised walk follows an unprotected direction to that rung, and
  # accepts the rung when the direction involves a protected component.
  unprotected <- list(protected = FALSE,
                      components = list(list(factor = "item", variables = "x")))
  triage <- function(k) {
    list(rung = k, converged = TRUE,
         directions = if (k == 0L) list(unprotected) else list())
  }
  expect_identical(walk_localised(setting, triage)[c("visited", "selected")],
                   list(visited = c(0L, target), selected = target))
  unprotected$protected <- TRUE
  expect_identical(walk_localised(setting, triage)$selected, 0L)
  expect_true(component_protected(list(factor = "subject:f", variables = character(0)),
                                  list(list(factor = "subject", variables = list("f")))))
})

test_that("the rules decide as Q3 states on given triage results", {
  fake <- function(converged, objectives, parameters, directions = list()) {
    function(k) {
      list(rung = k, converged = converged[k + 1L],
           objective = list(best = objectives[k + 1L]), parameters = parameters[k + 1L],
           directions = directions[[as.character(k)]])
    }
  }
  setting <- list(rungs = vector("list", 3L))
  # Localised back-off: past rungs that have not converged, and to the
  # terminal state when the protected rung has not.
  expect_identical(walk_localised(setting, fake(c(FALSE, TRUE, TRUE), 1:3, 3:1))[c("visited", "selected")],
                   list(visited = 0:1, selected = 1L))
  expect_null(walk_localised(setting, fake(c(FALSE, FALSE, FALSE), 1:3, 3:1))$selected)
  # A null space that involves a protected component is accepted.
  named <- list(`0` = list(list(protected = TRUE, components = list())))
  expect_identical(walk_localised(setting, fake(c(TRUE, TRUE, TRUE), 1:3, 3:1, named))$selected, 0L)
  # Protected LRT: rung 0 is kept when it fits better than rung 1 at p < 0.2.
  expect_identical(walk_lrt(setting, fake(c(TRUE, TRUE, TRUE), c(100, 110, 111), c(6, 4, 3)), 0.2)$selected, 0L)
  expect_identical(walk_lrt(setting, fake(c(TRUE, TRUE, TRUE), c(100, 100.1, 100.2), c(6, 4, 3)), 0.2)$selected, 2L)
  # The two rungs differ in two parameters. The statistic 2.5 has p = 0.29
  # with two degrees of freedom and would have p = 0.11 with one.
  expect_identical(walk_lrt(setting, fake(c(TRUE, TRUE, TRUE), c(100, 102.5, 102.6), c(6, 4, 3)), 0.2)$selected, 2L)
  # A rung that has not converged is passed over: rung 0 is compared with rung 2.
  lrt <- walk_lrt(setting, fake(c(TRUE, FALSE, TRUE), c(100, 0, 120), c(6, 4, 3)), 0.2)
  expect_identical(lrt[c("visited", "selected")], list(visited = 0:2, selected = 0L))
  expect_null(walk_lrt(setting, fake(c(FALSE, FALSE, FALSE), 1:3, 3:1), 0.2)$selected)
  # No reduction: rung 0 or the terminal state.
  expect_identical(walk_none(fake(c(TRUE, FALSE, FALSE), 1:3, 3:1))$selected, 0L)
  expect_null(walk_none(fake(c(FALSE, TRUE, TRUE), 1:3, 3:1))$selected)
})

test_that("the objective of a rung is lme4's REML criterion of the same model", {
  skip_if_not_installed("lme4")
  data <- walk_data(seed = 7)
  data$rt <- exp(data$rt / 4)
  data$o <- (seq_len(nrow(data)) %% 3) / 10
  data$w <- 1 + (seq_len(nrow(data)) %% 4) / 2
  formula <- "log(rt) ~ cond + x + offset(o) + (1 | subject) + (1 | item)"
  plan <- walk_plan(data, formula, weights = "w")
  setting <- walk_setting(plan, data, walk_declaration())
  fit <- triage_rung(setting, 0L, plan_lme4_binding(plan))
  expect_true(fit$converged)
  # The ceiling with treatment coding, which lmer() also uses for cond,
  # fitted by three optimisers, whose lowest REML criterion the suite's
  # best objective must equal: a frame that dropped the weights or the
  # offset, or misread the response, gives another criterion.
  direct <- vapply(c("nloptwrap", "bobyqa", "Nelder_Mead"), function(optimizer) {
    fit <- suppressWarnings(suppressMessages(lme4::lmer(
      log(rt) ~ cond + x + offset(o) + (1 + cond + x | subject) + (1 + cond + x | item),
      data = data, weights = w, REML = TRUE,
      control = lme4::lmerControl(optimizer = optimizer, calc.derivs = FALSE))))
    lme4::REMLcrit(fit)
  }, 0)
  expect_lt(abs(fit$objective$best - min(direct)), 1e-4)
})
