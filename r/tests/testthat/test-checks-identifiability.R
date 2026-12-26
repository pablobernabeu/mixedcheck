# The identifiability checks, in the parts that the audit corpus cannot
# reach: the Gram matrix against its definition on dense matrices, at
# extreme magnitudes, with weights that differ by many orders of magnitude
# and in chunks of levels, the proximity band of rank_tolerance and the
# bounds on rounding errors that make a value near it, with fixed-effects
# columns far from orthogonal and on confounded designs that stay clear,
# predictors far from 0 beside their centred versions, a level of many rows
# beside a level of one row, the limits of max_z_columns and max_parameters,
# the budget against the literal sequential rule, the rank of each level and
# the smallest eigenvalue of 1e5 rows against the value of the Python package.

identifiability_key <- paste(sprintf("%02x", 0:31), collapse = "")

identifiability_finding <- function(data, formula, check, ...) {
  results <- audit(data, formula, ..., privacy = "internal", key = identifiability_key)
  Filter(function(finding) finding$check == check, results$document$findings)[[1L]]
}

# The Gram matrix of identifiability.gram_rank by its definition, with P, D,
# Z, whose columns in a term of several columns are made orthonormal by a QR
# decomposition, the bases A_k and their parts A_kL in the levels as dense
# matrices, and its rank and smallest eigenvalue as the entry decides them.
gram_by_definition <- function(data, formula, weights = NULL, gaussian = TRUE) {
  ir <- formula_ir(formula, data = data, weights = weights)
  m <- design_matrices(ir, data)
  z <- as.matrix(m$z)
  x <- m$x[, !colnames(m$x) %in% m$x_dropped, drop = FALSE]
  n <- nrow(z)
  p <- diag(n) - x %*% solve(crossprod(x), t(x))
  d <- if (is.null(weights)) diag(n) else diag(1 / m$weights)
  for (t in seq_along(ir$random)) {
    q <- length(ir$random[[t]]$columns)
    positions <- which(m$z_columns$term == t)
    if (q > 1L) {
      values <- vapply(seq_len(q), function(c) {
        rowSums(z[, positions[seq(c, length(positions), by = q)], drop = FALSE])
      }, numeric(n))
      turn <- solve(qr.R(qr(values)))
      for (start in seq(1L, length(positions), by = q)) {
        level <- positions[seq(start, length.out = q)]
        z[, level] <- z[, level] %*% turn
      }
    }
  }
  w <- if (gaussian) t(z) %*% p %*% z else crossprod(z)
  w0 <- crossprod(z)
  trace <- function(a) sum(diag(a))
  parts <- list()
  for (t in seq_along(ir$random)) {
    q <- length(ir$random[[t]]$columns)
    positions <- which(m$z_columns$term == t)
    columns <- lapply(seq_len(q), function(c) positions[seq(c, length(positions), by = q)])
    for (j in seq_len(q)) {
      for (k in j:q) {
        parts[[length(parts) + 1L]] <- lapply(seq_along(columns[[j]]), function(level) {
          a <- matrix(0, ncol(z), ncol(z))
          a[columns[[j]][level], columns[[k]][level]] <- 1
          a[columns[[k]][level], columns[[j]][level]] <- 1
          a
        })
      }
    }
  }
  bases <- lapply(parts, function(levels) Reduce(`+`, levels))
  gram <- outer(seq_along(bases), seq_along(bases), Vectorize(function(k, l) {
    trace(bases[[k]] %*% w %*% bases[[l]] %*% w)
  }))
  vanishing <- vapply(seq_along(parts), function(k) {
    projected <- vapply(parts[[k]], function(a) trace(a %*% w %*% a %*% w), 0)
    shares <- vapply(parts[[k]], function(a) {
      own <- which(colSums(a != 0) > 0)
      if (all(diag(w0)[own] > 0)) min(diag(w)[own] / diag(w0)[own]) else NA_real_
    }, 0)
    shares <- shares[!is.na(shares)]
    !length(shares) || max(shares) <= 1e-10 ||
      gram[k, k] <= 1e-10 * sum(projected)
  }, NA)
  if (gaussian) {
    cross <- vapply(bases, function(a) trace(a %*% t(z) %*% p %*% d %*% p %*% z), 0)
    gram <- rbind(cbind(gram, cross), c(cross, trace(p %*% d %*% p %*% d)))
    vanishing <- c(vanishing, ncol(x) == n)
  }
  others <- which(!vanishing)
  scaled <- gram[others, others] / sqrt(outer(diag(gram)[others], diag(gram)[others]))
  values <- eigen(scaled, symmetric = TRUE, only.values = TRUE)$values
  list(rank = nrow(gram) - sum(vanishing) - sum(values <= 1e-10), smallest = min(values),
       vanishing = sum(vanishing))
}

# On CRAN, this comparison of six designs in three settings is skipped, and
# the test of weights that differ by many orders of magnitude compares the
# check with its definition. CI runs every test.
test_that("identifiability.gram_rank agrees with the Gram matrix of its definition", {
  skip_on_cran()
  local_seed(7)
  formulas <- c("y ~ x + (1 + x | g)", "y ~ x + cond + (1 | g) + (0 + z | h)",
                "y ~ 1 + (1 + x + z | g) + (1 | h)", "y ~ x + (1 | g) + (1 | g:h)",
                "y ~ cond + (1 + cond | g)", "y ~ g + (1 + x | g)")
  for (i in seq_along(formulas)) {
    n <- 24L
    data <- data.frame(y = rnorm(n), x = round(rnorm(n), 1), z = round(runif(n), 1),
                       cond = sample(c("A", "B", "C"), n, TRUE),
                       g = sample(sprintf("g%d", 1:4), n, TRUE),
                       h = sample(sprintf("h%d", 1:3), n, TRUE),
                       w = sample(c(0.5, 1, 2, 4), n, TRUE))
    for (setting in list(list(), list(weights = "w"), list(family = "poisson"))) {
      found <- do.call(identifiability_finding, c(list(data, formulas[i],
                                                       "identifiability.gram_rank"), setting))
      expected <- gram_by_definition(data, formulas[i], setting$weights,
                                     gaussian = is.null(setting$family))
      label <- paste(formulas[i], names(setting))
      expect_identical(found$statistics$rank$value, as.double(expected$rank), label = label)
      expect_length(found$statistics$vanishing_parameters$value, expected$vanishing)
      expect_equal(found$statistics$smallest_eigenvalue$value, expected$smallest,
                   tolerance = 1e-9, label = label)
    }
  }
})

