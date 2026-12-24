# The description of a plan in plain words (docs/spec/documents.md, The
# description and the plots of a plan), which both packages write
# identically from the plan alone, and the components of the random parts,
# which the description and the plots read.

#' Describe a plan in plain words
#'
#' States a plan in plain words for a reader with little or moderate
#' statistical training. It covers the model and its fixed effects, the
#' groupings, the random effects of each rung, the rule that chooses between
#' the rungs and the engines that can express them. It reads the plan alone,
#' never the data, and states nothing about the study that the plan does not
#' record.
#'
#' Both packages write the same text for the same plan, wrapped at spaces
#' into lines of at most 72 characters. [preregistration_text()] states the
#' same plan with its hashes and formulas, as a preregistration needs them,
#' and [plot_plan()] draws its random effects.
#'
#' @inheritParams preregistration_text
#' @return The text, a character string of lines that each end with a line
#'   feed, with an empty line between its title, headings, paragraphs and
#'   lists.
#' @section Errors: The errors of [validate_plan()].
#' @family plans
#' @export
#' @examples
#' fixture <- pathology_zoo("Z05N")
#' plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
#' cat(describe_plan(plan))
describe_plan <- function(plan) {
  plan <- plan_for_text(plan)
  reading <- plan_reading(plan)
  blocks <- c(
    list(plan_paragraph("The plan in plain language"),
         plan_paragraph(describe_opening(reading)),
         plan_paragraph("Fixed effects"),
         plan_paragraph(describe_fixed_effects(reading))),
    describe_groups(reading),
    describe_rung_0(reading),
    describe_ladder(reading),
    list(plan_paragraph("Engines"),
         plan_paragraph(describe_engines(reading)),
         plan_paragraph(paste0(
           "This description belongs to the plan with the design-plan hash ",
           plan$design_plan_hash, ", whose formal text, written by preregistration_text(), ",
           "gives the formula of every rung."
         )))
  )
  # A list without items, which no plan of design_plan() has, gives no block.
  blocks <- Filter(length, blocks)
  lines <- vapply(blocks, paste, "", collapse = "\n")
  paste0(paste(lines, collapse = "\n\n"), "\n")
}

# --- Words of the families, the codings, the rules and the terminal states ------------

# The label of each family in the text, which the sentence of the family and
# the sentence of an engine without a function for it share.
plan_family_labels <- c(
  gaussian = "Gaussian", binomial = "binomial", poisson = "Poisson",
  negative_binomial = "negative binomial", beta = "beta", gamma = "gamma",
  inverse_gaussian = "inverse Gaussian", cumulative = "cumulative"
)

# scale(): the scale on which the effects of each family other than gaussian
# act, with the link that a plan fixes at the family's default.
plan_family_scales <- c(
  binomial = "the log-odds of the event",
  poisson = "the logarithm of the expected count",
  negative_binomial = "the logarithm of the expected count",
  beta = "the log-odds of the expected proportion",
  gamma = "the reciprocal of the expected outcome",
  inverse_gaussian = "the reciprocal of the square of the expected outcome",
  cumulative = "the log-odds of the outcome lying above each threshold"
)

# For each generalised linear family, the outcome that it suits and what a
# positive effect does on its scale.
plan_family_uses <- list(
  binomial = c(use = "an outcome of events out of a number of trials or of two categories",
               direction = "makes the event more likely"),
  poisson = c(use = "a count", direction = "raises the expected count"),
  negative_binomial = c(use = "a count", direction = "raises the expected count"),
  beta = c(use = "a proportion between 0 and 1", direction = "raises the expected proportion"),
  gamma = c(use = "a positive continuous outcome", direction = "lowers the expected outcome"),
  inverse_gaussian = c(use = "a positive continuous outcome",
                       direction = "lowers the expected outcome")
)

# The name of each contrast in the sentences of the coding.
plan_coding_names <- c(treatment = "treatment (dummy)", sum = "sum (effect)", simple = "simple")

# The sentence of each stopping rule, which follows the sentence that names it.
plan_rule_sentences <- c(
  localised_backoff = paste(
    " It starts at rung 0 and moves to the next rung when a fit does not converge. When a fit",
    "finds no variation between the groups in random effects that the plan does not protect, it",
    "moves to the next rung that removes them, and otherwise it keeps the rung."
  ),
  protected_lrt = paste(
    " It starts at rung 0 and moves to the next rung for as long as the likelihood-ratio test",
    "of a rung against the next is not significant at the level alpha."
  ),
  no_reduction = " It keeps rung 0."
)

# What happens, by terminal state, when the protected rung cannot be
# estimated.
plan_terminal_sentence <- function(state, ir) {
  switch(state,
    no_confirmatory_model = " no confirmatory model is reported.",
    cluster_robust_cr2 = paste0(
      " the analysis instead uses cluster-robust standard errors with the small-sample ",
      "correction called CR2, clustered on ", plan_quote(outer_factor(ir)), ", which allow for ",
      "observations in the same group being alike, and which the R package clubSandwich computes."
    )
  )
}

# --- The reading of a plan ----------------------------------------------------------------

# What the description reads from a plan that plan_for_text() returns. It
# holds the design and family, the IRs of the rungs, the factors of the
# ceiling with their counts and the grouping variables of every factor. It
# also holds the components of the ceiling and of rung 0, whether rung 0 has
# an intercept, and its other fixed terms with the columns of each.
plan_reading <- function(plan) {
  design <- plan$design
  rungs <- lapply(design$rungs, function(rung) rung$ir)
  fixed <- plan_fixed_terms(rungs[[1L]])
  # The index of a column's term counts the intercept, when there is one.
  owners <- vapply(rungs[[1L]]$fixed$columns, function(column) column$term, 0)
  first <- if (fixed$intercept) 1L else 0L
  list(
    plan = plan, design = design, family = design$family, rungs = rungs,
    factors = plan$ceiling$factors, groupings = plan_factor_groupings(plan),
    in_ceiling = ir_components(plan$ceiling$ir), in_rung_0 = ir_components(rungs[[1L]]),
    intercept = fixed$intercept, terms = fixed$terms,
    columns = vapply(seq_along(fixed$terms), function(i) sum(owners == i - 1L + first), 0L)
  )
}

