# H0: summarise the timing of the stopping-rule walk (time_walk.R) and re-cost H1.
#
#   Rscript --vanilla summarise_walk.R <out_dir>
#
# Reads walk_rungs_*.csv, walk_rules_*.csv and walk_cells_*.csv in <out_dir> and writes:
# - walk_rungs.csv, walk_rules.csv, walk_cells.csv: the tables of all tasks together
# - walk_status.csv: the optimisation statuses by design and number of covariance parameters
# - walk_seconds.csv: the mean seconds per replicate of each cell under each policy
# - h1_cost.csv: the cost of H1 under each policy
#
# H1 is costed as in evidence/decisions/F/budget/budget.R (V5-H1): 200 cells of a Latin hypercube
# over subjects {12, ..., 96} and items {8, ..., 64}, half of each design, and 1,500 replicates per
# cell, between the 2,000 of null cells and the 1,000 of non-null cells of validation_protocol.csv
# (V5), whose costs at 1,000 and 2,000 are given too. Since the timed cells cover every combination
# of those sizes once for each design, the mean over the
# timed cells estimates the mean over H1's cells, with the two designs in equal shares. Each
# policy sums, for every replicate, the seconds of the parts of the rungs it runs:
# - forced: every rung of the ladder fitted, probed and restarted, which is what comparing every
#   rule of the menu on the same fits costs, and the cost that the H0 gate asks for
# - <rule>: the rungs that the rule visits, restarted only where the fit is not certified
# - <rule>, restart at every rung: the same rungs, each restarted
# The plan, which is built once per cell, adds its seconds once per cell. The cost covers the
# walk only, not the inference on the selected rung (Satterthwaite or Kenward-Roger df), which
# the cost model of evidence/decisions/F does not price for H1 either.

args <- commandArgs(trailingOnly = TRUE)
out <- args[1L]
read_all <- function(pattern) {
  files <- list.files(out, pattern = pattern, full.names = TRUE)
  if (!length(files)) stop("no files match ", pattern, " in ", out)
  do.call(rbind, lapply(files, utils::read.csv, stringsAsFactors = FALSE))
}
rungs <- read_all("^walk_rungs_[0-9]+\\.csv$")
rules <- read_all("^walk_rules_[0-9]+\\.csv$")
cells <- read_all("^walk_cells_[0-9]+\\.csv$")
utils::write.csv(rungs, file.path(out, "walk_rungs.csv"), row.names = FALSE)
utils::write.csv(rules, file.path(out, "walk_rules.csv"), row.names = FALSE)
utils::write.csv(cells, file.path(out, "walk_cells.csv"), row.names = FALSE)

rungs$design <- cells$design[match(rungs$cell, cells$cell)]
status <- as.data.frame(table(design = rungs$design, parameters = rungs$parameters,
                              status = rungs$status, converged = rungs$converged))
status <- status[status$Freq > 0, ]
utils::write.csv(status, file.path(out, "walk_status.csv"), row.names = FALSE)

# Seconds per replicate of each cell under each policy.
forced <- stats::aggregate(
  cbind(seconds = setup_seconds + fit_seconds + probe_seconds + restart_seconds) ~ cell + replicate,
  data = rungs, FUN = sum)
policies <- rbind(
  data.frame(cell = forced$cell, replicate = forced$replicate, policy = "forced",
             seconds = forced$seconds),
  data.frame(cell = rules$cell, replicate = rules$replicate, policy = rules$rule,
             seconds = rules$seconds),
  data.frame(cell = rules$cell, replicate = rules$replicate,
             policy = paste0(rules$rule, ", restart at every rung"),
             seconds = rules$seconds_restart_every_rung)
)
per_cell <- stats::aggregate(seconds ~ cell + policy, data = policies, FUN = mean)
per_cell <- merge(per_cell, cells[, c("cell", "design", "subjects", "items", "rungs",
                                      "plan_seconds")], by = "cell")
per_cell$rows <- per_cell$subjects * per_cell$items
per_cell <- per_cell[order(per_cell$policy, per_cell$design, per_cell$rows), ]
utils::write.csv(per_cell, file.path(out, "walk_seconds.csv"), row.names = FALSE)

h1_cells <- 200
cost <- do.call(rbind, lapply(split(per_cell, per_cell$policy), function(p) {
  data.frame(
    policy = p$policy[1L],
    timed_cells = nrow(p),
    mean_seconds_per_replicate = mean(p$seconds),
    largest_cell_seconds_per_replicate = max(p$seconds),
    h1_cpu_hours = (h1_cells * 1500 * mean(p$seconds) + h1_cells * mean(p$plan_seconds)) / 3600,
    h1_cpu_hours_1000 = (h1_cells * 1000 * mean(p$seconds) + h1_cells * mean(p$plan_seconds)) / 3600,
    h1_cpu_hours_2000 = (h1_cells * 2000 * mean(p$seconds) + h1_cells * mean(p$plan_seconds)) / 3600
  )
}))
utils::write.csv(cost, file.path(out, "h1_cost.csv"), row.names = FALSE)
print(cost, row.names = FALSE)
