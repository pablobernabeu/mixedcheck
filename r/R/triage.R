# The convergence-triage core of M3b (02-decisions.md, Q3, and
# docs/spec/documents.md, Executing a plan in R): for a Gaussian plan and an
# lme4 binding, each rung is fitted by the binding's first optimiser, given
# an optimisation status from the gap to the best objective found by the
# suite's probe and, where the probe cannot certify the optimum, by a
# restart with the second optimiser, and examined for boundary directions
# with a scale-free rank criterion. plan_walk() then applies the plan's
# stopping rule. The functions are internal until M5 executes plans through
# a public interface.

# The settings of the triage. They are provisional, and study V3 settles
# them (02-decisions.md, Q9), after which they move to the registry with its
# next MINOR version.
# - objective_absolute, objective_relative: the tolerance of an objective,
#   max(1e-4, 1e-9 |f|), at or below which a gap is at the optimum, from the
#   H0 benchmark (evidence/H0, Objective-match tolerances).
# - near_optimum: the bound of the gap of near_optimum, 1e-2, the class
#   'near' of the same benchmark.
# - step: the step of the finite differences of the probe on the scale of
#   the covariance parameters theta, as lme4's own derivatives use.
# - max_probe_parameters: the largest number of covariance parameters for
#   which the probe computes derivatives. Above it, a fit is not_certified
#   and the second optimiser restarts it, as lme4 2.1-0 skips its own
#   derivative-based convergence checks from a threshold of 10
#   (check.conv.nparmax).
# - halvings: the number of times the probe halves its Newton step when the
#   step does not lower the objective.
# - rank_tolerance: the standard deviation, relative to the residual one and
#   with every column of Z divided by its largest absolute value, at or below
#   which a direction of a block has zero variance, as lme4's isSingular()
#   compares theta with 1e-4.
# - loading_tolerance: the share of a null space that a component of a block
#   must hold to count as loaded.
triage_settings <- list(
  objective_absolute = 1e-4,
  objective_relative = 1e-9,
  near_optimum = 1e-2,
  step = 1e-4,
  max_probe_parameters = 9L,
  halvings = 5L,
  rank_tolerance = 1e-4,
  loading_tolerance = 1e-2
)

# The optimisers of the lme4 binding, in order of use (documents.md,
# Execution bindings): lme4's default, nloptwrap with BOBYQA, and
# Nelder_Mead, a derivative-free method of another kind, as the restart.
# The settings are lme4's defaults, written out so that a later lme4 with
# other defaults runs the plan as it was bound.
lme4_optimisers <- list(
  list(name = "nloptwrap",
       settings = list(algorithm = "NLOPT_LN_BOBYQA", boundary_tol = "0.00001",
                       ftol_abs = "0.00000001", maxeval = 100000L, restart_edge = TRUE,
                       xtol_abs = "0.00000001")),
  list(name = "Nelder_Mead",
       settings = list(FtolAbs = "0.00001", FtolRel = "0.000000000000001",
                       XtolRel = "0.0000001", boundary_tol = "0.00001", maxfun = 10000L,
                       restart_edge = TRUE))
)

# --- Walking a plan ----------------------------------------------------------------