# group(f) of a grouping factor of the plan, by the name of the factor.
reading_group <- function(reading, factor) {
  plan_group_text(factor, reading$groupings)
}

# The grouping variables of a grouping factor of the plan.
reading_grouping <- function(reading, factor) {
  named_member(reading$groupings, factor) %||% factor
}

# Whether rung 0 has the random intercept of a grouping factor.
reading_intercept_kept <- function(reading, factor) {
  any(vapply(reading$in_rung_0, function(component) {
    component$factor == factor && !length(component$variables)
  }, NA))
}

# Whether a fixed term other than the intercept is constant within a
# grouping factor of the ceiling: the ceiling has no component of that
# factor with that term.
reading_constant_within <- function(reading, factor, term) {
  parts <- plan_term_parts(term)
  !has_component_key(reading$in_ceiling, factor, plan_term_key(parts$variables, parts$labels))
}

# term(t) of the variables of a term and the labels of the levels that they
# carry, NA for none. The variables follow the order of the fixed term with
# the same variables when there is one, so that a term reads alike wherever
# it appears.
reading_term_text <- function(reading, variables,
                              labels = rep(NA_character_, length(variables))) {
  for (term in reading$terms) {
    written <- vapply(term$variables, function(v) v[["variable"]], "")
    if (length(written) == length(variables) && setequal(written, variables)) {
      position <- order(match(variables, written))
      return(plan_term_text(variables[position], labels[position]))
    }
  }
  plan_term_text(variables, labels)
}

# term(t) of a term of an IR.
reading_ir_term_text <- function(reading, term) {
  parts <- plan_term_parts(term)
  reading_term_text(reading, parts$variables, parts$labels)
}

# Whether the model has fixed effects: the thresholds of the cumulative
# family, an intercept or another fixed term.
reading_has_fixed_effects <- function(reading) {
  reading$family$name == "cumulative" || reading$intercept || length(reading$terms) > 0L
}

# level(): the average level of the outcome for the gaussian family, and
# scale() for the others.
reading_level_text <- function(reading) {
  if (reading$family$name == "gaussian") {
    return(paste("the average level of", plan_outcome_text(reading$rungs[[1L]]$response)))
  }
  plan_family_scales[[reading$family$name]]
}

# --- Blocks ---------------------------------------------------------------------------

# The sentences of the paragraph after the title: what the description is
# written from, the rungs, whether the plan is for preregistration and the
# access to the outcome when it was made.
describe_opening <- function(reading) {
  plan <- reading$plan
  c(
    paste("This description is written from the plan alone, and it says nothing about the",
          "study that the plan does not record."),
    if (length(reading$rungs) == 1L) {
      "The plan sets out one model, called rung 0."
    } else {
      paste("The plan sets out a sequence of models, called rungs, that share the fixed",
            "effects and differ only in their random effects. Rung 0 has the most random",
            "effects, and each later rung is a little simpler.")
    },
    if (isFALSE(plan$for_preregistration)) {
      paste("The plan is marked as not for preregistration, as every plan written by a 0.x",
            "release of mixedcheck is.")
    },
    switch(plan$outcome_access,
      T0 = "The plan records that the outcome had not been read when the plan was made.",
      T1 = paste("The plan records that the outcome had been read on its own or by group",
                 "(tier T1) when the plan was made, so its choices may reflect the outcome."),
      T2 = paste("The plan records that the outcome had been related to the predictors (tier",
                 "T2) when the plan was made, so its choices may reflect the outcome.")
    )
  )
}

# The sentences of the paragraph on the fixed effects: the family with
# where it came from, the outcome, the fixed terms, the coding of each
# frozen predictor, the centring of each numeric one, the offsets, the
# weights and the sample columns that rung 0 does not read.
describe_fixed_effects <- function(reading) {
  family <- reading$family
  ir <- reading$rungs[[1L]]
  response <- ir$response
  c(
    describe_family(family),
    switch(family$source,
      declaration = paste0("No family was given, so the plan takes it from the measurement ",
                           "that the declaration gives ", plan_quote(response$variable), "."),
      default = "No family was given, so the plan uses the Gaussian family, the default."
    ),
    if (is.null(response)) {
      "The formula names no outcome."
    } else {
      paste0("The outcome is ", plan_outcome_text(response),
             if (!is.null(response$trials)) {
               paste0(", a number of events out of the trials in ", plan_quote(response$trials))
             } else if (!is.null(response$event_level)) {
               paste0(", with ", plan_quote(level_label(response$event_level)),
                      " counted as the event")
             }, ".")
    },
    describe_fixed_terms(reading),
    describe_coding(reading),
    describe_centring(reading),
    describe_offsets(reading),
    if (!is.null(ir$weights)) {
      paste0("Each observation is weighted by ", plan_quote(ir$weights$variable), ".")
    },
    if (length(ir$sample_columns)) {
      paste0("Every model of the plan leaves out the observations with a missing value in ",
             plan_join(plan_quote(unlist(ir$sample_columns))), ", which rung 0 does not use.")
    }
  )
}