test_that("identifiability.gram_rank is near_threshold for values in the band of rank_tolerance", {
  # Two slopes whose columns differ by eps make the smallest eigenvalue of C
  # of the order of eps^2.
  x <- c(1, 2, 3, 4, 1, 2, 3, 4, 1, 2, 3, 4)
  noise <- c(1, -1, 1, -1, -1, 1, -1, 1, 1, 1, -1, -1)
  slopes <- function(eps) {
    data <- data.frame(y = 1:12, x = x, x2 = x + eps * noise, g = rep(c("a", "b", "c"), each = 4L))
    identifiability_finding(data, "y ~ 1 + (0 + x | g) + (0 + x2 | g)",
                            "identifiability.gram_rank", family = "poisson")
  }
  found <- slopes(3e-5)
  expect_identical(found$status$threshold_proximity$value, "near_threshold")
  expect_identical(found$statistics$verdict$value, "necessary_condition_met")
  found <- slopes(1e-5)
  expect_identical(found$status$threshold_proximity$value, "near_threshold")
  expect_identical(found$statistics$verdict$value, "not_identified")
  found <- slopes(1e-3)
  expect_identical(found$status$threshold_proximity$value, "clear")
  found <- slopes(1e-6)
  expect_identical(found$status$threshold_proximity$value, "clear")
  expect_identical(found$statistics$confounded_parameters$value,
                   list("0 + x | g: var(x)", "0 + x2 | g: var(x2)"))
})

test_that("identifiability.gram_rank is near_threshold for a largest level ratio in the band", {
  # The fixed part g * x holds x and the intercept in every level, so that the
  # column of x2 = x + eps * noise in a level loses its mean and keeps
  # eps * noise, orthogonal to X, and its level ratio is
  # 4 eps^2 / (5 + 4 eps^2) in each level.
  x <- rep(1:4, 3L)
  noise <- rep(c(1, -1, -1, 1), 3L)
  slope <- function(eps) {
    data <- data.frame(y = 1:12, x = x, x2 = x + eps * noise, g = rep(c("a", "b", "c"), each = 4L))
    identifiability_finding(data, "y ~ g * x + (0 + x2 | g)", "identifiability.gram_rank")
  }
  found <- slope(5e-6)
  expect_identical(found$status$threshold_proximity$value, "near_threshold")
  expect_identical(found$statistics$vanishing_parameters$value, list("0 + x2 | g: var(x2)"))
  found <- slope(2e-5)
  expect_identical(found$status$threshold_proximity$value, "near_threshold")
  expect_identical(found$statistics$verdict$value, "identified")
  found <- slope(1e-4)
  expect_identical(found$status$threshold_proximity$value, "clear")
  expect_identical(found$statistics$verdict$value, "identified")
  found <- slope(1e-6)
  expect_identical(found$status$threshold_proximity$value, "clear")
  expect_identical(found$statistics$verdict$value, "not_identified")
})

# Eight schools with some rows in each year, the year less 2016, a copy of
# the school, and an indicator of half of the schools.
school_years <- function(years, rows = 1L) {
  data <- expand.grid(row = seq_len(rows), year = as.double(years), s = 0:7)
  data$school <- paste0("s", data$s)
  data$copy <- paste0("c", data$s)
  data$centred <- data$year - 2016
  data$urban <- as.integer(data$s %in% c(0, 3, 4, 6))
  data$w <- rep_len(c(1, 2, 4), nrow(data))
  data$y <- rep_len(c(1, 4, 2, 5, 3), nrow(data))
  data$passed <- rep_len(c(0L, 1L, 1L, 0L, 1L), nrow(data))
  data[c("school", "year", "centred", "copy", "urban", "w", "y", "passed")]
}

test_that("identifiability.gram_rank is the same for a calendar year and the centred year", {
  # The year lies about 600 standard deviations from 0. Each formula has the
  # same fixed-effects and random-effects spaces with either variable.
  data <- school_years(2012:2021)
  settings <- list(
    list("y ~ {0} + (1 + {0} | school)"),
    list("y ~ {0} + (1 + {0} | school)", weights = "w"),
    list("passed ~ {0} + (1 + {0} | school)", family = "binomial"),
    list("y ~ school + {0} + (0 + {0} | school)"),
    list("y ~ school + {0} + (1 + {0} | school)"),
    list("y ~ school * {0} + (1 + {0} | school)"),
    list("y ~ {0} + (1 + {0} | school) + (1 | copy)"),
    list("y ~ {0} + (1 + {0} | school) + (1 + {0} | copy)")
  )
  for (setting in settings) {
    found <- lapply(c(year = "year", centred = "centred"), function(name) {
      formula <- gsub("{0}", name, setting[[1L]], fixed = TRUE)
      do.call(identifiability_finding,
              c(list(data, formula, "identifiability.gram_rank"), setting[-1L]))$statistics
    })
    label <- paste(setting[[1L]], names(setting)[-1L])
    expect_identical(found$year$rank$value, found$centred$rank$value, label = label)
    expect_identical(found$year$verdict$value, found$centred$verdict$value, label = label)
    expect_lte(abs(found$year$smallest_eigenvalue$value -
                     found$centred$smallest_eigenvalue$value), 1e-9, label = label)
    for (name in c("vanishing_parameters", "confounded_parameters")) {
      expect_identical(as.character(unlist(found$year[[name]]$value)),
                       gsub("centred", "year", as.character(unlist(found$centred[[name]]$value))),
                       label = label)
    }
  }
})