# Applies the stopping rule of a protected plan to the data with lme4 and
# returns the log of the walk: the rule, an entry for each rung fitted, in
# the order of the walk, the versions of lme4 bound and run, the index of
# the selected rung, counted from 0, or
# NULL, and the terminal state when the protected rung fails. With
# force = TRUE, every rung of the ladder is fitted in order, with the probe
# and the restart whatever the status, and the decisions of the rule are
# read from those fits, so that the cost of every step can be timed, and the
# walk also gives the rungs that each rule of the menu visits and selects.
plan_walk <- function(plan, data, declaration = NULL, force = FALSE) {
  plan <- validate_plan(plan)
  if (!identical(plan[["design"]][["ladder"]], "protected")) {
    stop("The plan's ladder is exploratory, so it has no stopping rule to apply.", call. = FALSE)
  }
  # The plan records its family (documents.md, The design section), which
  # the argument family can set against the declared measurement, so the
  # family is read from the plan and not inferred again.
  if (!identical(plan[["design"]][["family"]][["name"]], "gaussian")) {
    stop("Walking a plan is available for Gaussian models only until version 1.1.", call. = FALSE)
  }
  if (!is.null(plan[["design"]][["rungs"]][[1L]][["ir"]][["response"]][["trials"]])) {
    stop("lmer() fits no response with trials, so the plan cannot be walked.", call. = FALSE)
  }
  if (!package_installed("lme4")) {
    stop("Walking a plan needs the package lme4.", call. = FALSE)
  }
  binding <- plan_lme4_binding(plan)
  setting <- walk_setting(plan, data, declaration)
  fits <- list()
  triage <- function(k) {
    key <- as.character(k)
    if (is.null(fits[[key]])) {
      fits[[key]] <<- triage_rung(setting, k, binding, force)
    }
    fits[[key]]
  }
  if (force) {
    for (k in seq_along(plan$design$rungs) - 1L) {
      triage(k)
    }
  }
  decide <- function(rule) {
    switch(rule$id,
      localised_backoff = walk_localised(setting, triage),
      protected_lrt = walk_lrt(setting, triage, as.numeric(rule$parameters$alpha)),
      no_reduction = walk_none(triage)
    )
  }
  rule <- plan$design$rule
  decision <- decide(rule)
  walk <- list(
    rule = rule$id,
    # The version of lme4 that the plan was bound with and the one that ran
    # the walk, which may differ.
    engine = list(bound = binding$engine$version,
                  ran = utils::packageDescription("lme4")[["Version"]]),
    rungs = unname(fits[if (force) names(fits) else as.character(decision$visited)]),
    visited = decision$visited,
    selected = decision$selected,
    terminal = if (is.null(decision$selected)) plan$design$terminal$state,
    directions = decision$directions
  )
  if (force) {
    # Every rule of the menu, read from the same fits.
    walk$rules <- lapply(plan_rule_menu, function(r) decide(r)[c("visited", "selected")])
  }
  walk
}

# The localised back-off (02-decisions.md, Q3): a rung that has not
# converged gives way to the next rung. A converged rung is selected unless
# a random-effects block has a null space that loads only on unprotected
# components, when the walk moves to the next rung whose step drops one of
# them. Null spaces that involve protected components are named and
# accepted. When the protected rung has not converged, the walk ends in the
# terminal state.
walk_localised <- function(setting, triage) {
  last <- length(setting$rungs) - 1L
  k <- 0L
  visited <- integer(0)
  repeat {
    visited <- c(visited, k)
    fit <- triage(k)
    if (!fit$converged) {
      if (k == last) {
        return(list(visited = visited, selected = NULL))
      }
      k <- k + 1L
      next
    }
    unprotected <- list()
    for (direction in fit$directions) {
      if (!direction$protected) {
        unprotected <- c(unprotected, direction$components)
      }
    }
    target <- if (length(unprotected)) dropping_rung(setting, k, unprotected)
    if (is.null(target)) {
      return(list(visited = visited, selected = k, directions = fit$directions))
    }
    k <- target
  }
}

# Protected likelihood-ratio selection (02-decisions.md, Q3): from rung 0,
# each converged rung is compared with the next converged rung by the
# likelihood-ratio test of their REML criteria, with as many degrees of
# freedom as covariance parameters differ, and kept when p < alpha (Matuschek
# et al., 2017). Rungs that have not converged are passed over. The
# protected rung is selected when it is reached converged, and the terminal
# state follows when no rung converges.
walk_lrt <- function(setting, triage, alpha) {
  last <- length(setting$rungs) - 1L
  visited <- integer(0)
  current <- NULL
  for (k in 0:last) {
    visited <- c(visited, k)
    fit <- triage(k)
    if (!fit$converged) {
      next
    }
    if (!is.null(current)) {
      before <- triage(current)
      statistic <- max(fit$objective$best - before$objective$best, 0)
      df <- before$parameters - fit$parameters
      if (stats::pchisq(statistic, df, lower.tail = FALSE) < alpha) {
        return(list(visited = visited, selected = current, directions = before$directions))
      }
    }
    current <- k
  }
  list(visited = visited, selected = current,
       directions = if (!is.null(current)) triage(current)$directions)
}

# No reduction: rung 0 when it converges, and otherwise the terminal state.
walk_none <- function(triage) {
  fit <- triage(0L)
  list(visited = 0L, selected = if (fit$converged) 0L,
       directions = if (fit$converged) fit$directions)
}

