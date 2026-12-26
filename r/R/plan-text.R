# The preregistration text of a plan (02-decisions.md, Q3) and the formula
# of an IR, which both packages write identically from the plan alone.

#' Write the preregistration text of a plan
#'
#' Writes the text that states a plan in words. The text gives the hashes of
#' the plan, the outcome access when it was frozen, the family of the model
#' with its link, any weights and the coding of each categorical predictor.
#' It then gives the ceiling with its counts, every rung of the ladder with
#' the step that leads to it, the protected set, the stopping rule, the
#' terminal state and each execution binding with its hash. Both packages
#' write the same text for the same plan. Plans written by 0.x releases are
#' not for preregistration, and the text says so. [describe_plan()] states
#' the same plan in plain words for a wider readership.
#'
#' @param plan A plan, as [validate_plan()] accepts it.
#' @return The text, a character string of lines that each end with a line
#'   feed.
#' @section Errors: The errors of [validate_plan()].
#' @family plans
#' @export
#' @examples
#' fixture <- pathology_zoo("Z05N")
#' plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
#' cat(preregistration_text(plan))
preregistration_text <- function(plan) {
  plan <- plan_for_text(plan)
  design <- plan$design
  rungs <- design$rungs
  quote <- plan_quote
  join <- plan_join
  count <- plan_count_text
  family <- design$family
  coding <- character(0)
  predictors <- rungs[[1L]]$ir$predictors
  for (i in seq_along(predictors)) {
    predictor <- predictors[[i]]
    if (isTRUE(predictor$frozen)) {
      coding <- c(coding, paste0(
        "Coding of ", quote(names(predictors)[i]), ": ", predictor$contrast,
        " contrasts against the reference level ", quote(level_label(predictor$reference)),
        ", one numeric column for each other level in every formula below."
      ))
    } else if (!is.null(predictor$centring) && predictor$centring$rule != "none") {
      coding <- c(coding, paste0("Centring of ", quote(names(predictors)[i]), ": at ",
                                 plan_centre_text(predictor$centring),
                                 ", in every formula below."))
    }
  }
  # No formula of the text writes the trials, the event level, the weights or
  # the sample columns that rung 0 does not read, so lines of their own name
  # them.
  response <- rungs[[1L]]$ir$response
  weights <- rungs[[1L]]$ir$weights
  sampled <- unlist(rungs[[1L]]$ir$sample_columns)
  lines <- c(
    "Analysis plan",
    "",
    paste0("Design-plan hash: ", plan$design_plan_hash),
    paste0("Plan version ", plan$plan_version, ", written by mixedcheck ",
           plan$versions$package, " (", plan$language, ") with registry ",
           plan$versions$registry, ", schemas ", plan$versions$schemas, " and canonicaliser ",
           plan$versions$canonicaliser, "."),
    paste("This plan is not for preregistration: plans written by 0.x releases are not,",
          "until the plan schema and the canonicaliser carry versions that later releases",
          "can verify."),
    if (plan$outcome_access == "T0") {
      "The plan was frozen without reading the outcome (T0)."
    } else {
      paste0("The plan was frozen after the outcome had been read at ", plan$outcome_access,
             ", so it was planned after outcome inspection.")
    },
    if (is.null(design$declaration_hash)) {
      "The plan was built without a declaration."
    } else {
      paste0("Declaration hash: ", design$declaration_hash)
    },
    paste0("Family: ", family$name, ", with the link ", family$link, switch(family$source,
      argument = ".",
      declaration = ", which the declared measurement of the response implies.",
      default = ", the default when no family is given."
    )),
    if (!is.null(response$trials)) {
      paste0("Response: ", quote(response$variable), " counts the events out of the trials in ",
             quote(response$trials), ", which no formula below writes.")
    } else if (!is.null(response$event_level)) {
      paste0("Response: ", quote(level_label(response$event_level)), " is the modelled event of ",
             quote(response$variable), ", which no formula below writes.")
    },
    if (!is.null(weights)) {
      paste0("Weights: each observation is weighted by ", quote(weights$variable),
             ", which no formula below writes.")
    },
    coding,
    if (length(sampled)) {
      paste0("Sample: every rung leaves out the rows with a missing value in ",
             join(quote(sampled)), ", which rung 0 does not read.")
    },
    "",
    "Ceiling",
    "",
    paste0("The design-implied ceiling is ", ir_formula(plan$ceiling$ir),
           ", and its identifiability verdict is ", plan$ceiling$verdict$value, ".")
  )
  for (factor in plan$ceiling$factors) {
    groups <- vapply(factor$terms, function(t) {
      paste(count(t$informative_groups, "informative groups"), "behind", quote(t$term))
    }, "")
    lines <- c(lines, paste0("Grouping factor ", quote(factor$factor), ": ",
                             count(factor$levels, "levels"), ", ",
                             count(factor$df_budget, "degrees of freedom between levels"),
                             " and ", join(groups), "."))
  }
  if (length(plan$ceiling$excluded)) {
    lines <- c(lines, paste0("Left out of rung 0 as not identifiable: ",
                             join(vapply(plan$ceiling$excluded, function(e) quote(e$term), "")),
                             "."))
  }
  lines <- c(lines, "", paste0("Ladder (", design$ladder, ")"), "")
  for (r in seq_along(rungs)) {
    rung <- rungs[[r]]
    head <- paste0("Rung ", r - 1L)
    if (!is.null(rung$step)) {
      terms <- join(vapply(rung$step$terms, quote, ""))
      head <- paste0(head, ", ", switch(rung$step$kind,
        decorrelate = paste("decorrelating", terms),
        complex_intercepts = {
          # The step names the whole block, of which it replaces the slope of
          # the last grouping variable of the complex factor that it adds.
          grouping <- added_complex_grouping(rungs[[r - 1L]]$ir, rung$ir)
          slope <- quote(grouping[length(grouping)])
          paste("replacing", if (length(grouping)) paste("the slope of", slope, "in"), terms,
                "by complex random intercepts, which restrict the correlations between",
                if (length(grouping)) paste("the levels of", slope) else "its levels",
                "to be non-negative")
        },
        drop_terms = paste("dropping", terms)
      ))
    }
    lines <- c(lines, paste0(head, ": ", ir_formula(rung$ir), " (", plan$verdicts[[r]]$value, ")."))
  }
  if (identical(design$ladder, "protected")) {
    reasons <- c(replication_unit = "replication unit", randomisation_unit = "randomisation unit",
                 focal_slope = "focal slope", focal_interaction_slope = "focal interaction slope",
                 cross_level_interaction_slope = "cross-level interaction slope")
    components <- vapply(design$protected, function(c) {
      what <- if (!length(c$variables)) {
        "the random intercept"
      } else {
        paste("the slope of", quote(term_name_of(unlist(c$variables))))
      }
      paste0(what, " by ", quote(c$factor), " (", reasons[[c$reason]], ")")
    }, "")
    rule <- design$rule
    parameters <- vapply(names(rule$parameters), function(name) {
      paste(name, rule$parameters[[name]])
    }, "")
    terminal <- switch(design$terminal$state,
      no_confirmatory_model = "no confirmatory model, which reports the failure",
      cluster_robust_cr2 = paste0("CR2 cluster-robust inference, clustered on ",
                                  quote(outer_factor(rungs[[1L]]$ir)),
                                  ", which is engine-specific")
    )
    lines <- c(lines,
      paste0("The ladder never removes the protected set: ", join(components), "."),
      paste0("Rung ", length(rungs) - 1L, " is the protected rung."),
      "",
      "Stopping rule and terminal state",
      "",
      paste0(if (length(rungs) == 1L) {
               "The ladder has one rung, so the confirmatory model is rung 0 and the stopping rule "
             } else {
               "The confirmatory model is the rung that the stopping rule "
             }, rule$id, ", version ", format_integer(rule$version),
             if (length(parameters)) paste0(" with ", join(parameters)) else "",
             if (length(rungs) == 1L) ", has no other to select." else
               ", selects from this ladder."),
      paste("The operating characteristics of the rule are known only for simulated",
            "conditions until its validation study has run."),
      paste0("If the protected rung fails, the analysis ends in the terminal state ",
             terminal, "."),
      if (length(rungs) > 1L) {
        paste("The selected rung is reported with the protected rung and the adjacent rung",
              "as pre-declared sensitivity analyses.")
      }
    )
  } else {
    lines <- c(lines,
      "",
      paste("Without a focal estimand for this model, the protected set cannot be defined, so",
            "the ladder is exploratory and no stopping rule is executed.")
    )
  }
  if (length(plan$bindings)) {
    lines <- c(lines, "", "Execution bindings", "")
    for (entry in plan$bindings) {
      binding <- entry$binding
      lines <- c(lines, paste0(
        binding$engine$name, " ", binding$engine$version, " (", binding$language, ")",
        if (!is.null(binding[["function"]])) paste0(", ", binding[["function"]]),
        if (!is.null(binding$family_call)) paste0(" with the family ", binding$family_call),
        if (identical(binding$priors, "engine_defaults")) {
          paste0(", with the default priors of ", binding$engine$name)
        },
        ": ", entry$hash
      ))
    }
  }
  paste0(paste(lines, collapse = "\n"), "\n")
}

