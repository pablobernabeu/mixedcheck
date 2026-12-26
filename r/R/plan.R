# The Stream B plan (02-decisions.md, Q3, and docs/spec/documents.md, Plan,
# version 0.1): design_plan() derives the design-implied ceiling, restricts
# it to identifiable terms, builds the outcome-free ladder with its protected
# set and writes the plan with its design-plan hash and execution bindings.

# The stopping rules of the first 0.x release, with their versions and
# parameters as decimal strings (documents.md, The design section).
plan_rule_menu <- list(
  localised_backoff = list(id = "localised_backoff", version = 1,
                           parameters = structure(list(), names = character(0))),
  protected_lrt = list(id = "protected_lrt", version = 1, parameters = list(alpha = "0.2")),
  no_reduction = list(id = "no_reduction", version = 1,
                      parameters = structure(list(), names = character(0)))
)

# The terminal states that this package can run.
plan_terminal_states <- c("no_confirmatory_model", "cluster_robust_cr2")

# The commitment key of the audits that a plan runs internally. Their
# documents are discarded, so no commitment or pseudonym made with it leaves
# design_plan().
plan_key <- strrep("00", 32L)

#' Build the plan of a design
#'
#' Builds the plan of a design without reading the outcome: the family of
#' the model, the design-implied ceiling of each grouping factor, its
#' identifiability verdict, an outcome-free ladder of nested rungs with its
#' protected set, the stopping rule, the terminal state, the design-plan hash
#' and an execution binding for lme4 and one for brms, each when its engine
#' is installed.
#'
#' The formula gives the fixed part and the grouping factors. The random
#' slopes it writes are ignored, with any variable that they alone hold, since
#' the ceiling of each grouping factor is derived from the design: its random
#' intercept and a correlated slope for every fixed term all of whose
#' variables vary within the factor (Barr et al., 2013). A variable varies within a factor unless its value is the same
#' within the levels of the factor for at least the share of rows that the
#' parameter agreement of structure.within_between gives, pooled over the
#' levels with two rows or more, and either every level has a single value or
#' at least two levels differ in their most frequent value. A level that an
#' assignment of the declaration declares for the unit of the factor takes
#' precedence. Every categorical predictor
#' is frozen as numeric contrast columns, with the contrast and reference
#' level of `coding`, and every rung reads the columns of the ceiling as its
#' sample columns, so that all rungs share one design sample. Contrasts cannot
#' stand in for the cell means of a factor, so the fixed part needs the
#' intercept and the lower-order terms of its interactions: write
#' `group * cond` for `group/cond`, which has the same fitted values, and
#' `cond` for `0 + cond`.
#'
#' Rung 0 is the ceiling restricted to identifiable terms: the random
#' intercepts and then the slopes are added one at a time, in the order of
#' the intermediate representation (IR) of the model, and each is kept
#' unless identifiability.gram_rank finds the model with it not identified.
#' For a family other than 'gaussian', the check can establish only a
#' necessary condition, and a term that meets it, with the verdict
#' 'necessary_condition_met', is kept. The ladder then simplifies
#' correlations before it removes variances, one grouping factor at a time
#' in the order of the IR:
#' a categorical slope of three or more levels becomes the complex random
#' intercepts `(1 | g) + (1 | g:f)`, and the rest of the block becomes
#' uncorrelated terms, as `||` writes them. It then drops the unprotected
#' slopes, higher-order terms before their marginal terms, and last the
#' unprotected random intercepts of factors that have no slope left, one step
#' for each rung. A rung that is not identified is left out. The last rung is
#' the protected rung.
#'
#' The protected set comes from the declaration. It holds the random intercept
#' of every grouping factor whose columns are the label columns of a declared
#' unit, with the reason randomisation_unit for the unit of a randomised
#' assignment and replication_unit otherwise. For each focal estimand and each
#' grouping factor that is a declared unit, it also holds the slope of the
#' variables of the estimand's term that vary within the factor. The reason
#' is focal_slope for a main effect, focal_interaction_slope for an
#' interaction all of whose variables vary within the factor and
#' cross_level_interaction_slope for the lower-level part of an interaction
#' in which some variable crosses levels. Nothing is protected for a grouping
#' factor that is not a declared unit. A focal estimand counts when its
#' outcome, the one it names or the one declared outcome, is the response of
#' the formula. Without one, the ladder is exploratory: it has no protected
#' set, rule or terminal state and drops slopes only. A warning says so when
#' every focal estimand of the declaration concerns another outcome. A
#' declaration with focal estimands must be a minimal declaration
#' ([declarations.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md)).
#'
#' The design section of the plan, which the design-plan hash covers, holds
#' the family of the model with its default link and its source: `family`
#' when it is given, otherwise the family that the declared measurement of
#' the response implies, 'binomial' for 'binary' and 'binomial', 'poisson'
#' for 'count' and 'cumulative' for 'ordinal', and otherwise 'gaussian'. A
#' measurement that the declaration marks as inferred does not count. Each
#' family has one link, which no argument changes: 'identity' for
#' 'gaussian', 'logit' for 'binomial', 'beta' and 'cumulative', 'log' for
#' 'poisson' and 'negative_binomial', 'inverse' for 'gamma' and '1/mu^2' for
#' 'inverse_gaussian'. The section also holds every IR. In each IR, a 'mean'
#' centring holds its rule and significant digits, as before the data are
#' seen, and not the constant computed from them, since a plan is a document
#' to share
#' ([documents.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md),
#' inputs). The counts of the ceiling are those that a shareable audit of
#' the ceiling writes, and a count that the privacy filter suppresses is
#' written as `{"below": k}` or `{"suppressed": detail}`.
#'
#' The binding for lme4 names the function that fits the family: `lmer()`
#' for 'gaussian', `glmer()` for 'binomial', 'poisson', 'gamma' and
#' 'inverse_gaussian', with the family argument it takes, such as
#' `binomial(link = "logit")`, and `glmer.nb()` for 'negative_binomial'.
#' Each rung is encoded as an lme4 formula, whose left-hand side is `log(y)`
#' for a response written with log(), `cbind(y, n - y)` for a response with
#' trials and `I(y == level)` for one with an event level. The lme4 formula
#' does not write the weights of a plan with weights, which lme4 takes as
#' the argument `weights` of the function that the binding names. lme4 fits
#' neither the beta nor the cumulative family, and takes a response with trials
#' for the binomial family alone, so in these cases no rung is available to it.
#'
#' The binding for brms follows the one for lme4. It names the function
#' `brm()` with the brms family that matches the family and link of the
#' plan, such as `bernoulli(link = "logit")` for a binomial response without
#' trials. Since the plan records no priors, the binding states that brms
#' keeps its default priors, and its sampler, the No-U-Turn Sampler (NUTS),
#' keeps its default settings. Each rung is encoded as a brms formula,
#' written as the lme4 formula is, except that the trials and the weights
#' follow the response after '|', as in `y | trials(n) + weights(w)`. Since
#' brms accepts only names that `make.names()` leaves unchanged, the formula
#' renames every other name, writing the column `cond[b]` as `cond.b.`, for
#' example. The binding's member `names` records each new name, under which
#' the column is given to `brm()`. The brms formula leaves out the fixed-effects
#' columns that depend on earlier ones, as a combination of levels without rows
#' gives, which lme4 drops by itself. No rung is available to brms for a plan
#' with weights of the family gaussian, gamma or inverse_gaussian, since the
#' weights of brms multiply the log-likelihood of a row, as copies of the row
#' do, and are not precision weights. None is available either for a response
#' with trials or an event level outside the binomial family, which brms
#' refuses.
#'
#' The plan records the time at which it was made. When the environment
#' variable MIXEDCHECK_TIME is set, as for [audit()], the plan records that
#' time instead, so that it can be made again byte for byte.
#'
#' @inheritParams audit
#' @param data A data frame or the path of a CSV file. It must hold the
#'   columns that the formula reads. No value of the outcome enters the plan,
#'   so a plan made before the data are collected can use a column of missing
#'   values. The data are still read as [audit()] reads them, so the outcome
#'   column must hold numbers, strings or logical values and, when the
#'   declaration lists its categories, only those.
#'   R's `write.csv()` writes a missing value as 'NA' unless told otherwise,
#'   and without a table block the reader takes 'NA' as text. A numeric
#'   column with a missing value then becomes a column of strings and enters
#'   the model as a categorical predictor. Write such files with
#'   `write.csv(x, path, row.names = FALSE, na = "")`, or list 'NA' among the
#'   `missingValues` of the declaration's table block.
#' @param family `NULL`, or the name of the family of the model that will be
#'   fitted: 'gaussian', 'binomial', 'poisson', 'negative_binomial', 'beta',
#'   'gamma', 'inverse_gaussian' or 'cumulative'. `NULL` takes the family
#'   that the declared measurement of the response implies, or 'gaussian'.
#'   The plan takes the default link of the family, as Details sets out.
#' @param rule The stopping rule that will choose the confirmatory rung
#'   among the fitted rungs, recorded in the plan with its version. This
#'   release records the rule and fits no model. 'localised_backoff', the
#'   default, steps to the next rung when a rung does not converge. When a
#'   zero-variance direction of a rung's random effects involves unprotected
#'   terms alone, it steps to the next rung that drops those terms, and
#'   otherwise it keeps the rung. 'protected_lrt' steps to the next rung for
#'   as long as the likelihood-ratio test of a rung against the next is not
#'   significant at alpha 0.2 (Matuschek et al., 2017), and 'no_reduction'
#'   keeps rung 0. No rule goes past the protected rung. Without a focal
#'   estimand, the plan has no rule, and the argument is ignored.
#' @param terminal The terminal state for when the protected rung fails:
#'   'no_confirmatory_model' or 'cluster_robust_cr2', which needs a
#'   linear mixed model with nested grouping factors and clusters on the
#'   factor that holds all the others. Without a focal estimand, the plan has no terminal
#'   state, and the argument is ignored.
#' @param outcome_access The highest tier at which the outcome had been read
#'   when the plan is made: 'T0' for a plan made outcome-blind, and 'T1' or
#'   'T2' for one made after outcome inspection, which the plan records.
#' @return The plan, invisibly, a named list in the form that
#'   [read_json_strict()] returns in the hashable profile, which
#'   [validate_plan()] accepts. Its members are `plan_version`, `created`,
#'   `language`, `versions`, `outcome_access`, `for_preregistration`,
#'   `design`, `design_plan_hash`, `ceiling`, `verdicts` and `bindings`, and
#'   `rule_evidence` when the plan has a stopping rule, as the
#'   [plan specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#plan-version-01)
#'   defines them. The design-plan hash covers `design` alone. Write the plan
#'   with `writeBin(canonical_bytes(plan, "hashable"), path)`.
#' @section Errors: A plan that cannot be built gives an error of class
#'   `mixedcheck_error` with one issue:
#'
#'   * The errors of [audit()] for its inputs.
#'   * The issues of a declaration with focal estimands that is not a minimal
#'     declaration.
#'   * E7315 for a formula without a random term.
#'   * E7320 for a fixed part that lacks the intercept or a term that the
#'     contrasts of a categorical predictor need, as `freq/prime` lacks
#'     `prime` and `0 + cond` the intercept. The plan codes every factor by
#'     its contrasts, so it would leave columns of such a model out.
#'   * E7314 for a focal estimand whose term is not a fixed term.
#'   * E7316 for the unit of a randomised assignment that is not a grouping
#'     factor of the formula, other than the declared observation unit when
#'     each row of the data is one member of it.
#'   * E7322 for a focal term whose columns are all 0 or depend on those of
#'     the other fixed effects, whatever their order. A warning names the
#'     columns that the engines leave out of a plan because they are 0 or
#'     depend on earlier ones.
#'   * E7311 for a protected term that cannot enter rung 0.
#'   * E7312 when the declaration protects no random term.
#'   * E7317 when no random intercept is identified.
#'   * E7313 when identifiability.gram_rank is not available.
#'   * E7309 for cluster_robust_cr2 without nested grouping factors, and
#'     E7321 for it with a family other than 'gaussian'.
#' @references Barr, D. J., Levy, R., Scheepers, C., & Tily, H. J. (2013).
#'   Random effects structure for confirmatory hypothesis testing: Keep it
#'   maximal. *Journal of Memory and Language, 68*(3), 255-278.
#'   \doi{10.1016/j.jml.2012.11.001}
#'
#'   Matuschek, H., Kliegl, R., Vasishth, S., Baayen, H., & Bates, D.
#'   (2017). Balancing Type I error and power in linear mixed models.
#'   *Journal of Memory and Language, 94*, 305-315.
#'   \doi{10.1016/j.jml.2017.01.001}
#' @family plans
#' @export
#' @examples
#' # Fixture Z05N of the pathology zoo: a slope of a predictor that varies
#' # within subjects.
#' fixture <- pathology_zoo("Z05N")
#' plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
#' plan$design_plan_hash
#' plan$design$family
#' cat(preregistration_text(plan))
design_plan <- function(data, formula, declaration = NULL, family = NULL, coding = NULL,
                        weights = NULL, sample_columns = NULL, rule = "localised_backoff",
                        terminal = "no_confirmatory_model", outcome_access = "T0") {
  if (!is_string(rule) || !rule %in% names(plan_rule_menu)) {
    stop("'rule' must be 'localised_backoff', 'protected_lrt' or 'no_reduction'.", call. = FALSE)
  }
  if (!is_string(terminal) || !terminal %in% plan_terminal_states) {
    stop("'terminal' must be 'no_confirmatory_model' or 'cluster_robust_cr2'.", call. = FALSE)
  }
  if (!is_string(outcome_access) || !outcome_access %in% tier_names) {
    stop("'outcome_access' must be 'T0', 'T1' or 'T2'.", call. = FALSE)
  }
  arguments <- audit_arguments(data, formula, family, coding, weights, sample_columns,
                               "T0", NULL, FALSE, NULL, "shareable", plan_key)
  if (!is.null(declaration)) {
    declaration <- validate_declaration(declaration)
  }
  focal <- focal_estimands(declaration)
  if (length(focal)) {
    validate_declaration(declaration, minimal = TRUE)
  }
  table <- run_data(data, declaration)$table
  declared_columns_present(declaration, table)
  check_declared_labels(declaration, table)
  check_observation_unit(declaration, table)
  check_declared_levels(declaration, table, plan = TRUE)
  base <- build_formula_ir(arguments$formula, declaration, table, arguments$coding,
                           arguments$weights, arguments$sample_columns)
  outcome_blind_columns(base, declaration)
  if (!length(base$random)) {
    raise_issue("E7315")
  }
  check_fixed_marginality(base)
  # Estimands of another declared outcome do not count for this model.
  counting <- Filter(function(estimand) {
    estimand_counts(declaration, estimand$index, base$response$variable)
  }, focal)
  if (length(focal) && !length(counting)) {
    warning(sprintf(paste0("No focal estimand of the declaration concerns the outcome '%s', so the ",
                           "plan is exploratory: it protects no random effect and has no stopping ",
                           "rule."), display_text(base$response$variable)), call. = FALSE)
  }
  focal <- counting
  family_class <- audit_family_class(arguments$family, base, declaration)
  family <- plan_family(arguments$family, base, declaration)
  # The coding with every categorical predictor of the fixed part frozen, and
  # the IR of the fixed part under it with the random intercept of each
  # grouping factor, whose fixed part every rung shares. The random slopes
  # that the caller wrote are ignored, with any variable that they alone read.
  coding <- frozen_coding(coding, base)
  setting <- list(declaration = declaration, table = table, family_class = family_class,
                  coding = coding_input(coding), raw_coding = coding,
                  weights = arguments$weights, sample_columns = arguments$sample_columns,
                  fixed_text = formula_fixed_text(arguments$formula),
                  response_text = formula_response_text(base))
  base <- rung_ir(intercepts_state(base), setting)
  setting$sample_columns <- c(arguments$sample_columns, ceiling_read_columns(base))
  base_run <- plan_run(base, setting)
  within <- varying_within(base_run, declaration)
  # The ceiling, its components and the protected set.
  ceiling_state <- ceiling_state(base, within)
  ceiling_ir <- rung_ir(ceiling_state, setting)
  protected <- if (length(focal)) {
    protected_components(base, declaration, focal, within, table)
  }
  dropped <- dropped_columns(base, base_run, focal)
  # Rung 0 and the terms left out of it.
  restricted <- identifiable_state(ceiling_state, setting)
  check_protected_entered(protected, restricted, base, base_run, setting)
  if (is.null(restricted$verdict)) {
    raise_issue("E7317")
  }
  if (!is.null(dropped)) {
    warning(dropped, call. = FALSE)
  }
  ladder <- ladder_states(restricted$state, protected, setting)
  rung_irs <- lapply(ladder$states, rung_ir, setting = setting)
  design <- list()
  if (!is.null(declaration)) {
    design$declaration_hash <- canonical_hash(declaration, "hashable")
  }
  design$family <- family
  design$ladder <- if (length(focal)) "protected" else "exploratory"
  design$rungs <- lapply(seq_along(rung_irs), function(i) {
    rung <- list(ir = ir_without_means(rung_irs[[i]]))
    if (i > 1L) {
      rung$step <- ladder$steps[[i]]
    }
    rung
  })
  if (length(focal)) {
    design$protected <- lapply(protected, function(component) {
      list(factor = component$factor, variables = as.list(component$variables),
           reason = component$reason)
    })
    design$rule <- plan_rule_menu[[rule]]
    design$terminal <- list(state = terminal)
    if (terminal == "cluster_robust_cr2") {
      # CR2 inference is defined here for the linear mixed models of lme4
      # (02-decisions.md, Q3).
      if (design$family$name != "gaussian") {
        raise_issue("E7321", list(family = design$family$name))
      }
      check_nested_factors(rung_irs[[1L]])
    }
  }
  design <- parse_json_bytes(canonical_bytes(design, "hashable"), "hashable")
  design_hash <- canonical_hash(design, "hashable")
  plan <- list(
    plan_version = "0.1.0",
    created = utc_timestamp(run_time()),
    language = "R",
    versions = c(list(package = getNamespaceVersion("mixedcheck")[[1L]]), spec_versions()),
    outcome_access = outcome_access,
    for_preregistration = FALSE
  )
  if (length(focal)) {
    plan$rule_evidence <- "simulated_conditions_only"
  }
  plan$design <- design
  plan$design_plan_hash <- design_hash
  plan$ceiling <- ceiling_section(data, ceiling_state, ceiling_ir, restricted, setting,
                                  arguments)
  plan$verdicts <- lapply(ladder$verdicts, function(verdict) list(value = verdict))
  plan$bindings <- plan_bindings(design, design_hash, colnames(base_run$x)[!base_run$x_kept])
  plan <- parse_json_bytes(canonical_bytes(plan, "hashable"), "hashable")
  validate_plan(plan)
}