# The sentences of the family: the kind of model, the outcome it suits, the
# scale on which its effects act with its link and what a positive effect
# does.
describe_family <- function(family) {
  name <- family$name
  if (name == "gaussian") {
    return(paste("The model is a linear mixed-effects model of the Gaussian family, which",
                 "treats the outcome as normally distributed around its prediction."))
  }
  if (name == "cumulative") {
    return(paste("The model is a cumulative link mixed-effects model for an ordered outcome.",
                 "With the logit link, its effects act on the log-odds of the outcome lying",
                 "above each threshold between two adjacent categories, so a positive effect",
                 "makes higher categories more likely."))
  }
  use <- plan_family_uses[[name]]
  paste0("The model is a generalised linear mixed-effects model of the ",
         plan_family_labels[[name]], " family, which suits ", use[["use"]], ". With the ",
         family$link, " link, its effects act on ", plan_family_scales[[name]],
         if (name == "binomial") ", the logarithm of the odds that it occurs",
         ", so a positive effect ", use[["direction"]], ".")
}

# The sentence of the fixed effects: the intercept, or the thresholds of the
# cumulative family, and the other fixed terms.
describe_fixed_terms <- function(reading) {
  terms <- vapply(reading$terms, reading_ir_term_text, "", reading = reading)
  effects <- if (length(terms) == 1L && reading$columns[1L] == 1L) {
    paste("the effect of", terms)
  } else {
    paste("the effects of", plan_join(terms))
  }
  if (reading$family$name == "cumulative") {
    return(paste0("The model estimates a threshold between each pair of adjacent categories ",
                  "of the outcome and ", if (length(terms)) effects else "no other fixed effect",
                  "."))
  }
  if (length(terms) && reading$intercept) {
    paste0("The model estimates an intercept and ", effects, ".")
  } else if (length(terms)) {
    paste0("The model has no intercept and estimates ", effects, ".")
  } else if (reading$intercept) {
    "The model estimates an intercept and no other fixed effect."
  } else {
    "The model has no fixed effects."
  }
}

# The sentence of each categorical predictor whose coding is frozen, which
# states its levels and the columns that its contrast gives it. The
# predictors come in the order of their first appearance in the fixed terms,
# and any others after them in the order of the predictors.
describe_coding <- function(reading) {
  predictors <- reading$rungs[[1L]]$predictors
  sentences <- character(0)
  for (name in described_predictors(reading)) {
    predictor <- named_member(predictors, name)
    if (!isTRUE(predictor$frozen)) {
      next
    }
    levels <- vapply(predictor$levels, level_label, "")
    reference <- level_label(predictor$reference)
    others <- levels[levels != reference]
    n <- length(levels) - 1L
    columns <- if (n == 1L) "one column" else paste(plan_words(n), "columns")
    contrast <- predictor$contrast
    phrase <- if (!reading$intercept) {
      paste0(columns, " of ", plan_coding_names[[contrast]], " coding with the reference level ",
             plan_quote(reference), ".")
    } else if (contrast == "sum" && n == 1L) {
      paste0("one column that compares ", plan_quote(others), " with the average of its two ",
             "levels, by sum (effect) coding, the reference level ", plan_quote(reference),
             " taking -1.")
    } else if (contrast == "sum") {
      paste0(columns, " that compare each of its levels other than ", plan_quote(reference),
             " with the average of all its levels, by sum (effect) coding, the reference ",
             "level taking -1 in every column.")
    } else {
      paste0(if (n == 1L) {
        paste0("one column that compares ", plan_quote(others), " with")
      } else {
        paste(columns, "that compare each of its other levels with")
      }, " its reference level ", plan_quote(reference), ", by ", plan_coding_names[[contrast]],
      " coding.")
    }
    sentences <- c(sentences, paste0(
      "The categorical predictor ", plan_quote(name), ", with the levels ",
      plan_join(plan_quote(levels)), ", enters the model as ", phrase
    ))
  }
  sentences
}

# The predictors of rung 0 in the order of their first appearance in the
# fixed terms, and any others after them in the order of the predictors.
described_predictors <- function(reading) {
  ir <- reading$rungs[[1L]]
  seen <- unique(unlist(lapply(ir$fixed$terms, function(term) {
    vapply(term$variables, function(v) v[["variable"]], "")
  })))
  listed <- as.character(names(ir$predictors))
  c(seen[seen %in% listed], listed[!listed %in% seen])
}

# The sentence of each numeric predictor that the plan centres.
describe_centring <- function(reading) {
  predictors <- reading$rungs[[1L]]$predictors
  unlist(lapply(described_predictors(reading), function(name) {
    centring <- named_member(predictors, name)$centring
    if (is.null(centring) || centring$rule == "none") {
      return(NULL)
    }
    paste0("The numeric predictor ", plan_quote(name), " is centred at ",
           plan_centre_text(centring), ", so that 0 stands for that value.")
  }))
}

# The sentence of the offsets, which the model adds to its prediction for
# the gaussian family and to scale() for the others, or nothing without one.
# Offsets taken as they are come before logged ones, so that 'the natural
# logarithm of' never seems to reach the names after it.
describe_offsets <- function(reading) {
  offsets <- reading$rungs[[1L]]$offsets
  logged <- vapply(offsets, function(offset) identical(offset$transform, "log"), NA)
  offsets <- vapply(c(offsets[!logged], offsets[logged]), function(offset) {
    if (identical(offset$transform, "log")) {
      paste("the natural logarithm of", plan_quote(offset$variable))
    } else {
      plan_quote(offset$variable)
    }
  }, "")
  name <- reading$family$name
  target <- if (name == "gaussian") "its prediction" else plan_family_scales[[name]]
  if (length(offsets) == 1L) {
    paste0("It also adds ", offsets, " to ", target, " as an offset, with a coefficient fixed ",
           "at 1.")
  } else if (length(offsets)) {
    paste0("It also adds ", plan_join(offsets), " to ", target, " as offsets, each with a ",
           "coefficient fixed at 1.")
  }
}