test_that("identifiability.gram_rank identifies the slope of a calendar year", {
  data <- school_years(2012:2021)
  parameters <- c("y ~ year + (1 + year | school)" = 4,
                  "y ~ school + year + (0 + year | school)" = 2)
  for (formula in names(parameters)) {
    found <- identifiability_finding(data, formula, "identifiability.gram_rank")
    expect_identical(found$statistics$rank$value, parameters[[formula]])
    expect_identical(found$statistics$parameters$value, parameters[[formula]])
    expect_identical(found$statistics$verdict$value, "identified")
    expect_identical(found$status$threshold_proximity$value, "clear")
  }
})

test_that("identifiability.gram_rank keeps confounded parameters confounded with a calendar year", {
  block <- paste0("1 + year | school: ",
                  c("var((Intercept))", "cov((Intercept), year)", "var(year)"))
  copy <- sub("school", "copy", block)
  years <- 2012:2021
  expect_unidentified <- function(data, formula, rank, vanishing, confounded) {
    found <- identifiability_finding(data, formula, "identifiability.gram_rank")$statistics
    expect_identical(found$verdict$value, "not_identified", label = formula)
    expect_identical(found$rank$value, rank, label = formula)
    expect_identical(as.character(unlist(found$vanishing_parameters$value)), vanishing,
                     label = formula)
    expect_identical(as.character(unlist(found$confounded_parameters$value)), confounded,
                     label = formula)
  }
  none <- character()
  # Two rows of two years give each school as many effects as rows.
  expect_unidentified(school_years(2016:2017), "y ~ 1 + (1 + year | school)", 3, none,
                      c(block, "residual"))
  expect_unidentified(school_years(2016:2017), "y ~ school + (0 + year | school)", 1, none,
                      c("0 + year | school: var(year)", "residual"))
  # One row for each level.
  expect_unidentified(school_years(2016), "y ~ 1 + (1 | school)", 1, none,
                      c("1 | school: var((Intercept))", "residual"))
  # Two factors with the same levels.
  expect_unidentified(school_years(years), "y ~ year + (1 + year | school) + (1 | copy)", 4, none,
                      c(block[1L], "1 | copy: var((Intercept))"))
  expect_unidentified(school_years(years), "y ~ year + (1 + year | school) + (1 + year | copy)", 4,
                      none, c(block, copy))
  # A binary predictor that is constant within the levels.
  expect_unidentified(school_years(years), "y ~ urban + (1 + urban | school)", 3, none,
                      paste0("1 + urban | school: ", c("cov((Intercept), urban)", "var(urban)")))
  # Fixed effects that absorb the slope as well.
  expect_unidentified(school_years(years), "y ~ school * year + (1 + year | school)", 1, block, none)
  expect_unidentified(school_years(years), "y ~ school + year + (1 + year | school)", 2,
                      block[1:2], none)
})

test_that("a plan keeps the slope of a calendar year", {
  plan <- design_plan(school_years(2012:2021, rows = 2L), "y ~ year + (1 | school)")
  names <- vapply(plan$design$rungs[[1L]]$ir$random, function(term) term$name, "")
  expect_identical(names, "1 + year | school")
})

test_that("the plan of two factors with one row per cell is not called confounded", {
  data <- expand.grid(b = c("C", "D"), a = c("A", "B"), subject = sprintf("p%02d", 0:11),
                      stringsAsFactors = FALSE)
  data$y <- rep_len(c(1, 4, 2, 5, 3), nrow(data))
  plan <- design_plan(data, "y ~ a * b + (1 | subject)")
  names <- vapply(plan$design$rungs[[1L]]$ir$random, function(term) term$name, "")
  expect_identical(names, "1 + a + b | subject")
  formula <- "y ~ a * b + (1 + a + b | subject)"
  rank <- identifiability_finding(data, formula, "identifiability.gram_rank")
  expect_identical(rank$statistics$verdict$value, "identified")
  check <- "identifiability.residual_confounding"
  found <- identifiability_finding(data, formula, check)
  expect_identical(found$status$finding$value, "consistent")
  expect_identical(found$message$id, "shared_effects")
  # Uncorrelated terms of the same columns share effects among the cells too,
  # whereas the slope of the interaction gives each cell one of its own.
  frozen <- list(contrast = "treatment", frozen = TRUE)
  found <- identifiability_finding(data, "y ~ a * b + (1 + a + b || subject)", check,
                                   coding = list(a = frozen, b = frozen))
  expect_identical(found$message$id, "shared_effects")
  expect_identical(found$statistics$patterns$value, "dependent")
  found <- identifiability_finding(data, "y ~ a * b + (1 + a * b | subject)", check)
  expect_identical(found$message$id, "confounded")
})