# --- Inputs ---------------------------------------------------------------------

# The focal estimands of a declaration that do not count as absent, each with
# its position in /estimands, counted from 1, and the comparison forms of the
# variables of its term.
focal_estimands <- function(declaration) {
  estimands <- declaration[["estimands"]]
  found <- list()
  for (i in seq_along(estimands)) {
    entry <- path_pointer("estimands", i - 1L)
    pointers <- c(entry, paste0(entry, c("/term", "/focal")))
    if (any(vapply(pointers, declaration_inferred, NA, declaration = declaration))) {
      next
    }
    if (isFALSE(estimands[[i]][["focal"]])) {
      next
    }
    found[[length(found) + 1L]] <- list(
      index = i,
      variables = comparison_form(term_variables(estimands[[i]][["term"]]))
    )
  }
  found
}

# The default link of each family (documents.md, The design section).
family_links <- c(gaussian = "identity", binomial = "logit", poisson = "log",
                  negative_binomial = "log", beta = "logit", gamma = "inverse",
                  inverse_gaussian = "1/mu^2", cumulative = "logit")

# The family of a plan with its default link and its source: the family
# argument, with the source 'argument', or else the family that the declared
# measurement of the response implies, as the family class reads it
# (registry.md, Family classes), with the source 'declaration', or else
# gaussian, with the source 'default'.
plan_family <- function(family, ir, declaration) {
  source <- "argument"
  if (is.null(family)) {
    family <- switch(declared_measurement(ir, declaration) %||% "",
      binary = , binomial = "binomial",
      count = "poisson",
      ordinal = "cumulative",
      ""
    )
    source <- if (nzchar(family)) "declaration" else "default"
    if (!nzchar(family)) {
      family <- "gaussian"
    }
  }
  list(name = family, link = family_links[[family]], source = source)
}

