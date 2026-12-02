# H0: time the stopping-rule walk of mixedcheck on H1 cells, with the suite's
# derivatives and a restart by the second optimiser at every rung, so that H1
# can be re-costed with lme4 >= 2.1-0 (03-execution-plan.md, H0, The gate).
#
# The cells are those of H1 in evidence/decisions/B/tables/hpc_simulation_plan.tsv:
# subjects crossed with items, a focal two-level factor A (D1) or a focal
# interaction of two two-level factors A:B (D2) within both, counterbalanced by
# a Latin square so that each subject meets each item once. Every one of the
# 16 combinations of subjects {12, 24, 48, 96} and items {8, 16, 32, 64} is
# run for both designs, and the slope SD, the correlation of the random
# effects, the MCAR missingness and the coding cycle through their H1
# levels, so that every level appears in 6 to 16 of the 32 cells. The levels
# are not balanced within sizes, so a cell's time mixes its size with its
# singularity, and the costs are means over all cells. The data are simulated with the
# random-effects SDs and correlation of the cell, a residual SD of 1 and null
# fixed effects.
#
# For each cell, the plan is built once, since it does not read the outcome,
# and each replicate is walked with force = TRUE: every rung is fitted with
# the first optimiser of the lme4 binding, probed and restarted with the
# second optimiser, and the rungs that each rule of the menu visits and
# selects are read from those fits. The rung table gives the seconds of
# each part, so that the cost of a walk can be summed under any policy for
# the restart.
#
#   Rscript --vanilla time_walk.R <out_dir> <task> <tasks> [replicates]
#
# Task t of n runs the cells t, t + n, t + 2n and so on, in the order of the
# list below, and writes <out_dir>/walk_rungs_<t>.csv, walk_rules_<t>.csv and
# walk_cells_<t>.csv. Needs mixedcheck (with plan_walk()) and lme4.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3L) {
  stop("usage: time_walk.R <out_dir> <task> <tasks> [replicates]")
}
out_dir <- args[1L]
task <- as.integer(args[2L])
tasks <- as.integer(args[3L])
replicates <- if (length(args) >= 4L) as.integer(args[4L]) else 3L
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
suppressPackageStartupMessages({
  library(mixedcheck)
  library(lme4)
})
plan_walk <- utils::getFromNamespace("plan_walk", "mixedcheck")

# --- Cells ------------------------------------------------------------------------

cells <- local({
  sizes <- expand.grid(items = c(8L, 16L, 32L, 64L), subjects = c(12L, 24L, 48L, 96L))
  grid <- rbind(cbind(design = "D1", sizes), cbind(design = "D2", sizes))
  i <- seq_len(nrow(grid)) - 1L
  grid$slope_sd <- c(0, 0.1, 0.2, 0.4, 0.8)[i %% 5L + 1L]
  grid$correlation <- c(0, 0.5, 0.9)[i %% 3L + 1L]
  grid$missing <- c(0, 0.1, 0.3)[(i %/% 3L) %% 3L + 1L]
  grid$coding <- c("simple", "treatment")[(i %/% 2L) %% 2L + 1L]
  grid$cell <- sprintf("%s-s%02d-i%02d", grid$design, grid$subjects, grid$items)
  grid
})
mine <- cells[seq(task, nrow(cells), by = tasks), , drop = FALSE]

# --- Data, declaration and plan ----------------------------------------------------

# The skeleton of a cell: every subject with every item once, the condition
# of a pair from a Latin square of the 2 (D1) or 4 (D2) cells.
skeleton <- function(cell) {
  d <- expand.grid(item = sprintf("i%02d", seq_len(cell$items)),
                   subject = sprintf("s%02d", seq_len(cell$subjects)), stringsAsFactors = FALSE)
  s <- match(d$subject, unique(d$subject))
  i <- match(d$item, unique(d$item))
  if (cell$design == "D1") {
    d$A <- c("a1", "a2")[(s + i) %% 2L + 1L]
  } else {
    k <- (s + i) %% 4L
    d$A <- c("a1", "a2")[k %/% 2L + 1L]
    d$B <- c("b1", "b2")[k %% 2L + 1L]
  }
  d$y <- NA_real_
  d
}

declaration_of <- function(cell) {
  variables <- list(y = declare_variable("outcome", measurement = "continuous"),
                    A = declare_variable("assigned"))
  if (cell$design == "D2") {
    variables$B <- declare_variable("assigned")
  }
  declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item")),
    variables = variables,
    estimands = list(declare_estimand("focal", if (cell$design == "D1") "A" else "A:B",
                                      kind = "total_effect")),
    features = "crossed_experiment"
  )
}

formula_of <- function(cell) {
  fixed <- if (cell$design == "D1") "A" else "A * B"
  sprintf("y ~ %s + (1 | subject) + (1 | item)", fixed)
}