# --- Phrases that the texts of a plan share ------------------------------------------

# A plan validated as validate_plan() validates it, with its members in
# canonical order, which the texts of a plan read.
plan_for_text <- function(plan) {
  plan <- validate_plan(plan)
  parse_json_bytes(canonical_bytes(mark_input_strings(plan), "hashable"), "hashable")
}

# x between single quotation marks.
plan_quote <- function(x) {
  paste0("'", x, "'")
}

# One item as it is, two as 'a and b' and more as 'a, b and c'.
plan_join <- function(items) {
  if (length(items) <= 1L) {
    return(paste(items, collapse = ""))
  }
  paste(paste(items[-length(items)], collapse = ", "), "and", items[length(items)])
}

# A count of a plan with its noun: the number, 'fewer than k' or, for a count
# that the privacy filter suppressed by another rule, a number that it
# withholds, followed by the rule between brackets when `rule` is TRUE. The
# noun `singular` follows a count of 1.
plan_count_text <- function(value, noun, singular = noun, rule = TRUE) {
  if (is.list(value) && !is.null(value$below)) {
    paste("fewer than", format_integer(value$below), noun)
  } else if (is.list(value)) {
    paste0("a number of ", noun, " that the privacy filter withholds",
           if (rule) paste0(" (", value$suppressed, ")") else "")
  } else {
    paste(format_integer(value), if (value == 1) singular else noun)
  }
}