# The coding argument, as the caller gives it, with frozen set to TRUE for
# every categorical predictor of the fixed part of the IR, since a plan
# freezes the coding of factors before it builds its ladder (02-decisions.md,
# Q3), and without the entries of predictors that the fixed part does not
# hold, which no rung reads.
frozen_coding <- function(coding, ir) {
  fixed <- unlist(lapply(ir$fixed$terms, function(t) {
    vapply(t$variables, function(v) v$variable, "")
  }))
  coding <- coding %||% list()
  coding <- coding[comparison_form(as.character(names(coding))) %in% fixed]
  keys <- comparison_form(as.character(names(coding)))
  for (name in intersect(names(ir$predictors), fixed)) {
    if (!identical(ir$predictors[[name]]$kind, "categorical")) {
      next
    }
    k <- match(name, keys)
    if (is.na(k)) {
      coding[[length(coding) + 1L]] <- list(frozen = TRUE)
      names(coding)[length(coding)] <- name
      keys <- c(keys, name)
    } else {
      entry <- coding[[k]]
      entry[["frozen"]] <- TRUE
      coding[[k]] <- entry
    }
  }
  coding
}

# E7320 for the first term of the fixed part, in term order, that needs the
# indicators of a categorical predictor (ir.md, Contrasts or indicators)
# because the fixed part lacks the term of its other variables or, for a
# predictor alone, the intercept. A plan freezes every factor, so it would
# code the predictor by its contrast there and lose columns of the model. A
# predictor that the caller froze has its contrast there already.
check_fixed_marginality <- function(ir) {
  terms <- lapply(ir$fixed$terms, function(t) vapply(t$variables, function(v) v$variable, ""))
  slopes <- terms[lengths(terms) > 0L]
  predictors <- lapply(ir$predictors, function(p) {
    p$frozen <- isTRUE(p$frozen)
    p
  })
  coding <- part_coding(length(slopes) < length(terms), slopes, predictors)
  for (i in seq_along(slopes)) {
    for (variable in names(coding[[i]])[coding[[i]] == "indicator"]) {
      others <- setdiff(slopes[[i]], variable)
      if (!any(vapply(terms, setequal, NA, others))) {
        raise_issue("E7320", list(
          missing = if (length(others)) paste0("the term '", term_name_of(others), "'") else
            "the intercept",
          variable = variable, term = term_name_of(slopes[[i]])
        ))
      }
    }
  }
  invisible()
}

# The text of the warning for the fixed-effects columns that the sequential
# rule drops from X, or NULL when it keeps them all. A focal term is judged by
# its columns placed after those of every term that does not hold all its
# variables, so that the order of the formula decides nothing: E7322 when none
# of them is kept, and the warning names the term when some are not.
dropped_columns <- function(ir, run, focal) {
  dropped <- !run$x_kept
  if (!any(dropped)) {
    return(NULL)
  }
  owner <- vapply(ir$fixed$columns, function(column) column$term + 1, 0)
  terms <- lapply(ir$fixed$terms, function(t) vapply(t$variables, function(v) v$variable, ""))
  names <- vapply(ir$fixed$terms, function(t) t$name, "")
  lost <- character(0)
  for (estimand in focal) {
    term <- which(vapply(terms, setequal, NA, estimand$variables))[1L]
    holds <- which(vapply(terms, function(v) all(estimand$variables %in% v), NA))
    others <- which(!owner %in% holds)
    own <- which(owner == term)
    kept <- sequential_rule(run$x[, c(others, own), drop = FALSE])[length(others) + seq_along(own)]
    if (!any(kept)) {
      raise_issue("E7322", list(term = names[term]))
    }
    if (!all(kept)) {
      lost <- union(lost, names[term])
    }
  }
  # The names come last, because R cuts a long warning.
  paste0("The engines fit every rung without the columns of the fixed part that are 0 in every ",
         "row of the design sample or depend on earlier columns, and the coefficients of any ",
         "columns on which they depend include their effects.",
         if (length(lost)) {
           paste0(" Focal terms with columns that are 0 in every row or depend on the other ",
                  "fixed effects: ", names_text(lost), ".")
         },
         " Columns left out: ", names_text(run$x_columns[dropped]), ".")
}

# The columns that the ceiling reads other than the response and its trials:
# the predictors, the grouping variables, the offsets and the weights. Every
# rung names them as sample columns (ir.md, Samples).
ceiling_read_columns <- function(ir) {
  unique(c(
    as.character(names(ir$predictors)),
    as.character(unlist(lapply(ir$random, function(term) term$grouping))),
    vapply(ir$offsets, function(o) o$variable, ""),
    ir$weights$variable
  ))
}

# The text of the fixed part and the offsets of a formula, cut from the
# formula between the summands that are not random terms, with their signs,
# so that every rung writes the fixed part as the caller wrote it and its
# terms keep the order of their variables (ir.md, Order of terms and
# variables).
formula_fixed_text <- function(formula) {
  tree <- formula_tree(formula)
  bytes <- charToRaw(enc2utf8(formula))
  summands <- tree$rhs$summands
  starts <- vapply(summands, function(s) s$sign_at %||% s$expr$start, 0L)
  ends <- c(starts[-1L], length(bytes))
  kept <- !vapply(summands, function(s) formula_is_random(s$expr), NA)
  pieces <- vapply(which(kept), function(i) {
    text <- rawToChar(bytes[(starts[i] + 1L):ends[i]])
    Encoding(text) <- "UTF-8"
    trimws(text)
  }, "")
  paste(pieces, collapse = " ")
}