# The heading 'Groups', the paragraph of the grouping factors of the
# ceiling, with the groups that each combination of grouping variables
# belongs to, and one paragraph for each factor of rung 0 whose df budget is
# an integer.
describe_groups <- function(reading) {
  factors <- reading$factors
  variables <- lapply(factors, function(f) reading_grouping(reading, f$factor))
  named <- vapply(seq_along(factors), function(i) {
    paste0(reading_group(reading, factors[[i]]$factor), " (",
           if (length(variables[[i]]) > 1L) {
             paste0(plan_quote(paste(variables[[i]], collapse = ":")), ", ")
           }, plan_groups_text(factors[[i]]$levels), ")")
  }, "")
  sentences <- c(
    paste0("The observations are grouped by ", plan_join(named), "."),
    describe_containment(variables),
    if (any(vapply(factors, function(f) plan_count_withheld(f$levels), NA))) {
      "The privacy filter withholds the numbers of groups marked as withheld."
    },
    paste("Observations in the same group may be more alike than observations in different",
          "groups, and random effects can allow for this."),
    if (reading_has_fixed_effects(reading)) {
      c("The fixed effects describe a typical group, one whose random effects are all zero.",
        if (reading$family$name != "gaussian") {
          paste("For this family, the effects in a typical group can differ from the average",
                "effects over all groups.")
        })
    }
  )
  blocks <- list(plan_paragraph("Groups"), plan_paragraph(sentences))
  held <- vapply(reading$in_rung_0, function(component) component$factor, "")
  for (i in seq_along(factors)) {
    f <- factors[[i]]
    if (!f$factor %in% held || is.list(f$df_budget)) {
      next
    }
    # The factors of the ceiling whose grouping variables are a proper subset
    # of this one's, within which a constant term is named instead.
    smaller <- vapply(variables, function(v) {
      all(v %in% variables[[i]]) && length(v) < length(variables[[i]])
    }, NA)
    constant <- vapply(reading$terms, function(term) {
      length(term$variables) == 1L && reading_constant_within(reading, f$factor, term) &&
        !any(vapply(factors[smaller], function(g) {
          reading_constant_within(reading, g$factor, term)
        }, NA))
    }, NA)
    effects <- vapply(reading$terms[constant], reading_ir_term_text, "", reading = reading)
    coarser <- intersect(vapply(factors[smaller], function(g) g$factor, ""), held)
    # For each of these terms, the other factors of rung 0 within whose groups
    # it varies and which may hold the groups of this one, as a factor with
    # the same number of groups or more does not.
    around <- if (length(effects) && !length(coarser)) {
      lapply(reading$terms[constant], function(term) {
        found <- Filter(function(g) {
          g$factor != f$factor && g$factor %in% held &&
            !(is.numeric(g$levels) && is.numeric(f$levels) && g$levels >= f$levels) &&
            !reading_constant_within(reading, g$factor, term)
        }, factors)
        vapply(found, function(g) reading_group(reading, g$factor), "")
      })
    }
    blocks[[length(blocks) + 1L]] <- plan_paragraph(c(
      paste0("For ", reading_group(reading, f$factor), ", ",
             if (f$df_budget == 1) {
               "1 degree of freedom remains"
             } else {
               paste(format_integer(f$df_budget), "degrees of freedom remain")
             },
             " between the groups: the number of groups less one for each independent ",
             "combination of the fixed-effects columns",
             if (reading$intercept) {
               if (reading$family$name == "cumulative") ", the thresholds counted as one,"
               else ", the intercept included,"
             },
             " that does not vary within them."),
      if (length(coarser) && length(effects)) {
        # The terms that vary within the groups of a smaller factor that
        # rung 0 holds, where they are compared on fewer degrees of freedom.
        within <- plan_join(vapply(coarser, reading_group, "", reading = reading))
        one <- length(effects) == 1L
        paste0(if (one) "The effect of " else "The effects of ", plan_join(effects), ", which ",
               if (one) "does" else "do", " not vary within these groups but ",
               if (one) "varies" else "vary", " within those of ", within, ", ",
               if (one) "has" else "have", " fewer degrees of freedom than these.")
      } else if (length(effects) == 1L) {
        paste0("The effect of a predictor that does not vary within these groups, such as ",
               effects, ", can be estimated only from the differences between the groups, so ",
               "these degrees of freedom limit its precision.", describe_around(effects, around))
      } else if (length(effects)) {
        paste0("The effects of predictors that do not vary within these groups, such as ",
               plan_join(effects), ", can be estimated only from the differences between the ",
               "groups, so these degrees of freedom limit their precision.",
               describe_around(effects, around))
      }
    ))
  }
  blocks
}

# The sentences for the factors of rung 0 that may hold the groups of another
# one, given for each effect the groups within which it varies: one sentence
# for each set of effects with the same groups, in the order of the effects,
# and nothing for an effect without any. The sentence names its effects when
# it is not about all of them.
describe_around <- function(effects, around) {
  sentences <- vapply(unique(around[lengths(around) > 0L]), function(groups) {
    those <- effects[vapply(around, identical, NA, groups)]
    one <- length(those) == 1L
    subject <- if (length(those) == length(effects)) {
      if (one) "it" else "they"
    } else {
      paste(if (one) "the effect of" else "the effects of", plan_join(those))
    }
    paste0(" If these groups lie within those of ", join_alternatives(groups), ", ", subject,
           if (one) " has" else " have", " fewer degrees of freedom than these.")
  }, "")
  paste(sentences, collapse = "")
}

# The sentences that follow from the groupings of the ceiling themselves.
# For each factor of two or more grouping variables, in IR order, they name
# the other factors of the ceiling whose grouping variables are all among
# its own. Every combination of its variables belongs to one group or
# combination of each of these factors.
describe_containment <- function(variables) {
  sentences <- character(0)
  for (i in seq_along(variables)) {
    if (length(variables[[i]]) < 2L) {
      next
    }
    inside <- vapply(seq_along(variables), function(j) {
      j != i && all(variables[[j]] %in% variables[[i]])
    }, NA)
    if (!any(inside)) {
      next
    }
    parts <- vapply(variables[inside], function(v) {
      if (length(v) == 1L) {
        paste("one group of", plan_quote(v))
      } else {
        paste("one combination of", plan_join(plan_quote(v)))
      }
    }, "")
    sentences <- c(sentences, paste0("Each combination of ", plan_join(plan_quote(variables[[i]])),
                                     " belongs to ", plan_join(parts), "."))
  }
  sentences
}