# The grouping factor on which CR2 inference clusters: the one whose grouping
# variables every other grouping factor includes, which E7309 requires.
outer_factor <- function(ir) {
  groupings <- lapply(ir$random, function(term) as.character(unlist(term$grouping)))
  outer <- vapply(groupings, function(own) {
    all(vapply(groupings, function(g) all(own %in% g), NA))
  }, NA)
  ir$random[[which(outer)[1L]]]$factor
}

# Where a numeric predictor of a plan is centred: at its mean, since a plan
# holds the rule and not the constant, or at the value that the caller gave.
plan_centre_text <- function(centring) {
  if (centring$rule == "value") {
    return(centring$constant$value)
  }
  paste0("its mean over the design sample, rounded to ",
         format_integer(centring$significant_digits), " significant ",
         if (centring$significant_digits == 1) "digit" else "digits")
}

# The formula of an IR in the grammar of ir.md: the response, the fixed part
# by the names of its terms, the offsets and the random terms, where the
# terms that '||' has split from one term of a frozen factor are written as
# that term with '||'.
ir_formula <- function(ir) {
  response <- ir$response
  lhs <- if (is.null(response)) {
    ""
  } else {
    text <- formula_variable_text(response$variable)
    paste0(if (response$transform == "log") paste0("log(", text, ")") else text, " ")
  }
  terms <- vapply(ir$fixed$terms, function(t) t$name, "")
  fixed <- if (length(terms) && terms[1L] == "(Intercept)") c("1", terms[-1L]) else c("0", terms)
  offsets <- vapply(ir$offsets, function(o) {
    text <- formula_variable_text(o$variable)
    paste0("offset(", if (o$transform == "log") paste0("log(", text, ")") else text, ")")
  }, "")
  random <- character(0)
  previous <- NULL
  for (term in ir$random) {
    levels <- if (length(term$terms) == 1L) {
      Filter(Negate(is.null), lapply(term$terms[[1L]]$variables, function(v) v$level))
    }
    if (length(levels)) {
      variables <- vapply(term$terms[[1L]]$variables, function(v) v$variable, "")
      key <- paste(term$factor, paste(variables, collapse = "\001"), sep = "\002")
      if (!identical(key, previous)) {
        random <- c(random, paste0("(0 + ", term_name_of(variables), " || ", term$factor, ")"))
      }
      previous <- key
    } else {
      random <- c(random, paste0("(", term$name, ")"))
      previous <- NULL
    }
  }
  paste0(lhs, "~ ", paste(c(fixed, offsets, random), collapse = " + "))
}