# The response as a formula writes it, or '' for a one-sided formula.
formula_response_text <- function(ir) {
  response <- ir$response
  if (is.null(response)) {
    return("")
  }
  text <- formula_variable_text(response$variable)
  if (identical(response$transform, "log")) paste0("log(", text, ")") else text
}

# --- Runs and verdicts --------------------------------------------------------------

# The run of an IR whose checks a plan reads: the design sample, X and Z.
plan_run <- function(ir, setting) {
  model <- design_model(ir, setting$table, analysis = FALSE)
  if (!length(model$design)) {
    raise_issue("E7007", list(sample = "design"))
  }
  built <- design_build(ir, model, setting$table)
  new_run(setting$declaration, setting$table, ir, setting$family_class, "T0", model, built)
}

# The verdict of identifiability.gram_rank for an IR, or E7313 when the
# check is not available.
identifiability_verdict <- function(ir, setting) {
  run <- plan_run(ir, setting)
  entry <- registry_entries_by_id()[["identifiability.gram_rank"]]
  result <- audit_check_identifiability_gram_rank(run, entry, list(empty_object()))
  if (inherits(result, "mixedcheck_check_unavailable")) {
    raise_issue("E7313", list(parameter = result$detail))
  }
  result[[1L]]$statistics$verdict
}

# Whether each predictor varies within each grouping factor of the run: a
# list by factor of logical vectors named by predictor. A declared level of
# an assignment of the predictor to the unit of the factor decides, and
# otherwise the predictor varies unless it is constant within the levels
# with the parameter agreement of structure.within_between (registry.md,
# Terms).
varying_within <- function(run, declaration) {
  agreement <- agreement_fraction(registry_entries_by_id()[["structure.within_between"]])
  predictors <- as.character(names(run$ir$predictors))
  declared <- declared_levels(declaration)
  found <- lapply(names(run$factors), function(factor) {
    levels <- factor_levels(run, factor)$code
    keys <- factor_keys(run, factor)
    vapply(predictors, function(name) {
      for (level in declared) {
        if (level$column == name && unit_is_factor(declaration, level$unit, keys)) {
          return(level$level == "within_unit")
        }
      }
      values <- value_codes(run, name, rows = run$design)
      !pooled_constancy(levels, values, agreement)$constant
    }, NA)
  })
  names(found) <- names(run$factors)
  found
}

# The declared levels of the assignments that do not count as absent, each
# with the comparison form of its column and the name of its unit.
declared_levels <- function(declaration) {
  assignment <- declaration[["assignment"]]
  found <- list()
  for (element in assignment_elements(declaration)) {
    i <- which(vapply(assignment, function(a) identical(a[["column"]], element$column), NA))[1L]
    level <- assignment[[i]][["level"]]
    if (is.null(level) ||
        declaration_inferred(declaration, path_pointer("assignment", i - 1L, "level"))) {
      next
    }
    found[[length(found) + 1L]] <- list(
      column = comparison_form(element$column), level = level, unit = element$unit
    )
  }
  found
}

# --- The ceiling and the protected set ---------------------------------------------

# The state of a rung: for each grouping factor of the IR, in its order, its
# name, whether it has its random intercept, the names of its slope terms in
# the order of the fixed part, whether they are correlated with each other
# and the intercept, and the names of the categorical variables whose slopes
# are complex random intercepts (1 | g:f). intercepts_state() gives each
# factor its random intercept alone, and ceiling_state() the slopes of the
# ceiling as well.
intercepts_state <- function(ir) {
  first <- !duplicated(vapply(ir$random, function(term) term$factor, ""))
  lapply(ir$random[first], function(term) {
    list(factor = term$factor, intercept = TRUE, slopes = character(0),
         slope_variables = list(), correlated = TRUE, complex = character(0))
  })
}

ceiling_state <- function(ir, within) {
  first <- !duplicated(vapply(ir$random, function(term) term$factor, ""))
  lapply(ir$random[first], function(term) {
    varying <- within[[match(term$factor, names(within))]]
    slopes <- Filter(function(t) {
      variables <- vapply(t$variables, function(v) v$variable, "")
      length(variables) > 0L && all(varying[match(variables, names(varying))])
    }, ir$fixed$terms)
    list(factor = term$factor, intercept = TRUE,
         slopes = vapply(slopes, function(t) t$name, ""),
         slope_variables = lapply(slopes, function(t) vapply(t$variables, function(v) v$variable, "")),
         correlated = TRUE, complex = character(0))
  })
}

# The protected components (02-decisions.md, Q3, and documents.md, The
# design section), in the order of the grouping factors of the IR: the
# random intercept of each factor that is a declared unit, then the slopes
# that focal estimands protect, in the order of the estimands.
protected_components <- function(ir, declaration, focal, within, table) {
  units <- declared_units(declaration)
  randomised <- randomisation_units(declaration, table)
  factor_columns <- lapply(within, function(x) NULL)
  first <- !duplicated(vapply(ir$random, function(term) term$factor, ""))
  for (term in ir$random[first]) {
    factor_columns[[match(term$factor, names(within))]] <- unlist(term$grouping)
  }
  unit_of <- function(columns) {
    for (name in names(units)) {
      if (unit_is_factor(declaration, name, columns)) {
        return(name)
      }
    }
    NULL
  }
  for (unit in randomised) {
    if (!any(vapply(factor_columns, function(x) unit_is_factor(declaration, unit$name, x), NA))) {
      raise_issue("E7316", pointer = path_pointer("assignment", unit$index - 1L, "unit"))
    }
  }
  fixed_terms <- lapply(ir$fixed$terms, function(t) vapply(t$variables, function(v) v$variable, ""))
  term_names <- vapply(ir$fixed$terms, function(t) t$name, "")
  components <- list()
  add <- function(factor, variables, reason) {
    for (c in components) {
      if (c$factor == factor && setequal(c$variables, variables)) {
        return(invisible())
      }
    }
    components[[length(components) + 1L]] <<- list(factor = factor, variables = variables,
                                                   reason = reason)
  }
  # The grouping factors that are declared units, whose slopes focal
  # estimands protect, since Q3 protects by-unit slopes.
  unit_factors <- character(0)
  for (factor in names(within)) {
    unit <- unit_of(factor_columns[[match(factor, names(within))]])
    if (!is.null(unit)) {
      unit_factors <- c(unit_factors, factor)
      add(factor, character(0),
          if (unit %in% vapply(randomised, function(u) u$name, "")) "randomisation_unit"
          else "replication_unit")
    }
  }
  for (estimand in focal) {
    t <- which(vapply(fixed_terms, function(v) setequal(v, estimand$variables), NA))
    if (!length(t)) {
      raise_issue("E7314", pointer = path_pointer("estimands", estimand$index - 1L, "term"))
    }
    variables <- fixed_terms[[t]]
    for (factor in unit_factors) {
      varying <- within[[factor]]
      inside <- variables[varying[match(variables, names(varying))]]
      if (!length(inside)) {
        next
      }
      reason <- if (length(inside) < length(variables)) {
        "cross_level_interaction_slope"
      } else if (length(variables) == 1L) {
        "focal_slope"
      } else {
        "focal_interaction_slope"
      }
      slope <- which(vapply(fixed_terms, function(v) setequal(v, inside), NA))
      if (!length(slope)) {
        raise_issue("E7311", list(term = term_name_of(inside), factor = factor,
                                  reason = "the fixed part has no term of its variables"))
      }
      add(factor, fixed_terms[[slope]], reason)
    }
  }
  if (!length(components)) {
    raise_issue("E7312")
  }
  components
}

# Whether a grouping factor with the given columns is a declared unit: its
# columns are the label columns of the unit, or those together with the
# columns of the units that it is nested in, as (1 | school/class) writes a
# unit class nested in school whatever its id_scope.
unit_is_factor <- function(declaration, name, columns) {
  if (setequal(unit_label_columns(declaration, name), columns)) {
    return(TRUE)
  }
  units <- declared_units(declaration)
  unit <- units[[name]]
  chain <- character(0)
  while (!is.null(unit)) {
    chain <- c(chain, comparison_form(as.character(unlist(unit[["columns"]]))))
    unit <- unit_parent(declaration, unit)
  }
  setequal(chain, columns)
}