test_that("single rows are judged by the cells that one level holds", {
  check <- "identifiability.residual_confounding"
  # Each subject sees one half of a 2 x 2 x 2 design, whose eight cells are
  # dependent, but not the four of any subject.
  data <- expand.grid(c = c("m", "n"), b = c("C", "D"), a = c("A", "B"),
                      subject = sprintf("p%02d", 0:11), stringsAsFactors = FALSE)
  odd <- (data$a == "B") + (data$b == "D") + (data$c == "n") + match(data$subject, unique(data$subject))
  data <- data[odd %% 2 == 1, ]
  data$y <- rep_len(c(1, 4, 2, 5, 3), nrow(data))
  data$z <- rep_len(c(0, 1, 1, 0, 1), nrow(data))
  formula <- "y ~ a + b + c + (1 + a + b + c | subject)"
  found <- identifiability_finding(data, formula, check)
  expect_identical(found$statistics$patterns$value, "independent")
  expect_identical(found$message$id, "confounded")
  rank <- identifiability_finding(data, formula, "identifiability.gram_rank")
  expect_identical(rank$statistics$verdict$value, "not_identified")
  found <- identifiability_finding(data, "z ~ a + b + c + (1 + a + b + c | subject)", check,
                                   family = "binomial")
  expect_identical(found$message$id, "bernoulli")
  # One subject who sees every cell separates the slopes from the residual.
  whole <- expand.grid(c = c("m", "n"), b = c("C", "D"), a = c("A", "B"), subject = "p99",
                       stringsAsFactors = FALSE)
  whole$y <- whole$z <- 1
  found <- identifiability_finding(rbind(data, whole), formula, check)
  expect_identical(found$message$id, "shared_effects")
  # Two groups of subjects, each with one row for each condition.
  data <- expand.grid(cond = c("x", "z"), subject = sprintf("p%02d", 0:11),
                      stringsAsFactors = FALSE)
  data$group <- ifelse(match(data$subject, unique(data$subject)) %% 2 == 0, "con", "pat")
  data$y <- rep_len(c(1, 4, 2, 5, 3), nrow(data))
  found <- identifiability_finding(data, "y ~ group * cond + (1 + group + cond | subject)", check)
  expect_identical(found$message$id, "confounded")
  # Three conditions in pairs: no two levels hold the same cells, and the
  # slope of a condition that only some rows have leaves the others at 0.
  data <- data.frame(subject = rep(sprintf("p%02d", 1:12), each = 2),
                     cond = c("a", "b", "b", "c", "a", "c"))
  data$y <- rep_len(c(1, 4, 2, 5, 3), nrow(data))
  found <- identifiability_finding(data, "y ~ cond + (1 + cond | subject)", check)
  expect_identical(found$statistics$patterns$value, "independent")
})

test_that("the equations on the cells give one answer in pieces of any size", {
  # The cells of two factors of two levels without their interaction, and of
  # three, as rows of an intercept and one indicator for each factor.
  two <- as.matrix(expand.grid(1, a = 0:1, b = 0:1))
  three <- as.matrix(expand.grid(1, a = 0:1, b = 0:1, c = 0:1))
  odd <- rowSums(three) %% 2 == 1
  halves <- list(three[odd, ], three[!odd, ])
  # A factorial survey: 60 respondents who each rate eight of the 4,096
  # combinations of six attributes of four values.
  survey <- lapply(0:59, function(respondent) {
    chosen <- ((respondent * 8 + 0:7) * 2654435761) %% 2^32 %/% 2^20
    values <- lapply(0:5, function(i) outer(chosen %/% 4^i %% 4, 1:3, `==`) + 0)
    do.call(cbind, c(list(rep(1, 8L)), values))
  })
  designs <- list(
    list(halves, "yes"),
    list(c(halves, list(three)), "no"),
    list(list(two[c(1L, 4L), ], two[2:3, ]), "yes"),
    # No matrix serves all six pairs of cells, although each level holds cells
    # that share no random effect.
    list(utils::combn(4L, 2L, function(k) two[k, ], simplify = FALSE), "no"),
    list(lapply(1:8, function(k) three[k, , drop = FALSE]), "yes"),
    list(survey, "no")
  )
  for (design in designs) {
    cells <- do.call(rbind, design[[1L]])
    keys <- apply(cells, 1L, paste, collapse = " ")
    distinct <- cells[!duplicated(keys), , drop = FALSE]
    level <- rep(seq_along(design[[1L]]), vapply(design[[1L]], nrow, 0L))
    answer <- function(limit, piece = NULL) {
      cells_as_errors(distinct, rep(TRUE, nrow(distinct)), level, match(keys, unique(keys)),
                      limit, piece)
    }
    for (piece in if (nrow(cells) < 100L) list(NULL, 7, 1) else list(NULL, 191)) {
      expect_identical(answer(500, piece), design[[2L]])
    }
    # The limit leaves undecided what the ranks alone do not settle.
    whole <- identical(design[[1L]][[length(design[[1L]])]], three)
    expect_identical(answer(5), if (whole) "no" else "undecided")
  }
})

test_that("identifiability.gram_rank keeps a variance that a level of many rows would hide", {
  # With one level of n - 1 rows and one of one row beside an intercept, M_kk
  # divided by tr(A_k Z'Z A_k Z'Z) is about 4 / n^2, 4.4e-11 here, whereas
  # the level of one row has a level ratio of about 1.
  skip_on_cran()
  n <- 3e5
  data <- data.frame(y = rep(0, n), g = c(rep("big", n - 1), "small"))
  table <- run_data(data, NULL)$table
  ir <- formula_ir("y ~ 1 + (1 | g)", data = data)
  model <- design_model(ir, table, analysis = FALSE)
  run <- new_run(NULL, table, ir, "gaussian", "T0", model, design_build(ir, model, table))
  found <- run_check(run, registry_entry("identifiability.gram_rank"))[[1L]]
  expect_identical(found$statistics$verdict$value, "identified")
  expect_identical(found$status$threshold_proximity$value, "clear")
  expect_length(found$statistics$vanishing_parameters$value, 0L)
})