# The heading 'Random effects of rung 0', its paragraph, the list of its
# grouping factors and, when any applies, the paragraph of the random
# effects that rung 0 or the ceiling lacks.
describe_rung_0 <- function(reading) {
  correlated <- any(vapply(reading$rungs[[1L]]$random, function(random) {
    length(random$columns) >= 2L
  }, NA))
  lead <- c(
    paste0("The plan starts from the most complex random effects that the design implies: ",
           "for each grouping, a random intercept and a random slope of each fixed effect ",
           "whose variables all vary within its groups. A random intercept lets ",
           reading_level_text(reading), " differ between the groups, and a random slope lets ",
           "the effect of a predictor differ between them."),
    if (correlated) {
      paste("Where a grouping has several random effects, the model also estimates the",
            "correlations between them, that is, whether groups that differ in one tend to",
            "differ in the others.")
    },
    if (identical(reading$plan$verdicts[[1L]]$value, "identified")) {
      "Rung 0 keeps those that the design holds enough information to estimate:"
    } else {
      paste("For this family, the check of the design can show that it holds too little",
            "information to estimate a random effect, but not that it holds enough, so rung 0",
            "keeps those that the check does not rule out:")
    }
  )
  components <- reading$in_rung_0
  factors <- unique(vapply(components, function(component) component$factor, ""))
  items <- vapply(factors, function(factor) {
    own <- Filter(function(component) component$factor == factor, components)
    slopes <- vapply(Filter(function(component) length(component$variables) > 0L, own),
                     function(component) {
                       reading_term_text(reading, component$variables, component$labels)
                     }, "")
    parts <- c(
      if (any(vapply(own, function(component) !length(component$variables), NA))) {
        "a random intercept"
      },
      if (length(slopes) == 1L) {
        paste("a random slope of", slopes)
      } else if (length(slopes)) {
        paste("random slopes of", plan_join(slopes))
      }
    )
    width <- max(vapply(own, function(component) component$columns, 0L))
    paste0("For ", reading_group(reading, factor), ": ", plan_join(parts),
           if (width == 2L) {
             ", and the correlation between them"
           } else if (width > 2L) {
             ", and the correlations between them"
           }, ".")
  }, "", USE.NAMES = FALSE)
  blocks <- list(plan_paragraph("Random effects of rung 0"), plan_paragraph(lead),
                 plan_list(items))
  sentences <- c(describe_left_out(reading), describe_constant(reading))
  if (length(sentences)) {
    blocks[[length(blocks) + 1L]] <- plan_paragraph(sentences)
  }
  blocks
}

# The sentence on the components of the ceiling that rung 0 lacks, if any.
describe_left_out <- function(reading) {
  items <- character(0)
  for (f in reading$factors) {
    own <- Filter(function(component) component$factor == f$factor, reading$in_ceiling)
    group <- reading_group(reading, f$factor)
    intercept <- any(vapply(own, function(component) !length(component$variables), NA))
    if (intercept && !reading_intercept_kept(reading, f$factor)) {
      items <- c(items, paste("any random effect for", group))
      next
    }
    for (component in own) {
      if (length(component$variables) &&
          !has_component_key(reading$in_rung_0, f$factor, component$key)) {
        items <- c(items, paste0("the random slope of ",
                                 reading_term_text(reading, component$variables,
                                                   component$labels),
                                 " for ", group))
      }
    }
  }
  if (!length(items)) {
    return(character(0))
  }
  paste0("Rung 0 leaves out ", plan_join(items), ", because this design cannot determine every ",
         "parameter of rung 0 with ", if (length(items) == 1L) "it" else "any of them", " added.")
}

# The sentences on the slopes that the ceiling lacks because their terms are
# constant within groups, first for terms of one variable and then for
# terms of several. Each sentence covers a set of terms that are constant
# within the same factors whose intercept rung 0 keeps, in the order of its
# first term.
describe_constant <- function(reading) {
  factors <- vapply(reading$factors, function(f) f$factor, "")
  kept <- factors[vapply(factors, reading_intercept_kept, NA, reading = reading)]
  sentences <- character(0)
  for (several in c(FALSE, TRUE)) {
    chosen <- Filter(function(term) (length(term$variables) > 1L) == several, reading$terms)
    within <- lapply(chosen, function(term) {
      kept[vapply(kept, function(factor) reading_constant_within(reading, factor, term), NA)]
    })
    keys <- vapply(within, paste, "", collapse = "\001")
    for (key in unique(keys[lengths(within) > 0L])) {
      members <- which(keys == key)
      terms <- vapply(chosen[members], reading_ir_term_text, "", reading = reading)
      groups <- join_alternatives(vapply(within[[members[1L]]], function(factor) {
        paste("for", reading_group(reading, factor))
      }, "", USE.NAMES = FALSE))
      one <- length(terms) == 1L
      sentences <- c(sentences, paste0(
        if (one) "There is no random slope of " else "There are no random slopes of ",
        plan_join(terms), " ", groups, ", because the plan ",
        if (several) {
          "gives a random slope only to a term whose variables all vary within the groups."
        } else if (one) {
          paste0("treats ", terms, " as constant within these groups, so the data cannot ",
                 "show whether its effect differs between them.")
        } else {
          paste0("treats them as constant within these groups, so the data cannot show ",
                 "whether their effects differ between them.")
        }
      ))
    }
  }
  sentences
}