# The units of the randomised assignments that do not count as absent, by
# name, each with the position of its first assignment, counted from 1,
# other than the declared observation unit when each row is one member of it,
# so that it has no random intercept.
randomisation_units <- function(declaration, table) {
  assignment <- declaration[["assignment"]]
  observation <- observation_unit(declaration)
  if (!is.null(observation) && !unit_of_rows(declaration, table, observation)) {
    observation <- NULL
  }
  found <- list()
  for (i in seq_along(assignment)) {
    a <- assignment[[i]]
    entry <- path_pointer("assignment", i - 1L)
    pointers <- c(entry, paste0(entry, c("/unit", "/randomised")))
    if (!isTRUE(a[["randomised"]]) ||
        any(vapply(pointers, declaration_inferred, NA, declaration = declaration)) ||
        is.null(named_member(declared_units(declaration), a[["unit"]])) ||
        identical(a[["unit"]], observation) ||
        a[["unit"]] %in% vapply(found, function(u) u$name, "")) {
      next
    }
    found[[length(found) + 1L]] <- list(name = a[["unit"]], index = i)
  }
  found
}

# --- Rung 0 ---------------------------------------------------------------------------

# Rung 0 (02-decisions.md, Q3): the ceiling restricted to identifiable
# terms. The random intercepts are added one at a time in the order of the
# factors, then the slopes of each factor in turn, and each is kept when the
# model with it is identified. Returns the state, the verdict of rung 0 and
# the random terms left out, each with its factor and its name as a random
# term of its own.
identifiable_state <- function(state, setting) {
  current <- lapply(state, function(s) {
    s$intercept <- FALSE
    s$slopes <- character(0)
    s$slope_variables <- list()
    s
  })
  excluded <- list()
  verdict <- NULL
  identified <- function(candidate) {
    found <- identifiability_verdict(rung_ir(candidate, setting), setting)
    if (found == "not_identified") NULL else found
  }
  for (f in seq_along(state)) {
    candidate <- current
    candidate[[f]]$intercept <- TRUE
    found <- identified(candidate)
    if (is.null(found)) {
      excluded[[length(excluded) + 1L]] <- list(
        factor = state[[f]]$factor,
        term = random_term_name(TRUE, state[[f]]$slopes, state[[f]]$factor)
      )
    } else {
      current <- candidate
      verdict <- found
    }
  }
  for (f in seq_along(state)) {
    if (!current[[f]]$intercept) {
      next
    }
    for (k in seq_along(state[[f]]$slopes)) {
      candidate <- current
      candidate[[f]]$slopes <- c(candidate[[f]]$slopes, state[[f]]$slopes[k])
      candidate[[f]]$slope_variables <- c(candidate[[f]]$slope_variables,
                                          state[[f]]$slope_variables[k])
      found <- identified(candidate)
      if (is.null(found)) {
        excluded[[length(excluded) + 1L]] <- list(
          factor = state[[f]]$factor,
          term = random_term_name(FALSE, state[[f]]$slopes[k], state[[f]]$factor)
        )
      } else {
        current <- candidate
        verdict <- found
      }
    }
  }
  list(state = current, verdict = verdict, excluded = excluded)
}

# E7311 for the first protected component that rung 0 lacks. The reason names
# the first category or combination of levels of its categorical variables
# without rows in the design sample, since no coding of the term then keeps
# all its columns, and says so when the table has such rows. Otherwise it names the first grouping factor without whose
# random effects the design would identify the component, as subject:cond is
# for a slope of cond by subject.
check_protected_entered <- function(protected, restricted, base, base_run, setting) {
  beside <- function(component) {
    state <- restricted$state
    f <- match(component$factor, vapply(state, function(x) x$factor, ""))
    state[[f]]$intercept <- TRUE
    if (length(component$variables)) {
      state[[f]]$slopes <- c(state[[f]]$slopes, term_name_of(component$variables))
      state[[f]]$slope_variables <- c(state[[f]]$slope_variables, list(component$variables))
    }
    for (g in setdiff(which(vapply(state, function(x) x$intercept, NA)), f)) {
      verdict <- identifiability_verdict(rung_ir(state[-g], setting), setting)
      if (verdict != "not_identified") {
        return(state[[g]]$factor)
      }
    }
    NULL
  }
  for (component in protected) {
    s <- restricted$state[[match(component$factor, vapply(restricted$state, function(x) x$factor, ""))]]
    present <- if (!length(component$variables)) {
      s$intercept
    } else {
      any(vapply(s$slope_variables, function(v) setequal(v, component$variables), NA))
    }
    if (!present) {
      reason <- absent_levels(component$variables, base, base_run)
      if (is.null(reason)) {
        other <- beside(component)
        reason <- if (is.null(other)) {
          "the design does not identify it"
        } else {
          paste0("the design identifies it only without the random effects of '",
                 display_text(other), "'")
        }
      }
      raise_issue("E7311", list(term = if (length(component$variables))
                                  term_name_of(component$variables) else "1",
                                factor = component$factor,
                                reason = reason))
    }
  }
  invisible()
}

# The reason of E7311 for the first category without rows in the design
# sample among those of the categorical variables given, in their order, or
# else for the first combination of their levels without rows, in which the
# levels of the last variable change fastest. NULL when each has rows. When
# the table has rows of it, each lacks a value that the model reads, and the
# reason names the columns that all of them lack.
absent_levels <- function(variables, ir, run) {
  of_level <- function(variable, level) {
    values <- run$table$values[[match(variable, run$table$keys)]]
    which((if (is.character(level)) comparison_form(values) else values) == level)
  }
  incomplete <- function(rows, which) {
    read <- unique(c(ceiling_read_columns(ir), as.character(unlist(ir$sample_columns))))
    lacking <- read[vapply(read, function(key) {
      all(run$table$missing[[match(key, run$table$keys)]][rows])
    }, NA)]
    paste("every row", which, "lacks a value of",
          if (length(lacking)) names_text(lacking) else "a column that the model reads")
  }
  kinds <- vapply(variables, function(v) named_member(ir$predictors, v)$kind, "")
  variables <- variables[kinds == "categorical"]
  codes <- numeric(length(run$design))
  levels <- list()
  for (variable in variables) {
    own <- unlist(named_member(ir$predictors, variable)$levels)
    values <- run$table$values[[match(variable, run$table$keys)]][run$design]
    position <- match(if (is.character(own)) comparison_form(values) else values, own)
    empty <- setdiff(seq_along(own), position)
    if (length(empty)) {
      level <- own[empty[1L]]
      text <- sprintf("the category '%s' of '%s'", display_text(level_label(level)),
                      display_text(variable))
      rows <- of_level(variable, level)
      return(if (length(rows)) incomplete(rows, paste("of", text)) else
        paste(text, "has no rows: drop it"))
    }
    codes <- codes * length(own) + position - 1
    levels[[variable]] <- own
  }
  total <- prod(lengths(levels))
  present <- unique(codes)
  absent <- setdiff(seq_len(min(total, length(present) + 1)) - 1, present)
  if (!length(variables) || !length(absent)) {
    return(NULL)
  }
  code <- absent[1L]
  parts <- character(0)
  rows <- seq_len(run$table$rows)
  for (variable in rev(variables)) {
    k <- length(levels[[variable]])
    level <- levels[[variable]][code %% k + 1]
    parts <- c(sprintf("'%s' of '%s'", display_text(level_label(level)), display_text(variable)),
               parts)
    rows <- intersect(rows, of_level(variable, level))
    code <- code %/% k
  }
  text <- paste(parts, collapse = " with ")
  if (length(rows)) {
    return(incomplete(rows, paste("that combines", text)))
  }
  paste0("no row combines ", text, ": recode the combinations of levels that have rows as one ",
         "factor")
}

# --- The ladder -------------------------------------------------------------------