# The first rung after rung k whose step is drop_terms and removes one of
# the components, each carried through the steps complex_intercepts between
# them, or NULL when there is none.
dropping_rung <- function(setting, k, components) {
  keys <- vapply(components, component_key, "")
  rungs <- setting$rungs
  for (j in seq_along(rungs)[seq_along(rungs) > k + 1L]) {
    before <- rung_components(rungs[[j - 1L]]$ir)
    after <- rung_components(rungs[[j]]$ir)
    removed <- setdiff(vapply(before, component_key, ""), vapply(after, component_key, ""))
    step <- rungs[[j]]$step
    if (identical(step$kind, "drop_terms")) {
      if (any(removed %in% keys)) {
        return(j - 1L)
      }
    } else if (identical(step$kind, "complex_intercepts")) {
      # The slope of a categorical variable f of the factor g becomes the
      # random intercept of g:f.
      for (c in before) {
        key <- component_key(c)
        if (key %in% removed && key %in% keys && length(c$variables) == 1L) {
          keys <- c(keys, component_key(complex_intercept(c$factor, c$variables)))
        }
      }
    }
  }
  NULL
}

# --- The setting of a walk ---------------------------------------------------------

# What every rung of a walk shares: the table, the declaration, the rule's
# protected set and, for each rung, its IR from the data with the plan's
# coding, its step and the frame that lme4 fits.
walk_setting <- function(plan, data, declaration) {
  if (!is.null(declaration)) {
    declaration <- validate_declaration(declaration)
  }
  table <- run_data(data, declaration)$table
  ceiling <- plan$ceiling$ir
  coding <- coding_input(plan_coding(plan))
  weights <- ceiling$weights$variable
  samples <- plan_sample_columns(plan)
  rungs <- lapply(plan$design$rungs, function(rung) {
    ir <- build_formula_ir(ir_formula(rung$ir), declaration, table, coding, weights, samples)
    plan_run_belongs(plan, declaration, ir, plan$design$family$name)
    list(ir = ir, step = rung$step)
  })
  list(table = table, rungs = rungs, protected = plan$design$protected)
}

# The frame of a rung for lme4, over the analysis sample, with the formula
# of the binding's encoding over its names: the response 'r', the columns of
# X as 'x1', 'x2' and so on, the column c of random term t as 'z<t>_<c>',
# divided by its largest absolute value in the analysis sample, the grouping
# variables as 'g1', 'g2' and so on, the offsets as 'o1', 'o2' and so on and
# the weights 'w'. Renaming the columns leaves the model unchanged and lets
# each term of lme4 be matched with its random term. Dividing the columns of
# the random terms leaves the REML criterion unchanged at the corresponding
# covariance parameters, and the optimisers then work on parameters that do
# not depend on the units of the predictors, so that neither the fits nor
# the rank criterion do.
rung_frame <- function(ir, table) {
  model <- design_model(ir, table)
  built <- design_build(ir, model, table)
  rows <- match(model$analysis, model$design)
  response <- design_response(ir, model, table, model$analysis)$response
  if (is.null(response) || !length(rows)) {
    stop("The response of the plan has no numeric values in the data.", call. = FALSE)
  }
  if (ir$response$transform == "log") {
    # The encoding writes log(), so the frame holds the response as it is.
    response <- table$values[[model$column(ir$response$variable)]][model$analysis]
  }
  frame <- data.frame(r = response)
  x_names <- paste0("x", seq_along(built$x_columns))
  for (j in seq_along(x_names)) {
    frame[[x_names[j]]] <- built$x[rows, j]
  }
  grouping <- unique(unlist(lapply(ir$random, function(term) unlist(term$grouping))))
  g_names <- paste0("g", seq_along(grouping))
  for (j in seq_along(grouping)) {
    # The levels as the plan counts them, so that strings that are equal
    # after NFC are one level.
    frame[[g_names[j]]] <- grouping_levels(table, grouping[j], model$analysis, model$column)$code
  }
  for (j in seq_along(ir$offsets)) {
    frame[[paste0("o", j)]] <- table$values[[model$column(ir$offsets[[j]]$variable)]][model$analysis]
  }
  if (!is.null(built$weights)) {
    frame$w <- built$weights[rows]
  }
  # One map of names for each kind of column, so that a predictor whose name
  # is also that of an offset or a grouping variable keeps both.
  maps <- list(
    column = stats::setNames(x_names, built$x_columns),
    grouping = stats::setNames(g_names, grouping),
    offset = stats::setNames(paste0("o", seq_along(ir$offsets)),
                             vapply(ir$offsets, function(o) o$variable, "")),
    response = stats::setNames("r", ir$response$variable %||% "r")
  )
  name <- function(n, kind = "column") {
    found <- maps[[kind]][n]
    if (is.na(found)) internal_error(sprintf("the column '%s' has no name in the frame.", n))
    unname(found)
  }
  random_names <- lapply(seq_along(ir$random), function(t) {
    vapply(seq_along(ir$random[[t]]$columns), function(c) {
      column <- ir$random[[t]]$columns[[c]]$name
      if (identical(column, "(Intercept)")) {
        return("(Intercept)")
      }
      values <- frame[[name(column)]]
      largest <- max(abs(values))
      z <- sprintf("z%d_%d", t, c)
      frame[[z]] <<- if (largest > 0) values / largest else values
      z
    }, "")
  })
  random_name <- function(t, column) {
    random_names[[t]][match(column, vapply(ir$random[[t]]$columns, function(c) c$name, ""))]
  }
  # The response of a plan with an event level is already the indicator of the
  # event, so the formula names it without the comparison. In a locale that
  # lacks a character of the level, the comparison would match no row, since R
  # writes the character as an escape when it parses the formula.
  written <- ir
  written$response$event_level <- NULL
  list(frame = frame, formula = lme4_encoding(written, name, random_name),
       weights = !is.null(built$weights), column_names = random_names,
       factors = vapply(ir$random, function(term) {
         paste(vapply(unlist(term$grouping), name, "", kind = "grouping"), collapse = ":")
       }, ""))
}