# The run of a model at T0 without audit(), for designs larger than a run
# of all the checks would allow in a test.
gram_rank_run <- function(data, formula, weights = NULL) {
  table <- run_data(data, NULL)$table
  ir <- formula_ir(formula, data = data, weights = weights)
  model <- design_model(ir, table, analysis = FALSE)
  new_run(NULL, table, ir, "gaussian", "T0", model, design_build(ir, model, table))
}

test_that("identifiability.gram_rank bounds the rounding error of every value it compares", {
  # One level of n - 1 rows and one of one row beside the fixed part 1 + x,
  # with x = 1, -1, 1, ... and n even, give PZ of rank 1 and W = a vv' with
  # a = 1 - 2 / n, so that every largest level ratio is a, every
  # cancellation ratio is 2 and C has the eigenvalues 2 + s, 2 - s, 0 and 0
  # for s = sqrt(1 + 3 / (n - 2)). The elements of W cancel to within about
  # 2^-52 n^2 / 5, so that an eigenvalue of 0 is computed as about 2e-11,
  # -2e-7 and 7e-7 for n of 1e3, 1e5 and 7e5, where each value lies within
  # its bound and the bounds make the finding near_threshold. The bounds
  # leave the rank undecided at every n, so the verdict, which another
  # orthonormal basis or BLAS can change from 1e5, is tested at 1e3 alone,
  # where the errors lie well below the tolerance.
  entry <- registry_entry("identifiability.gram_rank")
  for (n in c(1e3, 1e5, 7e5)) {
    if (n > 1e3) {
      skip_on_cran()
    }
    data <- data.frame(y = rep(0, n), x = rep(c(1, -1), length.out = n),
                       g = c(rep("big", n - 1), "small"))
    run <- gram_rank_run(data, "y ~ x + (1 + x | g)")
    element <- audit_check_identifiability_gram_rank(run, entry, NULL)[[1L]]
    compared <- element$proximity$rank_tolerance
    a <- 1 - 2 / n
    s <- sqrt(1 + 3 / (n - 2))
    exact <- c(rep(a, 3L), rep(2, 3L), 2 + s, 2 - s, 0, 0)
    expect_length(compared, length(exact))
    expect_true(all(abs(as.vector(compared) - exact) <= attr(compared, "bound")), label = n)
    if (n == 1e3) {
      expect_identical(element$statistics$verdict, "not_identified")
    }
    expect_true(finding_near_threshold(entry, element$statistics, element), label = n)
  }
})

test_that("the smallest eigenvalue of 1e5 rows matches that of the Python package", {
  skip_on_cran()
  # x alternates near 1 and -1 and x2 = x + 2e-4 v, from a numerical review
  # of M2b-3. The Gram matrix sums 1e5 rows, so that the smallest eigenvalue
  # of C, about 4.13744e-5, carries a rounding error of about 6.2e-10 in
  # both packages, against the value of its definition in 30-digit
  # arithmetic, and the two values differed by 3.7e-12, beyond the general
  # tolerance of conventions.md and within its tolerance for this statistic,
  # relative to the norm of C. The finding is clear in both.
  n <- 100000
  i <- seq_len(n)
  u <- (i * 7919) %% 10007 / 10007 - 0.5
  v <- (i * 31337) %% 10009 / 10009 - 0.5
  x <- ifelse(i %% 2 == 1, 1, -1) + 0.02 * u
  data <- data.frame(y = numeric(n), x = x, x2 = x + 2e-4 * v,
                     g = ifelse(i <= 5, paste0("g", i), "g0"))
  found <- identifiability_finding(data, "y ~ x + (1 + x | g) + (0 + x2 | g)",
                                   "identifiability.gram_rank")
  value <- found$statistics$smallest_eigenvalue$value
  expect_identical(found$status$threshold_proximity$value, "clear")
  expect_lte(abs(value - 4.1374441250249373e-05), 1e-9)
  python_value <- 4.1373826721658e-05
  expect_true(reals_match(value, python_value, "identifiability.gram_rank", "smallest_eigenvalue"))
})

test_that("identifiability.gram_rank bounds the error of a basis of X that is far from orthogonal", {
  # x2 = x1 + 2^-22 w, exact in doubles, which the sequential rule keeps
  # with a residual ratio of about 1.4e-7, has the span of 1, x1 and w, so
  # that y ~ x1 + w gives the same exact values with a well-conditioned
  # basis. The rounding of the basis of x1 and x2 changes the level ratios
  # by 5e-12 to 1e-10, depending on the platform and its BLAS, far
  # more than the sums over the rows explain. That size is asserted only
  # off CRAN, after the bound that the check guarantees on every platform.
  local_seed(3)
  entry <- registry_entry("identifiability.gram_rank")
  n <- 100L
  w <- round(runif(n, -1, 1) * 1024) / 1024
  x1 <- rep(c(1, -1), length.out = n)
  data <- data.frame(y = 0, x1 = x1, x2 = x1 + w * 2^-22, w = w,
                     g = c(rep("big", n - 1L), "small"))
  run <- gram_rank_run(data, "y ~ x1 + x2 + (1 + w | g)")
  expect_true(all(run$x_kept))
  found <- audit_check_identifiability_gram_rank(run, entry, NULL)[[1L]]$proximity$rank_tolerance
  run <- gram_rank_run(data, "y ~ x1 + w + (1 + w | g)")
  reference <- audit_check_identifiability_gram_rank(run, entry, NULL)[[1L]]$proximity$rank_tolerance
  expect_length(found, length(reference))
  error <- abs(as.vector(found) - as.vector(reference))
  expect_true(all(error <= attr(found, "bound") + attr(reference, "bound")))
  skip_on_cran()
  expect_gt(max(error), 1e-12)
})