# The blocks on the simpler models: each rung after rung 0 with its change,
# then the protected set with the rule and the terminal state, or what an
# exploratory ladder does without them.
describe_ladder <- function(reading) {
  design <- reading$design
  count <- length(reading$rungs)
  blocks <- list(plan_paragraph("Simpler models"))
  if (count == 1L) {
    blocks[[2L]] <- plan_paragraph("The plan has no simpler model than rung 0.")
  } else {
    items <- vapply(seq_len(count)[-1L], function(r) {
      paste0("Rung ", r - 1L, ": ", describe_step(reading, r))
    }, "")
    blocks <- c(blocks, list(
      plan_paragraph(paste("Each later rung is a simpler model that makes one change to the",
                           "rung before it, in an order that the plan fixes before any model is",
                           "fitted:")),
      plan_list(items)
    ))
  }
  if (identical(design$ladder, "protected")) {
    return(c(blocks, describe_protected(reading)))
  }
  c(blocks, list(plan_paragraph(paste0(
    if (is.null(design$declaration_hash)) {
      "The plan was built without a declaration, so"
    } else {
      "The declaration names no focal estimand for this model, so"
    },
    if (count == 1L) {
      " no random effect is protected."
    } else {
      paste(" no random effect is protected and no rule chooses between the rungs. The rungs",
            "are simpler models to compare, and every rung keeps the random intercept of each",
            "grouping of rung 0.")
    }
  ))))
}

# What the rung at position r of the ladder changes in the rung before it.
describe_step <- function(reading, r) {
  step <- reading$design$rungs[[r]]$step
  before <- reading$rungs[[r - 1L]]
  after <- reading$rungs[[r]]
  switch(step$kind,
    decorrelate = paste0("the model no longer estimates the correlations between the random ",
                         "effects for ", reading_group(reading, step$factor), ", and treats ",
                         "them as unrelated."),
    complex_intercepts = {
      # v is the last grouping variable of the complex factor that the rung
      # adds, and the groups are those of its parent. A plan whose step adds
      # none, which validate_plan() does not refuse, takes the rung's first
      # complex factor, or an empty name and the step's factor without one,
      # as the Python package does.
      grouping <- added_complex_grouping(before, after)
      if (is.null(grouping)) {
        v <- plan_quote("")
        parent <- reading_group(reading, step$factor)
      } else {
        v <- plan_quote(grouping[length(grouping)])
        parent <- plan_group_from(grouping[-length(grouping)])
      }
      paste0("the random slope of ", v, " for ", parent, " takes a simpler form, a random ",
             "intercept for each level of ", v, " within each group. The effect of ", v,
             " can still differ between the groups, but a group that lies above the average ",
             "at one level of ", v, " can no longer tend to lie below it at another.")
    },
    drop_terms = {
      kept <- ir_components(after)
      lost <- Filter(function(component) {
        !has_component_key(kept, component$factor, component$key)
      }, ir_components(before))
      removed <- vapply(lost, describe_component, "", reading = reading,
                        predictors = before$predictors)
      # The random intercepts of a complex factor are plural, even alone.
      plural <- length(lost) != 1L || is_complex_intercept(lost[[1L]], before$predictors)
      paste0(plan_join(removed), if (plural) " are removed." else " is removed.")
    }
  )
}

# The paragraph of the protected rung, the list of the protected components
# and the paragraph of the stopping rule and the terminal state.
describe_protected <- function(reading) {
  design <- reading$design
  protected <- design$protected
  count <- length(reading$rungs)
  focal <- any(vapply(protected, function(component) {
    !component$reason %in% c("replication_unit", "randomisation_unit")
  }, NA))
  lead <- paste0("Rung ", count - 1L, ", the simplest model that the plan allows, is the ",
                 "protected rung.",
                 if (focal) " A focal estimand is a quantity that the study sets out to estimate.",
                 if (length(protected) == 1L) {
                   " No rung removes this random effect:"
                 } else {
                   " No rung removes these random effects:"
                 })
  items <- vapply(protected, describe_protected_component, "", reading = reading)
  terminal <- plan_terminal_sentence(design$terminal$state, reading$rungs[[1L]])
  rule <- design$rule
  text <- if (count == 1L) {
    paste0("The confirmatory analysis uses rung 0. If it cannot be estimated,", terminal)
  } else {
    parameters <- vapply(names(rule$parameters), function(name) {
      paste(name, rule$parameters[[name]])
    }, "")
    paste0("A rule fixed in advance, ", plan_quote(rule$id), " (version ",
           format_integer(rule$version),
           if (length(parameters)) paste(" with", plan_join(parameters)),
           "), chooses the rung for the confirmatory analysis.",
           plan_rule_sentences[[rule$id]],
           if (rule$id != "no_reduction") " It never moves past the protected rung.",
           " How well the rule works is known only from simulations until its validation ",
           "study has run. If even the protected rung cannot be estimated,", terminal)
  }
  list(plan_paragraph(lead), plan_list(items), plan_paragraph(text))
}

# The item of a protected component with the reason that the declaration
# gives for it.
describe_protected_component <- function(component, reading) {
  group <- reading_group(reading, component$factor)
  reason <- component$reason
  if (reason == "randomisation_unit") {
    return(paste0("The random intercept for ", group, ", because the declaration names these ",
                  "groups as the units of a randomised assignment."))
  }
  if (reason == "replication_unit") {
    return(paste0("The random intercept for ", group, ", because the declaration names these ",
                  "groups as one of the study's units."))
  }
  variables <- as.character(unlist(component$variables))
  term <- reading_term_text(reading, variables)
  paste0("The random slope of ", term, " for ", group,
         describe_replacement(reading, component$factor, variables),
         if (reason == "focal_slope") {
           paste0(", because the declaration names a focal estimand for ", term, ", and ", term,
                  " varies within these groups.")
         } else if (reason == "focal_interaction_slope") {
           paste(", because the declaration names a focal estimand for this interaction, and",
                 "all of its variables vary within these groups.")
         } else {
           paste0(", because the declaration names as a focal estimand an interaction of ", term,
                  " with one or more variables that do not vary within these groups.")
         })
}