# --- Triage of one rung ------------------------------------------------------------

# Fits rung k with the binding's first optimiser and triages the fit: the
# objective of the engine's fit, the probe, the restart when the fit is
# not_certified (or always with force), the status and the boundary
# directions at the best point found.
triage_rung <- function(setting, k, binding, force = FALSE) {
  rung <- setting$rungs[[k + 1L]]
  started <- proc.time()[["elapsed"]]
  prepared <- rung_frame(rung$ir, setting$table)
  if (!is.null(binding$rungs) &&
      !identical(lme4_encoding(rung$ir), binding$rungs[[k + 1L]]$encoding)) {
    stop(sprintf("Rung %d of the data is not the rung that the lme4 binding encodes.", k),
         call. = FALSE)
  }
  messages <- character(0)
  collect <- function(expr) {
    withCallingHandlers(expr,
      warning = function(w) {
        messages <<- c(messages, conditionMessage(w))
        invokeRestart("muffleWarning")
      },
      message = function(m) {
        messages <<- c(messages, conditionMessage(m))
        invokeRestart("muffleMessage")
      })
  }
  objective <- tryCatch(collect(lme4_objective(prepared)), error = function(e) {
    messages <<- c(messages, conditionMessage(e))
    NULL
  })
  entry <- list(rung = k, status = "objective_unavailable", converged = FALSE, parameters = NA_integer_,
                objective = list(engine = NA_real_, best = NA_real_, restart = NA_real_),
                gap = NA_real_, certified = FALSE, directions = list(), messages = messages,
                seconds = list(setup = NA_real_, fit = NA_real_, probe = NA_real_,
                               restart = NA_real_))
  if (is.null(objective)) {
    entry$messages <- messages
    return(entry)
  }
  devfun <- objective$devfun
  lower <- objective$lower
  entry$parameters <- length(lower)
  entry$seconds$setup <- proc.time()[["elapsed"]] - started
  timed <- function(expr) {
    t <- proc.time()[["elapsed"]]
    value <- expr
    list(value = value, seconds = proc.time()[["elapsed"]] - t)
  }
  first <- timed(tryCatch(collect(lme4_optimise(devfun, binding$optimisers[[1L]], NULL)),
                          error = function(e) {
                            messages <<- c(messages, conditionMessage(e))
                            NULL
                          }))
  entry$seconds$fit <- first$seconds
  entry$messages <- messages
  fit <- first$value
  if (is.null(fit) || !is.finite(fit$value)) {
    return(entry)
  }
  points <- list(list(theta = fit$theta, value = fit$value))
  entry$objective$engine <- fit$value
  probe <- timed(collect(objective_probe(devfun, fit$theta, lower)))
  entry$seconds$probe <- probe$seconds
  points <- c(points, probe$value$points)
  entry$certified <- probe$value$certified
  restart <- NULL
  if (!entry$certified || force) {
    restarted <- timed(tryCatch(collect(lme4_optimise(devfun, binding$optimisers[[2L]], fit$theta)),
                                error = function(e) {
                                  messages <<- c(messages, conditionMessage(e))
                                  NULL
                                }))
    entry$seconds$restart <- restarted$seconds
    restart <- restarted$value
    if (!is.null(restart) && is.finite(restart$value)) {
      entry$objective$restart <- restart$value
      # A restart that force adds to a certified fit is timed and logged but
      # does not enter the best point, so that a forced walk decides as the
      # walk does.
      if (!entry$certified) {
        points <- c(points, list(list(theta = restart$theta, value = restart$value)))
      }
    }
  }
  entry$messages <- messages
  values <- vapply(points, function(p) p$value, 0)
  best <- points[[which.min(values)]]
  entry$objective$best <- best$value
  entry$gap <- fit$value - best$value
  tolerance <- objective_tolerance(best$value)
  entry$status <- if (!entry$certified) {
    "not_certified"
  } else if (entry$gap <= tolerance) {
    "at_optimum"
  } else if (entry$gap <= triage_settings$near_optimum) {
    "near_optimum"
  } else {
    "not_converged"
  }
  entry$converged <- switch(entry$status,
    at_optimum = TRUE,
    near_optimum = TRUE,
    not_certified = !is.null(restart) && is.finite(restart$value) &&
      abs(restart$value - fit$value) <= tolerance,
    FALSE
  )
  entry$theta <- best$theta
  if (entry$converged) {
    entry$directions <- boundary_directions(best$theta, objective$blocks, prepared, rung$ir,
                                            setting$protected)
  }
  entry
}