# The ladder from rung 0 (02-decisions.md, Q3, and documents.md, The design
# section): the states of its rungs, the step that leads to each rung after
# the first and the verdict of each. Correlations are simplified first, one
# grouping factor at a time: each categorical slope of three or more levels
# becomes complex random intercepts, then the rest of the block becomes
# uncorrelated. The unprotected slopes are then dropped, higher-order terms
# first and, among terms of one order, by factor and from the last term back,
# and last the unprotected random intercepts of factors without slopes. An
# exploratory ladder protects nothing but keeps every random intercept. A
# candidate rung that is not identified is left out and the ladder continues
# from the rung before it.
ladder_states <- function(state, protected, setting) {
  states <- list(state)
  steps <- list(NULL)
  verdicts <- c(identifiability_verdict(rung_ir(state, setting), setting))
  try_step <- function(candidate, step) {
    verdict <- identifiability_verdict(rung_ir(candidate, setting), setting)
    if (verdict == "not_identified") {
      return(FALSE)
    }
    states[[length(states) + 1L]] <<- candidate
    steps[[length(steps) + 1L]] <<- step
    verdicts <<- c(verdicts, verdict)
    TRUE
  }
  predictors <- rung_ir(state, setting)$predictors
  levels_of <- function(variables) {
    if (length(variables) != 1L) {
      return(0L)
    }
    info <- named_member(predictors, variables)
    if (identical(info$kind, "categorical")) length(info$levels) else 0L
  }
  for (f in seq_along(state)) {
    for (slope in state[[f]]$slopes) {
      current <- states[[length(states)]]
      k <- match(slope, current[[f]]$slopes)
      if (is.na(k) || levels_of(current[[f]]$slope_variables[[k]]) < 3L) {
        next
      }
      candidate <- current
      candidate[[f]]$slopes <- current[[f]]$slopes[-k]
      candidate[[f]]$slope_variables <- current[[f]]$slope_variables[-k]
      candidate[[f]]$complex <- c(current[[f]]$complex, slope)
      try_step(candidate, list(kind = "complex_intercepts", factor = current[[f]]$factor,
                               terms = list(block_name(current[[f]]))))
    }
    current <- states[[length(states)]]
    s <- current[[f]]
    if (s$correlated && block_columns(s, predictors) >= 2L) {
      candidate <- current
      candidate[[f]]$correlated <- FALSE
      try_step(candidate, list(kind = "decorrelate", factor = s$factor,
                               terms = list(block_name(s))))
    }
  }
  # Variances, in the order of the drops.
  protects <- function(factor, variables) {
    any(vapply(protected, function(c) c$factor == factor && setequal(c$variables, variables), NA))
  }
  repeat {
    current <- states[[length(states)]]
    drops <- droppable(current, protected, protects, exploratory = is.null(protected))
    done <- TRUE
    for (drop in drops) {
      candidate <- current
      step <- apply_drop(candidate, drop, rung_ir(current, setting))
      if (try_step(step$state, step$step)) {
        done <- FALSE
        break
      }
    }
    if (done) {
      break
    }
  }
  list(states = states, steps = steps, verdicts = verdicts)
}

# The number of columns of the correlated block of a factor: one for the
# intercept, one for each numeric slope and one for each contrast column.
block_columns <- function(s, predictors) {
  count <- as.integer(s$intercept)
  for (variables in s$slope_variables) {
    width <- 1L
    for (v in variables) {
      info <- named_member(predictors, v)
      if (identical(info$kind, "categorical")) {
        width <- width * (length(info$levels) - 1L)
      }
    }
    count <- count + width
  }
  count
}

# The name of the block of a factor as one random term, as ir.md names it.
block_name <- function(s) {
  random_term_name(s$intercept, s$slopes, s$factor)
}

# The drops that a state allows, in the order in which the ladder tries
# them: unprotected slopes and complex random intercepts, by order of term,
# highest first, then by factor and from the last term back, and then the
# unprotected random intercepts of factors with nothing else left, by
# factor. An exploratory ladder keeps every random intercept.
droppable <- function(state, protected, protects, exploratory) {
  candidates <- list()
  for (f in seq_along(state)) {
    s <- state[[f]]
    for (k in rev(seq_along(s$slopes))) {
      if (!protects(s$factor, s$slope_variables[[k]])) {
        candidates[[length(candidates) + 1L]] <- list(
          kind = "slope", f = f, k = k, order = length(s$slope_variables[[k]]))
      }
    }
    for (k in rev(seq_along(s$complex))) {
      variable <- complex_variable(s, k)
      if (!protects(s$factor, variable)) {
        candidates[[length(candidates) + 1L]] <- list(kind = "complex", f = f, k = k, order = 1L)
      }
    }
  }
  if (length(candidates)) {
    order <- order(-vapply(candidates, function(c) c$order, 0L), method = "radix")
    candidates <- candidates[order]
  }
  if (!exploratory) {
    for (f in seq_along(state)) {
      s <- state[[f]]
      if (s$intercept && !length(s$slopes) && !length(s$complex) &&
          !protects(s$factor, character(0))) {
        candidates[[length(candidates) + 1L]] <- list(kind = "intercept", f = f, k = 0L, order = 0L)
      }
    }
  }
  candidates
}

# The variable of the k-th complex random intercept of a factor.
complex_variable <- function(s, k) {
  term_variables(s$complex[k])
}

# Applies a drop to a state: the new state and the step, which names the
# random terms of the rung before that the drop removes.
apply_drop <- function(state, drop, ir) {
  s <- state[[drop$f]]
  random_names <- vapply(ir$random, function(t) t$name, "")
  random_factors <- vapply(ir$random, function(t) t$factor, "")
  if (drop$kind == "slope") {
    variables <- s$slope_variables[[drop$k]]
    if (s$correlated) {
      factor <- s$factor
      terms <- block_name(s)
    } else {
      # The uncorrelated terms of the slope: one, or one for each column of
      # a frozen factor that '||' has split.
      factor <- s$factor
      terms <- random_names[random_factors == factor & vapply(ir$random, function(t) {
        length(t$terms) == 1L && !random_term_has_intercept(t) &&
          setequal(vapply(t$terms[[1L]]$variables, function(v) v$variable, ""), variables)
      }, NA)]
    }
    s$slopes <- s$slopes[-drop$k]
    s$slope_variables <- s$slope_variables[-drop$k]
  } else if (drop$kind == "complex") {
    factor <- complex_factor(s, drop$k)
    terms <- paste0("1 | ", factor)
    s$complex <- s$complex[-drop$k]
  } else {
    factor <- s$factor
    terms <- paste0("1 | ", factor)
    s$intercept <- FALSE
  }
  state[[drop$f]] <- s
  list(state = state, step = list(kind = "drop_terms", factor = factor, terms = as.list(terms)))
}

# The name of the grouping factor of the k-th complex random intercept of a
# factor, its variables followed by the categorical variable.
complex_factor <- function(s, k) {
  paste0(s$factor, ":", s$complex[k])
}

# --- IRs of rungs -------------------------------------------------------------------

# The formula of a state: the response, the fixed part as the caller wrote
# it and, for each grouping factor, its block, written with '||' once it is
# uncorrelated, and its complex random intercepts.
rung_formula <- function(state, setting) {
  random <- character(0)
  for (s in state) {
    parts <- s$slopes
    if (s$intercept || length(parts)) {
      lhs <- paste(c(if (s$intercept) "1" else "0", parts), collapse = " + ")
      bar <- if (!s$correlated && length(parts)) " || " else " | "
      random <- c(random, paste0("(", lhs, bar, s$factor, ")"))
    }
    for (k in seq_along(s$complex)) {
      random <- c(random, paste0("(1 | ", complex_factor(s, k), ")"))
    }
  }
  rhs <- paste(c(if (nzchar(setting$fixed_text)) setting$fixed_text, random), collapse = " + ")
  paste(setting$response_text, "~", rhs)
}

# The IR of a state, built from its formula with the frozen coding and the
# sample columns of the ceiling.
rung_ir <- function(state, setting) {
  build_formula_ir(rung_formula(state, setting), setting$declaration, setting$table,
                   setting$coding, setting$weights, setting$sample_columns)
}

# E7309 when rung 0 has no grouping factor whose columns every other
# grouping factor includes.
check_nested_factors <- function(ir) {
  groupings <- lapply(ir$random, function(term) unlist(term$grouping))
  nested <- any(vapply(groupings, function(outer) {
    all(vapply(groupings, function(g) all(outer %in% g), NA))
  }, NA))
  if (!nested) {
    raise_issue("E7309", pointer = "/design/terminal/state")
  }
  invisible()
}

# --- The ceiling section ---------------------------------------------------------------

# The ceiling of the plan (documents.md, Ceiling, verdicts and counts): its
# IR, its verdict, the random terms left out of rung 0 and, for each
# grouping factor, the counts that a shareable audit of the ceiling writes.
ceiling_section <- function(data, state, ir, restricted, setting, arguments) {
  verdict <- identifiability_verdict(ir, setting)
  # The audit reads the same data and declaration, so its warnings are those
  # that the plan has given.
  results <- suppressWarnings(
    audit(data, rung_formula(state, setting), setting$declaration, family = arguments$family,
          coding = setting$raw_coding, weights = arguments$weights,
          sample_columns = setting$sample_columns, key = plan_key)
  )
  findings <- results$document$findings
  find <- function(check, scope) {
    for (finding in findings) {
      if (identical(finding$check, check) && identical(finding$scope[names(scope)], scope)) {
        return(finding)
      }
    }
    internal_error(sprintf("the audit of the ceiling has no finding of %s.", check))
  }
  min_count <- read_registry()[["privacy"]][["min_count"]]
  factors <- lapply(ir$random, function(term) {
    budget <- find("identifiability.df_budget", list(factor = term$factor))
    dimension <- find("identifiability.levels_vs_dimension",
                      list(factor = term$factor, term = term$name))
    list(
      factor = term$factor,
      levels = plan_count(budget, "levels", min_count),
      df_budget = plan_count(budget, "budget", min_count),
      terms = list(list(term = term$name,
                        informative_groups = plan_count(dimension, "informative_levels",
                                                        min_count)))
    )
  })
  section <- list(ir = ir_without_means(ir), verdict = list(value = verdict), factors = factors)
  if (length(restricted$excluded)) {
    section$excluded <- restricted$excluded
  }
  section
}