# For a protected slope of one variable v that a rung replaces by a complex
# factor, the words that say from which rung it is held as random intercepts
# for the levels of v.
describe_replacement <- function(reading, factor, variables) {
  grouping <- named_member(reading$groupings, factor)
  if (length(variables) != 1L || is.null(grouping)) {
    return("")
  }
  wanted <- c(grouping, variables)
  for (r in seq_along(reading$rungs)[-1L]) {
    ir <- reading$rungs[[r]]
    found <- any(vapply(ir$random, function(random) {
      identical(as.character(unlist(random$grouping)), wanted)
    }, NA))
    if (found && is_complex_factor(wanted, ir$predictors)) {
      return(paste0(", which rung ", r - 1L, " and the later rungs hold as random intercepts ",
                    "for the levels of ", plan_quote(variables), " within each group"))
    }
  }
  ""
}

# The sentences of the paragraph on the engines: what an engine is, which
# rungs each binding can express and, for an engine left with its default
# priors, that it would use them.
describe_engines <- function(reading) {
  bindings <- reading$plan$bindings
  if (!length(bindings)) {
    return(paste("The plan records no engine, so it does not say which software can express",
                 "each rung."))
  }
  rungs_text <- function(numbers) {
    if (length(numbers) == 1L) paste("rung", numbers) else paste("rungs", plan_join(numbers))
  }
  label <- plan_family_labels[[reading$family$name]]
  sentences <- unlist(lapply(bindings, function(entry) {
    binding <- entry$binding
    name <- binding$engine$name
    head <- paste0(name, " ", binding$engine$version, " (", binding$language, ") ")
    available <- vapply(binding$rungs, function(rung) {
      identical(rung$availability$value, "available")
    }, NA)
    numbers <- as.character(seq_along(available) - 1L)
    c(
      if (is.null(binding[["function"]])) {
        paste0(head, "has no function for the ", label, " family, so it cannot express any ",
               "rung.")
      } else if (all(available)) {
        paste0(head, "can express every rung.")
      } else if (!any(available)) {
        paste0(head, "cannot express any rung.")
      } else {
        paste0(head, "can express ", rungs_text(numbers[available]), ", but not ",
               rungs_text(numbers[!available]), ".")
      },
      if (identical(binding$priors, "engine_defaults")) {
        paste0(name, " fits models by Bayesian estimation, which needs prior distributions ",
               "for the parameters. The plan records none, so ", name, " would use its default ",
               "priors.")
      }
    )
  }), use.names = FALSE)
  c(paste("An engine is the software that fits the models, and it can express a rung when it",
          "can fit that model as the plan writes it."),
    sentences,
    "Whether the data can estimate a model is known only when it is fitted.")
}

# --- Phrases and wrapping ---------------------------------------------------------------

# The phrase of a component that a step drop_terms removes: the random
# intercepts of a complex factor, named by the factor's parent, a random
# intercept or a random slope.
describe_component <- function(component, reading, predictors) {
  if (length(component$variables)) {
    return(paste0("the random slope of ",
                  reading_term_text(reading, component$variables, component$labels), " for ",
                  reading_group(reading, component$factor)))
  }
  grouping <- component$grouping
  if (is_complex_factor(grouping, predictors)) {
    return(paste0("the random intercepts for the levels of ",
                  plan_quote(grouping[length(grouping)]), " within the groups of ",
                  plan_group_from(grouping[-length(grouping)])))
  }
  paste("the random intercept for", reading_group(reading, component$factor))
}

# Whether a component is the intercept of a complex factor.
is_complex_intercept <- function(component, predictors) {
  !length(component$variables) && is_complex_factor(component$grouping, predictors)
}

# The grouping variables of the complex factor that a step
# complex_intercepts adds to a rung, or of the rung's first complex factor
# when the step adds none, or NULL without one.
added_complex_grouping <- function(before, after) {
  old <- vapply(before$random, function(random) random$factor, "")
  complex <- Filter(function(random) {
    is_complex_factor(as.character(unlist(random$grouping)), after$predictors)
  }, after$random)
  added <- Filter(function(random) !random$factor %in% old, complex)
  chosen <- c(added, complex)
  if (length(chosen)) as.character(unlist(chosen[[1L]]$grouping))
}

# A title, heading or paragraph: its sentences joined by spaces and wrapped
# into lines of at most 72 code points.
plan_paragraph <- function(sentences) {
  wrap_text(paste(sentences, collapse = " "), 72L)
}

# A list as one block: each item starts with '- ' and continues on lines
# that start with two spaces, so that no line has more than 72 code points.
plan_list <- function(items) {
  unlist(lapply(items, function(item) {
    lines <- wrap_text(item, 70L)
    c(paste0("- ", lines[1L]), if (length(lines) > 1L) paste0("  ", lines[-1L]))
  }), use.names = FALSE)
}

# A text wrapped at spaces into lines of at most `width` code points. The
# words between single spaces are added to a line while it stays within the
# width, a word being empty where a name holds two spaces in a row. A word
# longer than the width stands on a line of its own.
wrap_text <- function(text, width) {
  words <- strsplit(text, " ", fixed = TRUE)[[1L]]
  sizes <- nchar(words, type = "chars")
  lines <- character(0)
  line <- NULL
  size <- 0L
  for (k in seq_along(words)) {
    if (!is.null(line) && size + 1L + sizes[k] <= width) {
      line <- paste(line, words[k])
      size <- size + 1L + sizes[k]
    } else {
      lines <- c(lines, line)
      line <- words[k]
      size <- sizes[k]
    }
  }
  c(lines, line)
}