# The tolerance of an objective f: max(1e-4, 1e-9 |f|).
objective_tolerance <- function(value) {
  max(triage_settings$objective_absolute, triage_settings$objective_relative * abs(value))
}

# The REML deviance function of lme4 for a prepared rung, its lower bounds
# and, for each term of lme4 in the order of theta, the number of its
# columns and the random term of the IR that it is. lme4's checks of the
# numbers of observations and levels are turned off, since the plan has
# established that every rung is identified.
lme4_objective <- function(prepared) {
  control <- lme4::lmerControl(check.nobs.vs.rankZ = "ignore", check.nobs.vs.nlev = "ignore",
                               check.nobs.vs.nRE = "ignore", check.nlev.gtreq.5 = "ignore",
                               check.nlev.gtr.1 = "ignore", check.scaleX = "ignore",
                               check.conv.singular = "ignore")
  # lme4 writes into the environment of the formula, so it gets its own,
  # in which offset() and log() are found.
  formula <- stats::as.formula(prepared$formula, env = new.env(parent = asNamespace("stats")))
  frame <- prepared$frame
  # do.call() puts the weights into the call as values, so that lFormula()
  # finds them without evaluating a name.
  arguments <- list(formula, data = frame, REML = TRUE, control = control)
  if (prepared$weights) {
    arguments$weights <- frame$w
  }
  parsed <- do.call(lme4::lFormula, arguments)
  devfun <- do.call(lme4::mkLmerDevfun, parsed)
  cnms <- parsed$reTrms$cnms
  blocks <- lapply(seq_along(cnms), function(i) {
    list(columns = length(cnms[[i]]), names = cnms[[i]], factor = names(cnms)[i])
  })
  list(devfun = devfun, lower = environment(devfun)$lower, blocks = blocks)
}

# Runs one optimiser of the binding on the deviance function from start, or
# from lme4's start when start is NULL, and returns theta and the objective.
lme4_optimise <- function(devfun, optimiser, start) {
  settings <- optimiser$settings
  # Decimal strings become numbers, and other strings, such as the
  # algorithm of nloptwrap, stay as they are.
  number <- function(x) {
    if (is.character(x) && grepl("^-?[0-9.]+([eE][-+]?[0-9]+)?$", x)) as.numeric(x) else x
  }
  control <- lapply(settings[setdiff(names(settings), c("restart_edge", "boundary_tol"))], number)
  restart_edge <- if (is.null(settings$restart_edge)) TRUE else isTRUE(settings$restart_edge)
  boundary_tol <- if (is.null(settings$boundary_tol)) 1e-5 else number(settings$boundary_tol)
  opt <- lme4::optimizeLmer(devfun, optimizer = optimiser$name, restart_edge = restart_edge,
                            boundary.tol = boundary_tol, start = start, control = control,
                            calc.derivs = FALSE)
  theta <- as.numeric(opt$par)
  list(theta = theta, value = as.numeric(devfun(theta)))
}