test_that("identifiability.gram_rank leaves exactly confounded designs of 1,000 rows clear", {
  # An intercept for each row beside the residual, a factor and a copy of
  # it with other labels, and a slope of two values with two rows in each
  # level confound parameters exactly. Their eigenvalues of 0 are computed
  # within about 1e-15, and their bounds of about 5e-12 decide the rank.
  local_seed(11)
  entry <- registry_entry("identifiability.gram_rank")
  n <- 1000L
  pairs <- rep(seq_len(n / 2L), each = 2L)
  data <- data.frame(y = 0, x = rnorm(n), slope = rep(0:1, length.out = n),
                     g = sprintf("g%02d", rep(1:10, length.out = n)),
                     obs = sprintf("o%04d", seq_len(n)),
                     pair = sprintf("p%03d", pairs), copy = sprintf("c%03d", pairs))
  for (formula in c("y ~ x + (1 | g) + (1 | obs)", "y ~ x + (1 | pair) + (1 | copy)",
                    "y ~ slope + (1 + slope | pair)")) {
    found <- run_check(gram_rank_run(data, formula), entry)[[1L]]
    expect_identical(found$statistics$verdict$value, "not_identified", label = formula)
    expect_identical(found$status$threshold_proximity$value, "clear", label = formula)
  }
})

test_that("a value is near rank_tolerance in its band or within its bound of the tolerance", {
  entry <- registry_entry("identifiability.gram_rank")
  near <- function(value, bound) {
    element <- check_element(list(), proximity = list(rank_tolerance = compared_values(value, bound)))
    finding_near_threshold(entry, list(), element)
  }
  expect_false(near(1e-7, 0))
  expect_true(near(1e-7, 1e-7))
  expect_false(near(1e-7, 9e-8))
  expect_false(near(1e-13, 0))
  expect_false(near(-1e-13, 1e-11))
  expect_true(near(-1e-13, 1e-10))
  expect_false(near(1.7e-9, 7e-10))
  expect_true(near(5e-10, 0))
  expect_true(near(2e-11, 0))
  expect_true(near(1, Inf))
})

test_that("identifiability.gram_rank keeps the residual for weights that differ by many orders of magnitude", {
  # f isolates the first row, which P takes to 0, and gives it the smallest
  # weight, so that D = diag(m / w) holds 1 for it and the pattern of the
  # other rows divided by the ratio. C does not depend on the ratio, and the
  # residual has n - rank(X) = 4 degrees of freedom. tr(PDPD) / tr(DD) falls
  # below rank_tolerance from a ratio of about 1e6, and tr(PDPD) =
  # sum(d^2) - 2 sum(h d^2) + ||Q'DQ||^2 cancels to rounding error from
  # about 1e8.
  entry <- registry_entry("identifiability.gram_rank")
  pattern <- c(1, 1.5, 2, 1, 3, 1.2, 2.5)
  data <- data.frame(y = 1:7, f = c("iso", "A", "A", "A", "B", "B", "B"),
                     g = c("g1", "g1", "g2", "g3", "g1", "g2", "g3"), w = pattern)
  expected <- gram_by_definition(data, "y ~ f + (1 | g)", "w")
  expect_equal(expected$rank, 2)
  for (ratio in 10^(0:12)) {
    data$w <- c(1, rep(ratio, 6L)) * pattern
    found <- run_check(gram_rank_run(data, "y ~ f + (1 | g)", "w"), entry)[[1L]]
    label <- paste("ratio", ratio)
    expect_identical(found$statistics$verdict$value, "identified", label = label)
    expect_identical(found$status$threshold_proximity$value, "clear", label = label)
    expect_equal(found$statistics$smallest_eigenvalue$value, expected$smallest, tolerance = 1e-9,
                 label = label)
  }
  # The residual vanishes exactly when X has rank n, here with a level of f
  # for every row.
  data$f <- letters[1:7]
  found <- run_check(gram_rank_run(data, "y ~ f + (1 | g)", "w"), entry)[[1L]]
  expect_identical(found$statistics$vanishing_parameters$value, c("1 | g: var((Intercept))", "residual"))
  expect_identical(found$status$threshold_proximity$value, "clear")
})

test_that("identifiability.gram_rank runs up to max_z_columns columns of Z", {
  data <- data.frame(y = 1:6, g = c("a", "a", "b", "b", "c", "c"))
  table <- run_data(data, NULL)$table
  ir <- formula_ir("y ~ 1 + (1 | g)", data = data)
  model <- design_model(ir, table, analysis = FALSE)
  run <- new_run(NULL, table, ir, "gaussian", "T0", model, design_build(ir, model, table))
  entry <- registry_entry("identifiability.gram_rank")
  entry$parameters$max_z_columns$value <- "2"
  expect_identical(run_check(run, entry)[[1L]]$availability,
                   list(value = "not_available", reason = "too_large", detail = "max_z_columns"))
  entry$parameters$max_z_columns$value <- "3"
  expect_true(run_check(run, entry)[[1L]]$available)
  # A random term whose column is 0 in every row has a basis of 0, which
  # vanishes.
  data$z <- 0
  found <- identifiability_finding(data, "y ~ 1 + (1 | g) + (0 + z | g)",
                                   "identifiability.gram_rank", family = "poisson")
  expect_identical(found$statistics$vanishing_parameters$value, list("0 + z | g: var(z)"))
})