# words(n): 'one' to 'nine' for 1 to 9, and decimal digits otherwise.
plan_words <- function(n) {
  if (n >= 1 && n <= 9) {
    return(c("one", "two", "three", "four", "five", "six", "seven", "eight", "nine")[n])
  }
  format_integer(n)
}

# The outcome as the description names it: 'the outcome' without a
# response, its variable, or the natural logarithm of its variable for the
# transform 'log'.
plan_outcome_text <- function(response) {
  if (is.null(response)) {
    "the outcome"
  } else if (identical(response$transform, "log")) {
    paste("the natural logarithm of", plan_quote(response$variable))
  } else {
    plan_quote(response$variable)
  }
}

# count(n): '1 group', 'n groups', 'fewer than k groups' for a count that the
# privacy filter suppressed below the minimum count, and 'a withheld number
# of groups' for one that it suppressed by another rule.
plan_groups_text <- function(value) {
  if (is.list(value) && !is.null(value$below)) {
    paste("fewer than", format_integer(value$below), "groups")
  } else if (is.list(value)) {
    "a withheld number of groups"
  } else {
    paste(format_integer(value), if (value == 1) "group" else "groups")
  }
}

# Whether the privacy filter withholds a count by a rule other than the
# minimum count, so that count() writes it as withheld.
plan_count_withheld <- function(value) {
  is.list(value) && is.null(value$below)
}

# term(t): its variable, or the interaction of its variables, each followed
# by the level that it carries in a term that '||' has split, so that the
# terms split from one term read apart. `labels` holds the labels of the
# levels, NA for none.
plan_term_text <- function(variables, labels = rep(NA_character_, length(variables))) {
  texts <- plan_quote(variables)
  carried <- !is.na(labels)
  texts[carried] <- paste0(texts[carried], " at level ", plan_quote(labels[carried]))
  if (length(texts) > 1L) {
    return(paste("the interaction of", plan_join(texts)))
  }
  texts
}

# The variables of a term of an IR and the labels of the levels that they
# carry, NA for none.
plan_term_parts <- function(term) {
  list(
    variables = vapply(term$variables, function(v) v[["variable"]], ""),
    labels = vapply(term$variables, function(v) {
      if (is.null(v[["level"]])) NA_character_ else level_label(v[["level"]])
    }, "")
  )
}

# The set of the variables of a term, each with the label of the level that
# it carries, as one string, so that two terms that write the same variables
# in different orders have the same key. Names hold no control character.
plan_term_key <- function(variables, labels) {
  parts <- paste0(variables, ifelse(is.na(labels), "\001", paste0("\002", labels)))
  paste(sort(parts, method = "radix"), collapse = "\003")
}

# The fixed terms of an IR other than the intercept, each with its name and
# variables, and whether the fixed part has an intercept.
plan_fixed_terms <- function(ir) {
  terms <- ir$fixed$terms
  intercept <- length(terms) > 0L && !length(terms[[1L]]$variables)
  list(intercept = intercept, terms = if (intercept) terms[-1L] else terms)
}

# --- Components and grouping factors -----------------------------------------------------

# The components of an IR (documents.md, The description and the plots of a
# plan), one for each term of each random term, in IR order. Each holds the
# name of its grouping factor and the grouping variables, and the name of
# the term, the intercept being '(Intercept)'. It also holds the variables,
# the labels of the levels that they carry, NA for none, the key of the set
# of both, and the numbers of terms and columns of its random term.
ir_components <- function(ir) {
  found <- list()
  for (random in ir$random) {
    grouping <- as.character(unlist(random$grouping))
    for (term in random$terms) {
      parts <- plan_term_parts(term)
      found[[length(found) + 1L]] <- list(
        factor = random$factor, grouping = grouping, term = term$name,
        variables = parts$variables, labels = parts$labels,
        key = plan_term_key(parts$variables, parts$labels),
        terms = length(random$terms), columns = length(random$columns)
      )
    }
  }
  found
}

# Whether a list of components holds the component of a grouping factor and
# a term, both given by name.
has_component <- function(components, factor, term) {
  any(vapply(components, function(component) {
    component$factor == factor && component$term == term
  }, NA))
}

# Whether a list of components holds the component of a grouping factor and
# a term given by the key of its variables, whatever the order in which the
# term writes them.
has_component_key <- function(components, factor, key) {
  any(vapply(components, function(component) {
    component$factor == factor && component$key == key
  }, NA))
}

# Whether a grouping factor is complex (documents.md, The description and
# the plots of a plan): it has two or more grouping variables, the last of
# which is a predictor of the IR, as complex_intercepts gives.
is_complex_factor <- function(grouping, predictors) {
  length(grouping) >= 2L && grouping[length(grouping)] %in% as.character(names(predictors))
}

# The grouping variables of every grouping factor of the ceiling and of the
# rungs, by the name of the factor.
plan_factor_groupings <- function(plan) {
  irs <- c(list(plan$ceiling$ir), lapply(plan$design$rungs, function(rung) rung$ir))
  found <- list()
  for (ir in irs) {
    for (random in ir$random) {
      if (is.null(named_member(found, random$factor))) {
        named_member(found, random$factor) <- as.character(unlist(random$grouping))
      }
    }
  }
  found
}

# A grouping factor as the description names it, by the name of the factor.
# A factor that no IR of the plan holds is named as it is written.
plan_group_text <- function(factor, groupings) {
  plan_group_from(named_member(groupings, factor) %||% factor)
}

# A grouping factor as the description names it, by its grouping variables:
# its variable, or the combinations of its variables. The plan does not
# record whether one grouping is nested in another or crossed with it, so
# the name says neither.
plan_group_from <- function(grouping) {
  if (length(grouping) == 1L) {
    return(plan_quote(grouping))
  }
  paste("the combinations of", plan_join(plan_quote(grouping)))
}