# A count of a shareable finding as a plan writes it: the value, {"below": k}
# for a person count that the filter suppressed below k, and
# {"suppressed": detail} for one that it suppressed by another rule or with
# the whole finding.
plan_count <- function(finding, name, min_count) {
  statistic <- finding$statistics[[name]]
  if (!is.null(statistic) && !is.null(statistic$value)) {
    return(statistic$value)
  }
  detail <- if (is.null(statistic)) {
    finding$status$availability$detail
  } else {
    statistic$availability$detail
  }
  detail <- detail %||% "secondary"
  if (identical(detail, "min_count") && !is.null(statistic)) {
    return(list(below = min_count))
  }
  if (identical(detail, "min_count")) {
    detail <- "min_count_rule"
  }
  if (!detail %in% c("dominance", "min_count_rule", "secondary")) {
    detail <- "secondary"
  }
  list(suppressed = detail)
}

# --- The execution bindings ---------------------------------------------------------------

# The execution bindings of a plan in R (documents.md, The plan builder): the
# binding for lme4 and then the one for brms, each when its engine is
# installed. lme4 drops the fixed-effects columns that depend on others by
# itself, whereas brms keeps them and gives them flat priors, so the brms
# encodings leave out the `aliased` columns, those that the sequential rule
# drops from X.
plan_bindings <- function(design, design_hash, aliased = character(0)) {
  bindings <- list()
  if (engine_installed("lme4")) {
    bindings[[length(bindings) + 1L]] <- lme4_binding(design, design_hash,
                                                      engine_version("lme4"))
  }
  if (engine_installed("brms")) {
    design$rungs <- lapply(design$rungs, function(rung) {
      rung$ir$fixed$columns <- Filter(function(c) !c$name %in% aliased, rung$ir$fixed$columns)
      rung
    })
    bindings[[length(bindings) + 1L]] <- brms_binding(design, design_hash,
                                                      engine_version("brms"))
  }
  bindings
}

# Whether an engine is installed, found without loading its namespace: a
# binding needs only the engine's version, and loading brms would load Stan,
# which takes seconds and much memory. A function of its own so that the
# tests can take either branch.
engine_installed <- function(package) {
  nzchar(system.file(package = package))
}

# The version of an installed engine, a function of its own so that the
# tests can give an engine that is not installed a version.
engine_version <- function(package) {
  utils::packageDescription(package)[["Version"]]
}

# A binding with its hash, the binding read back in the hashable profile.
hashed_binding <- function(binding) {
  binding <- parse_json_bytes(canonical_bytes(binding, "hashable"), "hashable")
  list(binding = binding, hash = canonical_hash(binding, "hashable"))
}

# The lme4 function that fits each family that lme4 fits (documents.md, The
# plan builder), and the R family that glmer is called with, with the plan's
# link. lmer and glmer.nb take no family argument.
lme4_functions <- c(gaussian = "lmer", binomial = "glmer", poisson = "glmer", gamma = "glmer",
                    inverse_gaussian = "glmer", negative_binomial = "glmer.nb")
lme4_families <- c(binomial = "binomial", poisson = "poisson", gamma = "Gamma",
                   inverse_gaussian = "inverse.gaussian")

# The execution binding of the plan for lme4 (documents.md, Execution
# bindings), with the version of lme4: the function that fits the family
# with its family argument, the optimisers in order of use, the second
# serving as the restart, and the formula of each rung over columns named
# as the IR names the columns of X, which hold the values of X, so that
# frozen factors and centred predictors enter as the plan codes them. lme4
# fits neither the beta nor the cumulative family, so for these the binding
# has no function and every rung is not available. No rung is available
# either when the response has trials and the family is not binomial, since
# lme4 refuses a response of two columns for every other family.
lme4_binding <- function(design, design_hash, version) {
  fit <- lme4_functions[design$family$name]
  response <- design$rungs[[1L]]$ir$response
  expressible <- !is.na(fit) && (is.null(response$trials) || design$family$name == "binomial")
  family_name <- lme4_families[design$family$name]
  binding <- list(
    design_plan_hash = design_hash,
    language = "R",
    engine = list(name = "lme4", version = version),
    optimisers = lme4_binding_optimisers(design$family$name),
    rungs = lapply(design$rungs, function(rung) {
      if (!expressible) {
        list(availability = list(value = "not_available", reason = "not_expressible",
                                 detail = "lme4"))
      } else {
        list(availability = list(value = "available"), encoding = lme4_encoding(rung$ir))
      }
    })
  )
  if (!is.na(fit)) {
    binding[["function"]] <- unname(fit)
  }
  if (!is.na(family_name)) {
    binding$family_call <- paste0(family_name, "(link = \"", design$family$link, "\")")
  }
  hashed_binding(binding)
}

# The optimisers of the lme4 binding of a plan of a family. Their settings
# are written for the Gaussian family, whose plans plan_walk() runs, and stay
# empty for the others, which glmer() fits in two stages with defaults of
# its own.
lme4_binding_optimisers <- function(family) {
  if (family == "gaussian") {
    return(lme4_optimisers)
  }
  lapply(lme4_optimisers, function(optimiser) {
    list(name = optimiser$name, settings = empty_object())
  })
}

# The lme4 formula of an IR over columns named as its columns: the response,
# the columns of X, the offsets and each random term with its columns. The
# left-hand side is the response, its logarithm for the transform 'log', the
# events and the failures for a response with trials and the indicator of
# the event for a response with an event level. The weights are not written,
# since lme4 takes them as the argument weights of the function that the
# binding names. name(column, kind) writes the name of a column of the kind
# 'column', 'offset', 'grouping' or 'response', and random_name(t, column),
# when given, that of a column of random term t. plan_walk() gives both, to
# fit a frame whose columns it has renamed.
lme4_encoding <- function(ir, name = lme4_name, random_name = NULL) {
  response <- ir$response
  lhs <- if (is.null(response)) "" else {
    column <- name(response$variable, "response")
    if (response$transform == "log") {
      paste0("log(", column, ") ")
    } else if (!is.null(response$trials)) {
      paste0("cbind(", column, ", ", name(response$trials, "response"), " - ", column, ") ")
    } else if (!is.null(response$event_level)) {
      paste0("I(", column, " == ", r_literal(response$event_level), ") ")
    } else {
      paste0(column, " ")
    }
  }
  paste0(lhs, "~ ", encoding_terms(ir, name, random_name))
}

# The right-hand side of the formula of an IR for an engine, each name
# written by write(name, kind) for the kinds of lme4_encoding(): the columns
# of X, the offsets and each random term with its columns, written by
# random_name(t, column) when it is given, and its grouping variables.
encoding_terms <- function(ir, write, random_name = NULL) {
  columns_text <- function(columns, write_column = function(column) write(column, "column")) {
    if (length(columns) && columns[1L] == "(Intercept)") {
      c("1", vapply(columns[-1L], write_column, "", USE.NAMES = FALSE))
    } else {
      c("0", vapply(columns, write_column, "", USE.NAMES = FALSE))
    }
  }
  fixed <- columns_text(vapply(ir$fixed$columns, function(c) c$name, ""))
  offsets <- vapply(ir$offsets, function(o) {
    column <- write(o$variable, "offset")
    paste0("offset(", if (o$transform == "log") paste0("log(", column, ")") else column, ")")
  }, "")
  random <- vapply(seq_along(ir$random), function(t) {
    term <- ir$random[[t]]
    columns <- vapply(term$columns, function(c) c$name, "")
    lhs <- if (is.null(random_name)) {
      columns_text(columns)
    } else {
      columns_text(columns, function(column) random_name(t, column))
    }
    grouping <- paste(vapply(unlist(term$grouping), write, "", kind = "grouping",
                             USE.NAMES = FALSE),
                      collapse = ":")
    paste0("(", paste(lhs, collapse = " + "), " | ", grouping, ")")
  }, "")
  paste(c(fixed, offsets, random), collapse = " + ")
}

# The brms family of each family of a plan, called with the plan's link, a
# binomial response without trials taking bernoulli (documents.md, The plan
# builder).
brms_families <- c(gaussian = "gaussian", binomial = "binomial", poisson = "poisson",
                   negative_binomial = "negbinomial", beta = "Beta", gamma = "Gamma",
                   inverse_gaussian = "inverse.gaussian", cumulative = "cumulative")

