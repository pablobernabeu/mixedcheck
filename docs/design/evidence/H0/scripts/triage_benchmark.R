# M3b gate: do the optimisation statuses of mixedcheck's convergence triage agree with the H0
# benchmark? The benchmark classed lme4 at the optimum on all 27 models, in its earlier run and in
# H0 (README.md, Objective-match tolerances). This script triages, with the triage of
# plan_walk() and the optimisers of the lme4 binding, each REML linear mixed model of the
# benchmark (evidence/decisions/A/bench/common.py) whose data the repository holds or lme4 ships,
# and compares the suite's best objective with the best common objective that the benchmark found
# over all engines (comparison_rows.json: ref_dev minus obj_gap of lme4). ML fits and GLMMs lie
# outside the triage of M3b, which fits REML Gaussian rungs, and crossedbig's data are not stored.
#
#   Rscript --vanilla triage_benchmark.R <bench_dir> <out.csv>
#
# Needs mixedcheck, lme4 and jsonlite.

args <- commandArgs(trailingOnly = TRUE)
bench <- args[1L]
out <- args[2L]
suppressPackageStartupMessages({
  library(mixedcheck)
  library(lme4)
})
internal <- function(name) utils::getFromNamespace(name, "mixedcheck")

models <- list(
  sleep_REML = list(data = "sleep", weights = NULL, formula = "Reaction ~ Days + (Days | Subject)"),
  pen_REML = list(data = "penicillin", weights = NULL,
                  formula = "diameter ~ 1 + (1 | plate) + (1 | sample)"),
  pastes_REML = list(data = "pastes", weights = NULL,
                     formula = "strength ~ 1 + (1 | batch) + (1 | sample)"),
  crossed_REML = list(data = "crossed", weights = NULL,
                      formula = "y ~ cond + (1 + cond | subj) + (1 + cond | item)"),
  crossed_zcp_REML = list(data = "crossed", weights = NULL,
                          formula = "y ~ cond + (1 | subj) + (0 + cond | subj) + (1 | item) + (0 + cond | item)"),
  school_REML = list(data = "school", weights = NULL,
                     formula = "y ~ x + w + (1 + x | school) + (1 | schoolclass)"),
  nearsing_REML = list(data = "nearsing", weights = NULL, formula = "y ~ t + (1 + t | g)"),
  weighted_REML = list(data = "weighted", weights = "w", formula = "y ~ x + (1 | g)"),
  jq_REML = list(data = "jq", weights = NULL, formula = "y ~ x1 + x2 + (1 + x1 + x2 | g)")
)

dataset <- function(name) {
  # Factors become strings, so that the table reader takes them as categorical columns.
  plain <- function(d) {
    for (j in names(d)) if (is.factor(d[[j]])) d[[j]] <- as.character(d[[j]])
    d
  }
  switch(name,
    sleep = plain(lme4::sleepstudy),
    penicillin = plain(lme4::Penicillin),
    pastes = plain(lme4::Pastes),
    utils::read.csv(file.path(bench, "data", paste0(name, ".csv")), stringsAsFactors = FALSE)
  )
}

rows <- jsonlite::fromJSON(file.path(bench, "comparison_rows.json"), simplifyVector = FALSE)
best_of <- function(model) {
  for (r in rows) {
    if (identical(r$model, model) && identical(r$engine, "R:lme4")) {
      return(r$ref_dev - r$obj_gap)
    }
  }
  NA_real_
}

binding <- list(optimisers = internal("lme4_optimisers"))
results <- do.call(rbind, lapply(names(models), function(model) {
  spec <- models[[model]]
  data <- dataset(spec$data)
  table <- internal("run_data")(data, NULL)$table
  ir <- formula_ir(spec$formula, data = data, weights = spec$weights)
  setting <- list(table = table, rungs = list(list(ir = ir)), protected = list())
  fit <- internal("triage_rung")(setting, 0L, binding)
  benchmark <- best_of(model)
  data.frame(model = model, parameters = fit$parameters, status = fit$status,
             converged = fit$converged, gap = fit$gap, objective_engine = fit$objective$engine,
             objective_best = fit$objective$best, benchmark_best = benchmark,
             difference = fit$objective$best - benchmark,
             within_tolerance = abs(fit$objective$best - benchmark) <=
               max(1e-4, 1e-9 * abs(benchmark)),
             lme4 = format(packageVersion("lme4")))
}))
utils::write.csv(results, out, row.names = FALSE)
print(results[, c("model", "parameters", "status", "converged", "gap", "difference",
                  "within_tolerance")], row.names = FALSE)