# The budget of identifiability.df_budget as the number of indicator columns
# of the levels of 'g' that the sequential rule keeps after the kept
# fixed-effects columns of the terms up to each term, which J - k + r, with r
# the rank within the levels (within_level_rank()), equals up to the
# tolerances, and the consuming terms that it gives.
budget_by_indicators <- function(data, formula) {
  ir <- formula_ir(formula, data = data)
  m <- design_matrices(ir, data)
  indicators <- outer(match(data$g, sort(unique(data$g))), seq_along(unique(data$g)), "==") + 0
  columns <- vapply(ir$fixed$columns, function(column) column$term + 1, 0)
  budgets <- vapply(seq_along(ir$fixed$terms), function(t) {
    x <- m$x[, columns <= t & !colnames(m$x) %in% m$x_dropped, drop = FALSE]
    sum(mixedcheck:::sequential_rule(cbind(x, indicators))[ncol(x) + seq_len(ncol(indicators))])
  }, 0)
  terms <- vapply(ir$fixed$terms, function(term) term$name, "")
  list(budget = budgets[length(budgets)],
       consuming = as.list(terms[budgets < c(ncol(indicators), budgets[-length(budgets)])]))
}

test_that("identifiability.gram_rank gives the same verdict at extreme magnitudes", {
  # The columns of a random term and the inverse weights are divided by
  # their largest absolute values before any product, so that values near
  # 1e300 or 1e-300 give the findings of the same data at unit scale.
  local_seed(20)
  base <- data.frame(y = rnorm(40L), x = rnorm(40L), g = rep(sprintf("g%d", 1:8), 5L),
                     w = rep(c(0.5, 1, 2, 4), 10L))
  expected <- lapply(list(NULL, "w"), function(weights) {
    identifiability_finding(base, "y ~ x + (1 + x | g)", "identifiability.gram_rank",
                            weights = weights)
  })
  expect_identical(expected[[1L]]$statistics$verdict$value, "identified")
  for (scale in c(1e-300, 1e-100, 1e100, 1e300)) {
    data <- base
    data$x <- base$x * scale
    data$w <- base$w * scale
    for (i in 1:2) {
      weights <- if (i == 2L) "w"
      found <- identifiability_finding(data, "y ~ x + (1 + x | g)", "identifiability.gram_rank",
                                       weights = weights)
      label <- paste(scale, !is.null(weights))
      expect_identical(found$statistics$verdict$value, "identified", label = label)
      expect_identical(found$statistics$rank$value, 4, label = label)
      expect_equal(found$statistics$smallest_eigenvalue$value,
                   expected[[i]]$statistics$smallest_eigenvalue$value, tolerance = 1e-9,
                   label = label)
    }
  }
})

test_that("identifiability.gram_rank sums the Gram matrix over chunks of levels", {
  # Chunks of one or a few levels give the Gram matrix of a single chunk.
  local_seed(5)
  n <- 60L
  data <- data.frame(y = rnorm(n), x = rnorm(n), z = rnorm(n), g = sample(sprintf("g%d", 1:7), n, TRUE),
                     h = sample(sprintf("h%d", 1:5), n, TRUE))
  for (formula in c("y ~ x + (1 + x | g) + (0 + z | h)", "y ~ x + (x | g) + (1 + z | h) + (1 | g:h)")) {
    for (gaussian in c(TRUE, FALSE)) {
      table <- run_data(data, NULL)$table
      ir <- formula_ir(formula, data = data)
      model <- design_model(ir, table, analysis = FALSE)
      run <- new_run(NULL, table, ir, if (gaussian) "gaussian" else "other", "T0", model,
                     design_build(ir, model, table))
      q <- if (gaussian) qr.Q(qr(run$x[, run$x_kept, drop = FALSE]))
      scaled <- scaled_random_columns(run, q, 1e-10)
      zq <- if (gaussian) as.matrix(Matrix::crossprod(scaled$z, q))
      bases <- covariance_bases(run)
      whole <- gram_of_bases(scaled, zq, bases)
      for (chunk in c(1, 7, 40)) {
        found <- gram_of_bases(scaled, zq, bases, chunk = chunk)
        expect_equal(found$gram, whole$gram, tolerance = 1e-12, label = paste(formula, chunk))
        expect_equal(found$largest, whole$largest, tolerance = 1e-12)
        expect_equal(found$level_sums, whole$level_sums, tolerance = 1e-12)
        expect_equal(found$traces, whole$traces, tolerance = 1e-12)
      }
    }
  }
})

test_that("identifiability.gram_rank is not available above max_parameters", {
  data <- data.frame(y = 1:12, x = c(1, 4, 2, 5, 3, 6, 2, 1, 4, 3, 6, 5), z = c(1:6, 6:1),
                     g = rep(c("a", "b", "c"), 4L))
  table <- run_data(data, NULL)$table
  ir <- formula_ir("y ~ x + (1 + x + z | g)", data = data)
  model <- design_model(ir, table, analysis = FALSE)
  run <- new_run(NULL, table, ir, "gaussian", "T0", model, design_build(ir, model, table))
  entry <- registry_entry("identifiability.gram_rank")
  entry$parameters$max_parameters$value <- "5"
  expect_identical(run_check(run, entry)[[1L]]$availability,
                   list(value = "not_available", reason = "too_large", detail = "max_parameters"))
  entry$parameters$max_parameters$value <- "6"
  expect_true(run_check(run, entry)[[1L]]$available)
  entry$parameters$max_z_columns$value <- "8"
  expect_identical(run_check(run, entry)[[1L]]$availability,
                   list(value = "not_available", reason = "too_large", detail = "max_z_columns"))
})