# The execution binding of the plan for brms (documents.md, Execution
# bindings), with the version of brms: the function brm with the brms family
# of the plan's family, the default priors of brms, since the plan records
# none, NUTS, the sampler of Stan, with brms's default settings, the names
# that the encoding renames and the brms formula of each rung. No rung is
# available where brms fits another model than the plan or refuses the
# response (brms_expressible()).
brms_binding <- function(design, design_hash, version) {
  family <- design$family$name
  expressible <- brms_expressible(family, design$rungs[[1L]]$ir)
  if (family == "binomial" && is.null(design$rungs[[1L]]$ir$response$trials)) {
    family <- "bernoulli"
  } else {
    family <- brms_families[[family]]
  }
  renamed <- if (expressible) brms_names(design$rungs)
  binding <- list(
    design_plan_hash = design_hash,
    language = "R",
    engine = list(name = "brms", version = version),
    family_call = paste0(family, "(link = \"", design$family$link, "\")"),
    priors = "engine_defaults",
    optimisers = list(list(name = "NUTS", settings = empty_object())),
    rungs = lapply(design$rungs, function(rung) {
      if (!expressible) {
        list(availability = list(value = "not_available", reason = "not_expressible",
                                 detail = "brms"))
      } else {
        list(availability = list(value = "available"),
             encoding = brms_encoding(rung$ir, renamed))
      }
    })
  )
  binding[["function"]] <- "brm"
  if (length(renamed)) {
    binding$names <- as.list(renamed)
  }
  hashed_binding(binding)
}

# Whether brms fits the model of a plan. Its weights multiply the
# log-likelihood of a row, as w copies of the row do. For the families with a
# dispersion that the data estimate, this differs from the precision weights
# of the IR (ir.md, Response, offsets and weights), under which the variance
# of a row is divided by w. For the binomial, Poisson and other families, the
# weights of lme4 multiply the log-likelihood too. brms takes trials, and an
# event level, whose indicator is not a number, for a binomial response alone.
brms_expressible <- function(family, ir) {
  dispersion <- family %in% c("gaussian", "gamma", "inverse_gaussian")
  binomial <- family == "binomial"
  !(dispersion && !is.null(ir$weights)) &&
    (binomial || (is.null(ir$response$trials) && is.null(ir$response$event_level)))
}

# The brms formula of an IR, written as lme4_encoding() writes it under the
# names of the encoding, except that the trials of a response and the
# weights are terms after '|', trials() first, joined by ' + ' when both are
# present. A formula without a response has no left-hand side, so its
# weights are not written.
brms_encoding <- function(ir, renamed) {
  # A name is renamed alike whatever the kind of its column.
  write <- function(name, kind = NULL) {
    k <- match(name, names(renamed))
    lme4_name(if (is.na(k)) name else renamed[[k]])
  }
  response <- ir$response
  lhs <- if (is.null(response)) "" else {
    column <- write(response$variable)
    value <- if (response$transform == "log") {
      paste0("log(", column, ")")
    } else if (is.null(response$trials) && !is.null(response$event_level)) {
      paste0("I(", column, " == ", r_literal(response$event_level), ")")
    } else {
      column
    }
    terms <- c(if (!is.null(response$trials)) paste0("trials(", write(response$trials), ")"),
               if (!is.null(ir$weights)) paste0("weights(", write(ir$weights$variable), ")"))
    paste0(value, if (length(terms)) paste0(" | ", paste(terms, collapse = " + ")), " ")
  }
  paste0(lhs, "~ ", encoding_terms(ir, write))
}

# The names that the brms encodings of the rungs write, in the order of
# their first appearance in the encodings, rung by rung: the response, its
# trials and the weights, the columns of X, the offsets, and the columns and
# grouping variables of each random term. The intercept is written as 1.
brms_written_names <- function(rungs) {
  found <- character(0)
  for (rung in rungs) {
    ir <- rung$ir
    response <- ir$response
    found <- c(
      found,
      if (!is.null(response)) c(response$variable, response$trials, ir$weights$variable),
      vapply(ir$fixed$columns, function(c) c$name, ""),
      vapply(ir$offsets, function(o) o$variable, ""),
      unlist(lapply(ir$random, function(term) {
        c(vapply(term$columns, function(c) c$name, ""), as.character(unlist(term$grouping)))
      }))
    )
  }
  found <- unique(found)
  found[found != "(Intercept)"]
}

# The names that the brms encoding renames, as a character vector of new
# names named by the names of the IR. brms accepts only names that R's
# make.names() leaves unchanged, without two underscores in a row or an
# underscore at the end, and other than 'Intercept', so every other name is
# renamed in the order of first appearance (documents.md, The plan builder):
# each character other than an ASCII letter, an ASCII digit, '.' or '_'
# becomes '.', each '_' followed by another '_' or at the end becomes '.',
# 'X' is prefixed when the result starts with neither an ASCII letter nor a
# '.' that is not followed by a digit, '.' is appended to a reserved word
# and to 'Intercept', and '.1', '.2' and so on to a result that equals a
# name of the encodings or an earlier new name, the first that makes it
# differ from them all.
brms_names <- function(rungs) {
  written <- brms_written_names(rungs)
  renamed <- character(0)
  for (name in written) {
    if (brms_accepts(name)) {
      next
    }
    codepoints <- utf8ToInt(enc2utf8(name))
    kept <- (codepoints >= 0x41L & codepoints <= 0x5AL) |
      (codepoints >= 0x61L & codepoints <= 0x7AL) |
      (codepoints >= 0x30L & codepoints <= 0x39L) | codepoints == 0x2EL | codepoints == 0x5FL
    codepoints[!kept] <- 0x2EL
    doubled <- codepoints == 0x5FL & c(codepoints[-1L] == 0x5FL, TRUE)
    codepoints[doubled] <- 0x2EL
    new <- intToUtf8(codepoints)
    if (!grepl("^([A-Za-z]|[.](?![0-9]))", new, perl = TRUE)) {
      new <- paste0("X", new)
    }
    if (r_reserved_word(new) || identical(new, "Intercept")) {
      new <- paste0(new, ".")
    }
    candidate <- new
    k <- 0L
    while (candidate %in% c(written, renamed)) {
      k <- k + 1L
      candidate <- paste0(new, ".", k)
    }
    renamed[name] <- candidate
  }
  renamed
}

# Whether brms accepts a name as it is: a syntactic name of ASCII characters
# that is not a reserved word, without two underscores in a row or an
# underscore at the end, and other than 'Intercept'.
brms_accepts <- function(name) {
  r_syntactic(name) && !grepl("__|_$", name, perl = TRUE) && !identical(name, "Intercept")
}

# Whether a name is a syntactic name of ASCII characters that is not a
# reserved word of R, which make.names() leaves unchanged in every locale.
r_syntactic <- function(name) {
  grepl("^([A-Za-z]|[.](?![0-9]))[A-Za-z0-9._]*$", name, perl = TRUE) && !r_reserved_word(name)
}

# Whether a name is a reserved word of R (?Reserved).
r_reserved_word <- function(name) {
  name %in% c("if", "else", "repeat", "while", "function", "for", "in", "next", "break",
              "TRUE", "FALSE", "NULL", "Inf", "NaN", "NA", "NA_integer_", "NA_real_",
              "NA_character_", "NA_complex_", "...") ||
    grepl("^[.][.][0-9]+$", name, perl = TRUE)
}

# A name between backquotes as R parses it, with each backslash and backquote
# escaped by a backslash. The kind of its column does not matter.
lme4_name <- function(name, kind = NULL) {
  paste0("`", gsub("`", "\\`", gsub("\\", "\\\\", name, fixed = TRUE), fixed = TRUE), "`")
}

# A category value as an R literal: a string between double quotes, with
# each backslash and double quote escaped by a backslash and each control
# character written as \u and four hexadecimal digits, which an encoding
# cannot hold as it is, and an integer in decimal digits, which R reads as a
# double that holds it exactly.
r_literal <- function(value) {
  if (!is.character(value)) {
    return(format_integer(value))
  }
  text <- gsub("\"", "\\\"", gsub("\\", "\\\\", value, fixed = TRUE), fixed = TRUE)
  codepoints <- utf8ToInt(text)
  control <- codepoints <= 0x1FL | (codepoints >= 0x7FL & codepoints <= 0x9FL)
  if (any(control)) {
    pieces <- as.list(codepoints)
    pieces[control] <- lapply(sprintf("\\u%04x", codepoints[control]), utf8ToInt)
    text <- intToUtf8(unlist(pieces, use.names = FALSE))
  }
  paste0("\"", text, "\"")
}