# The suite's probe of a fit (02-decisions.md, Q3): forward differences of
# the objective at theta, which never cross the lower bounds, and a Newton
# step on the free parameters and the parameters at a bound whose
# derivative is negative, projected on the bounds and halved until it
# lowers the objective. A parameter is at its bound when it lies within one
# step of it. The fit is certified when every value is finite, those of the
# Newton steps included, and the Hessian of the parameters of the Newton
# step is positive definite. An evaluation that fails counts as a value that
# is not finite. The probe returns every point with a finite value. Above
# max_probe_parameters, no derivatives are computed and the fit is not
# certified.
objective_probe <- function(devfun, theta, lower) {
  q <- length(theta)
  if (q > triage_settings$max_probe_parameters) {
    return(list(certified = FALSE, points = list()))
  }
  h <- triage_settings$step
  points <- list()
  evaluate <- function(at) {
    value <- tryCatch(as.numeric(devfun(at)), error = function(e) {
      warning(conditionMessage(e), call. = FALSE)
      Inf
    })
    points[[length(points) + 1L]] <<- list(theta = at, value = value)
    value
  }
  shifted <- function(i, j = NULL, by = h) {
    at <- theta
    at[i] <- at[i] + by
    if (!is.null(j)) at[j] <- at[j] + h
    at
  }
  f0 <- evaluate(theta)
  f1 <- vapply(seq_len(q), function(i) evaluate(shifted(i)), 0)
  f2 <- vapply(seq_len(q), function(i) evaluate(shifted(i, by = 2 * h)), 0)
  hessian <- diag((f2 - 2 * f1 + f0) / h^2, q)
  for (i in seq_len(q)) {
    for (j in seq_len(i - 1L)) {
      hessian[i, j] <- hessian[j, i] <- (evaluate(shifted(i, j)) - f1[i] - f1[j] + f0) / h^2
    }
  }
  gradient <- (f1 - f0) / h
  values <- vapply(points, function(p) p$value, 0)
  if (!all(is.finite(values))) {
    return(list(certified = FALSE, points = points[is.finite(values)]))
  }
  bound <- theta - lower < h
  active <- which(!bound | gradient < 0)
  if (!length(active)) {
    return(list(certified = TRUE, points = points))
  }
  inner <- hessian[active, active, drop = FALSE]
  if (min(eigen(inner, symmetric = TRUE, only.values = TRUE)$values) <= 0) {
    return(list(certified = FALSE, points = points))
  }
  # solve() refuses a Hessian that is singular to machine precision.
  step <- tryCatch(-solve(inner, gradient[active]), error = function(e) NULL)
  if (is.null(step)) {
    return(list(certified = FALSE, points = points))
  }
  for (halving in 0:triage_settings$halvings) {
    at <- theta
    at[active] <- at[active] + step / 2^halving
    at <- pmax(at, lower)
    if (is.finite(value <- evaluate(at)) && value < f0) {
      break
    }
  }
  finite <- is.finite(vapply(points, function(p) p$value, 0))
  list(certified = all(finite), points = points[finite])
}

# --- Boundary directions -------------------------------------------------------------