test_that("identifiability.df_budget equals the indicator columns that the sequential rule keeps", {
  literal <- budget_by_indicators
  local_seed(11)
  formulas <- c("y ~ x + b + (1 | g)", "y ~ x + s + b + (1 | g)", "y ~ g + (1 | g)",
                "y ~ 0 + x + (1 | g)", "y ~ cond * b + (1 | g)", "y ~ s + x + (1 | g)")
  for (formula in formulas) {
    n <- 30L
    g <- sample(sprintf("g%d", 1:6), n, TRUE)
    level <- round(rnorm(6L), 2)
    data <- data.frame(y = rnorm(n), x = round(rnorm(n), 1), b = level[match(g, sprintf("g%d", 1:6))],
                       g = g, cond = sample(c("A", "B"), n, TRUE))
    data$s <- data$b + data$x
    found <- identifiability_finding(data, formula, "identifiability.df_budget")
    expected <- literal(data, formula)
    expect_identical(found$statistics$budget$value, expected$budget, label = formula)
    expect_identical(found$statistics$consuming_terms$value, expected$consuming, label = formula)
  }
})

# On CRAN, the next two tests, of columns constant within levels up to
# rounding and of a constant added to a column, are skipped, and the test
# above compares the budget with the sequential rule. CI runs every test.
test_that("identifiability.df_budget counts no rank within levels for a column constant within them up to rounding", {
  skip_on_cran()
  # wn differs from its level's value by one unit in the last place in some
  # rows, wn2 by about 1e-9 and wn3 by 1e-4 relative to its scale, which the
  # indicator columns do not absorb.
  local_seed(6)
  n <- 96L
  data <- data.frame(y = rnorm(n), g = rep(sprintf("g%02d", 1:12), each = 8L), x = rnorm(n))
  base <- rep(rnorm(12L, 10, 3), each = 8L)
  f <- runif(n, 1, 3)
  data$wn <- (base * f) / f
  data$wn2 <- base + rnorm(n, sd = 1e-9)
  data$wn3 <- base + rnorm(n, sd = 1e-3)
  expect_true(any(data$wn != base))
  for (formula in c("y ~ wn + x + (1 | g)", "y ~ wn2 + x + (1 | g)", "y ~ x + wn3 + (1 | g)",
                    "y ~ wn * x + (1 | g)")) {
    found <- identifiability_finding(data, formula, "identifiability.df_budget")
    expected <- budget_by_indicators(data, formula)
    expect_identical(found$statistics$budget$value, expected$budget, label = formula)
    expect_identical(found$statistics$consuming_terms$value, expected$consuming, label = formula)
  }
  expect_identical(identifiability_finding(data, "y ~ wn + x + (1 | g)",
                                           "identifiability.df_budget")$statistics$budget$value, 10)
  expect_identical(identifiability_finding(data, "y ~ x + wn3 + (1 | g)",
                                           "identifiability.df_budget")$statistics$budget$value, 11)
})

test_that("identifiability.df_budget does not change when a constant is added to a column", {
  skip_on_cran()
  # Times of 30 sessions on different days, each up to 60 seconds long, in
  # seconds from 0 and from 1.7e9, near the Unix time of 2023. The time
  # varies within every subject, alone and in the interaction, from either
  # origin, which the earlier comparison with 1e-7 times the largest
  # absolute value of the column missed from 1.7e9.
  local_seed(1)
  subject <- rep(sprintf("s%02d", 1:30), each = 8L)
  day <- rep(sample(0:29), each = 8L)
  seconds <- day * 86400 + runif(240L, 0, 60)
  base <- data.frame(y = rnorm(240L), cond = rep(rep(c("A", "B"), 15L), each = 8L),
                     g = subject)
  for (origin in c(0, 1.7e9)) {
    data <- base
    data$time <- origin + seconds
    for (formula in c("y ~ cond + time + (1 | g)", "y ~ cond * time + (1 | g)",
                      "y ~ 0 + time + cond + (1 | g)")) {
      found <- identifiability_finding(data, formula, "identifiability.df_budget")
      expected <- budget_by_indicators(data, formula)
      label <- paste(origin, formula)
      expect_identical(found$statistics$budget$value, expected$budget, label = label)
      expect_identical(found$statistics$consuming_terms$value, expected$consuming, label = label)
    }
    expect_identical(identifiability_finding(data, "y ~ cond * time + (1 | g)",
                                             "identifiability.df_budget")$statistics$budget$value,
                     28)
  }
  # Values near the largest double, whose differences within the levels
  # would overflow before the columns are scaled.
  data <- base
  data$time <- (2 * seconds / max(seconds) - 1) * 1.7e308
  expect_identical(identifiability_finding(data, "y ~ cond + time + (1 | g)",
                                           "identifiability.df_budget")$statistics$budget$value,
                   28)
})

test_that("the rank of each level follows the sequential rule", {
  local_seed(2)
  level <- sample(1:12, 60L, TRUE)
  values <- cbind(1, round(rnorm(60L)), sample(0:1, 60L, TRUE))
  values[level == 3L, 2L] <- 5
  values[level == 4L, 3L] <- 0
  full <- function(v, difference) {
    vapply(1:12, function(l) {
      rows <- values[level == l, v, drop = FALSE]
      if (difference) {
        rows <- sweep(rows, 2L, rows[1L, ])
      }
      sum(mixedcheck:::sequential_rule(rows)) == length(v)
    }, NA)
  }
  for (v in list(1L, 2L, 3L, 1:2, 2:3, 1:3)) {
    for (difference in c(FALSE, TRUE)) {
      expect_identical(levels_of_full_rank(values[, v, drop = FALSE], level, 12L,
                                           difference = difference),
                       full(v, difference))
    }
  }
})