# Simulates the outcome: random intercepts and slopes of every within factor
# and their interaction by subject and by item, with intercept SDs 0.6 and
# 0.4, slope SDs as the cell gives and one correlation between all of them,
# a residual SD of 1, null fixed effects, ±0.5 coding and MCAR missingness.
simulate_outcome <- function(d, cell) {
  a <- ifelse(d$A == "a2", 0.5, -0.5)
  columns <- if (cell$design == "D1") cbind(1, a) else {
    b <- ifelse(d$B == "b2", 0.5, -0.5)
    cbind(1, a, b, a * b)
  }
  effects <- function(units, intercept_sd) {
    sd <- c(intercept_sd, rep(cell$slope_sd, ncol(columns) - 1L))
    r <- matrix(cell$correlation, ncol(columns), ncol(columns))
    diag(r) <- 1
    sigma <- outer(sd, sd) * r
    z <- matrix(stats::rnorm(length(units) * ncol(columns)), length(units))
    root <- chol(sigma + diag(1e-12, ncol(columns)), pivot = TRUE)
    root <- root[, order(attr(root, "pivot")), drop = FALSE]
    z %*% root
  }
  subjects <- unique(d$subject)
  items <- unique(d$item)
  bs <- effects(subjects, 0.6)[match(d$subject, subjects), , drop = FALSE]
  bi <- effects(items, 0.4)[match(d$item, items), , drop = FALSE]
  y <- rowSums(columns * (bs + bi)) + stats::rnorm(nrow(d))
  y[stats::runif(nrow(d)) < cell$missing] <- NA
  y
}

# --- The runs ------------------------------------------------------------------------

elapsed <- function() proc.time()[["elapsed"]]
rung_rows <- list()
rule_rows <- list()
cell_rows <- list()
for (c in seq_len(nrow(mine))) {
  cell <- mine[c, , drop = FALSE]
  d <- skeleton(cell)
  decl <- declaration_of(cell)
  coding <- list(A = list(contrast = cell$coding))
  if (cell$design == "D2") {
    coding$B <- list(contrast = cell$coding)
  }
  t0 <- elapsed()
  plan <- design_plan(d, formula_of(cell), decl, coding = coding)
  plan_seconds <- elapsed() - t0
  cell_rows[[length(cell_rows) + 1L]] <- data.frame(
    cell = cell$cell, design = cell$design, subjects = cell$subjects, items = cell$items,
    slope_sd = cell$slope_sd, correlation = cell$correlation, missing = cell$missing,
    coding = cell$coding, rungs = length(plan$design$rungs), plan_seconds = plan_seconds
  )
  for (r in seq_len(replicates)) {
    # One stream for each cell and replicate, whichever task runs it.
    set.seed(match(cell$cell, cells$cell) * 1000L + r)
    d$y <- simulate_outcome(d, cell)
    t0 <- elapsed()
    walk <- plan_walk(plan, d, decl, force = TRUE)
    walk_seconds <- elapsed() - t0
    seconds <- function(x) if (is.null(x) || is.na(x)) 0 else x
    for (fit in walk$rungs) {
      rung_rows[[length(rung_rows) + 1L]] <- data.frame(
        cell = cell$cell, replicate = r, rung = fit$rung, rows = sum(!is.na(d$y)),
        parameters = fit$parameters, status = fit$status, converged = fit$converged,
        certified = fit$certified, gap = fit$gap, objective_engine = fit$objective$engine,
        objective_restart = fit$objective$restart, objective_best = fit$objective$best,
        directions = length(fit$directions),
        setup_seconds = seconds(fit$seconds$setup), fit_seconds = seconds(fit$seconds$fit),
        probe_seconds = seconds(fit$seconds$probe), restart_seconds = seconds(fit$seconds$restart)
      )
    }
    for (rule in names(walk$rules)) {
      decision <- walk$rules[[rule]]
      visited <- vapply(walk$rungs, function(f) f$rung %in% decision$visited, NA)
      cost <- function(f, restart) {
        seconds(f$seconds$setup) + seconds(f$seconds$fit) + seconds(f$seconds$probe) +
          if (restart) seconds(f$seconds$restart) else 0
      }
      rule_rows[[length(rule_rows) + 1L]] <- data.frame(
        cell = cell$cell, replicate = r, rule = rule,
        visited = paste(decision$visited, collapse = " "),
        selected = if (is.null(decision$selected)) NA_integer_ else decision$selected,
        # The walk as the rule runs it, with the restart only for fits that
        # are not certified, and with the restart at every visited rung.
        seconds = sum(vapply(walk$rungs[visited], function(f) cost(f, !f$certified), 0)),
        seconds_restart_every_rung = sum(vapply(walk$rungs[visited], cost, 0, restart = TRUE)),
        seconds_forced_walk = walk_seconds
      )
    }
    cat(sprintf("%s replicate %d: %d rungs in %.1f s\n", cell$cell, r, length(walk$rungs),
                walk_seconds))
  }
  # Written after each cell, so that a task stopped by its time limit keeps
  # the cells it finished.
  write.csv(do.call(rbind, rung_rows), file.path(out_dir, sprintf("walk_rungs_%02d.csv", task)),
            row.names = FALSE)
  write.csv(do.call(rbind, rule_rows), file.path(out_dir, sprintf("walk_rules_%02d.csv", task)),
            row.names = FALSE)
  write.csv(do.call(rbind, cell_rows), file.path(out_dir, sprintf("walk_cells_%02d.csv", task)),
            row.names = FALSE)
}
writeLines(c(
  sprintf("host: %s", Sys.info()[["nodename"]]),
  sprintf("cpu: %s", tryCatch(sub(".*: ", "", grep("model name", readLines("/proc/cpuinfo"),
                                                    value = TRUE)[1L]), error = function(e) NA)),
  sprintf("R: %s", R.version.string),
  sprintf("lme4: %s", packageVersion("lme4")),
  sprintf("Matrix: %s", packageVersion("Matrix")),
  sprintf("mixedcheck: %s", packageVersion("mixedcheck")),
  sprintf("mixedcheck commit: %s", Sys.getenv("MIXEDCHECK_COMMIT", "unknown"))
), file.path(out_dir, sprintf("walk_session_%02d.txt", task)))