# The boundary directions of a fit (02-decisions.md, Q3): for each block of
# random effects, the relative covariance Lambda Lambda' of lme4, whose
# columns rung_frame() has divided by their largest absolute values, so
# that the criterion depends neither on the units of the predictors nor, as
# a covariance relative to the residual variance, on those of the response,
# and the space of its eigenvalues at or below the square of
# rank_tolerance. Each direction names the components of the block, by
# grouping factor and variables, whose share of the null space, the sum of
# the diagonal elements of its projector over their columns, exceeds
# loading_tolerance, and whether one of them is protected.
boundary_directions <- function(theta, blocks, prepared, ir, protected) {
  found <- list()
  offset <- 0L
  for (block in blocks) {
    m <- block$columns
    count <- m * (m + 1L) / 2L
    lambda <- matrix(0, m, m)
    lambda[lower.tri(lambda, diag = TRUE)] <- theta[offset + seq_len(count)]
    offset <- offset + count
    term <- block_term(block, prepared, ir)
    relative <- tcrossprod(lambda)
    decomposition <- eigen(relative, symmetric = TRUE)
    null <- decomposition$values <= triage_settings$rank_tolerance^2
    if (!any(null)) {
      next
    }
    vectors <- decomposition$vectors[, null, drop = FALSE]
    share <- rowSums(vectors^2)
    random <- ir$random[[term]]
    columns <- vapply(random$columns, function(c) as.integer(c$term), 0L) + 1L
    components <- list()
    loadings <- numeric(0)
    for (t in unique(columns)) {
      load <- sum(share[columns == t])
      if (load > triage_settings$loading_tolerance) {
        variables <- vapply(random$terms[[t]]$variables, function(v) v$variable, "")
        components[[length(components) + 1L]] <- list(factor = random$factor,
                                                      variables = variables)
        loadings <- c(loadings, load)
      }
    }
    found[[length(found) + 1L]] <- list(
      factor = random$factor, term = random$name, dimension = sum(null),
      eigenvalues = decomposition$values[null], components = components, loadings = loadings,
      protected = any(vapply(components, component_protected, NA, protected = protected))
    )
  }
  found
}

# The random term of the IR that a term of lme4 is: the term whose grouping
# variables and columns, renamed for the frame, are lme4's.
block_term <- function(block, prepared, ir) {
  for (t in seq_along(ir$random)) {
    if (identical(prepared$factors[t], block$factor) &&
        identical(prepared$column_names[[t]], block$names)) {
      return(t)
    }
  }
  internal_error(sprintf("no random term of the IR is the term '%s' of lme4.", block$factor))
}

# --- Components ----------------------------------------------------------------------

# The components of the random part of an IR: for each column of each
# random term, its grouping factor and the variables of its term, once.
rung_components <- function(ir) {
  found <- list()
  keys <- character(0)
  for (random in ir$random) {
    for (c in random$columns) {
      variables <- vapply(random$terms[[c$term + 1L]]$variables, function(v) v$variable, "")
      component <- list(factor = random$factor, variables = variables)
      key <- component_key(component)
      if (!key %in% keys) {
        keys <- c(keys, key)
        found[[length(found) + 1L]] <- component
      }
    }
  }
  found
}

# A key of a component that depends neither on the order of its variables
# nor on the Unicode form of the names.
component_key <- function(component) {
  variables <- comparison_form(as.character(unlist(component$variables)))
  paste(comparison_form(component$factor),
        paste(sort(variables, method = "radix"), collapse = "\001"), sep = "\002")
}

# The random intercept of g:f, which replaces the slope of a categorical
# variable f of the factor g in a step complex_intercepts, with the factor
# written as in the IR.
complex_intercept <- function(factor, variable) {
  list(factor = paste0(factor, ":", formula_variable_text(variable)), variables = character(0))
}

# Whether a component is protected: a protected component has its factor
# and set of variables, or it is the random intercept of g:f that replaced
# the protected slope of f of the factor g (documents.md, E7306).
component_protected <- function(component, protected) {
  key <- component_key(component)
  for (p in protected) {
    variables <- as.character(unlist(p$variables))
    keys <- component_key(p)
    if (length(variables) == 1L) {
      keys <- c(keys, component_key(complex_intercept(p$factor, variables)))
    }
    if (key %in% keys) {
      return(TRUE)
    }
  }
  FALSE
}

# --- The binding ------------------------------------------------------------------------

# The lme4 binding of a plan, with its optimisers. A binding written before
# M3b settled the settings, as by version 0.1.1, has empty settings, which
# run with lme4's defaults.
plan_lme4_binding <- function(plan) {
  for (entry in plan$bindings) {
    if (identical(entry$binding$engine$name, "lme4") && identical(entry$binding$language, "R")) {
      if (length(entry$binding$optimisers) < 2L) {
        stop("The lme4 binding of the plan names no second optimiser for the restart.",
             call. = FALSE)
      }
      return(entry$binding)
    }
  }
  stop("The plan has no lme4 binding. Build it with design_plan() where lme4 is installed.",
       call. = FALSE)
}
