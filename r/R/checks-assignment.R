# The checks of the prefix assignment
# (spec/registry/checks/assignment.*.yaml).

# The assignment of a scope element (registry.md, Terms): the rows of the
# assignment, the rows of the design sample in which every label column of
# its unit and the assigned column are present, the level of the unit in
# each of these rows, numbered from 1 in the order of first appearance, the
# number of levels, the level of the assignment, declared or inferred with
# the parameter agreement, and the entry of the assignment block.
assignment_rows <- function(run, entry, element) {
  declaration <- run$declaration
  present <- function(member) assignment_member(declaration, element$column, member)
  labels <- unit_label_columns(declaration, element$unit)
  column <- comparison_form(element$column)
  rows <- run$design[!is.na(value_codes(run, c(labels, column), run$design))]
  unit <- value_codes(run, labels, rows)
  unit <- match(unit, unique(unit))
  assigned <- value_codes(run, column, rows)
  level <- present("level")
  source <- "declared"
  if (is.null(level)) {
    source <- "inferred_from_the_data"
    constant <- pooled_constancy(unit, assigned, agreement_fraction(entry))$constant
    level <- if (constant) "between_unit" else "within_unit"
  }
  list(rows = rows, unit = unit, count = max(c(unit, 0L)), assigned = assigned,
       level = level, source = source, randomised = isTRUE(present("randomised")),
       blocks = as.character(unlist(present("blocks"))))
}

# A member of the entry of the assignment block for a column, which the block
# lists once (declarations.md, E2004), or NULL when the entry lacks it or
# /provenance/inferred lists it.
assignment_member <- function(declaration, column, member) {
  assignment <- declaration[["assignment"]]
  i <- match(column, vapply(assignment, function(a) a[["column"]], ""))
  if (!declaration_inferred(declaration, path_pointer("assignment", i - 1L, member))) {
    assignment[[i]][[member]]
  }
}

# Whether the assignment checks apply to an assignment: its level is
# between_unit and some level of the unit has at least two rows of the
# assignment.
assignment_applies <- function(found) {
  found$level == "between_unit" && any(tabulate(found$unit) >= 2L)
}

# The checks of the prefix assignment are not available without an
# assignment block (declarations.md, assignment), or when every entry of the
# block counts as absent.
assignment_block_missing <- function(run) {
  !length(assignment_elements(run$declaration))
}

# assignment.constant_within_unit: the levels of the unit within which the
# assigned column takes more than one value.
audit_check_assignment_constant_within_unit <- function(run, entry, elements) {
  if (assignment_block_missing(run)) {
    return(check_unavailable("declaration_missing"))
  }
  lapply(elements, function(element) {
    found <- assignment_rows(run, entry, element)
    if (!assignment_applies(found)) {
      return(NULL)
    }
    cells <- !duplicated(pair_codes(found$unit, found$assigned))
    mixed <- sum(tabulate(found$unit[cells], nbins = found$count) > 1L)
    check_element(list(units = found$count, mixed_units = mixed, level_source = found$source),
                  rules = mixed > 0, rows = found$rows)
  })
}

# assignment.unit_in_random_part: whether a grouping factor divides the rows
# of the assignment into the levels of the unit and has a random term that
# spans an intercept there, and the grouping factors each of whose levels
# contains whole levels of the unit.
audit_check_assignment_unit_in_random_part <- function(run, entry, elements) {
  if (assignment_block_missing(run)) {
    return(check_unavailable("declaration_missing"))
  }
  lapply(elements, function(element) {
    found <- assignment_rows(run, entry, element)
    if (!assignment_applies(found) || !found$randomised) {
      return(NULL)
    }
    positions <- match(found$rows, run$design)
    coverage <- "absent"
    coarser <- character(0)
    for (factor in names(run$factors)) {
      code <- factor_levels(run, factor)$code[positions]
      pairs <- sum(!duplicated(pair_codes(found$unit, code)))
      if (pairs == found$count && pairs == length(unique(code))) {
        if (factor_spans_intercept(run, factor, positions)) {
          coverage <- "present"
        }
      } else if (pairs == found$count) {
        coarser <- c(coarser, factor)
      }
    }
    check_element(list(units = found$count, coverage = coverage, coarser_factors = coarser,
                       level_source = found$source),
                  rules = c(coverage == "absent" && length(coarser) > 0L, coverage == "absent"),
                  rows = found$rows)
  })
}

# Whether a random term of a grouping factor spans an intercept in the given
# rows of the design sample: it has one, or the sequential rule drops a column
# of ones placed after the columns of the term.
factor_spans_intercept <- function(run, factor, positions) {
  random <- run$ir$random
  for (t in which(vapply(random, function(term) identical(term$factor, factor), NA))) {
    if (random_term_has_intercept(random[[t]])) {
      return(TRUE)
    }
    values <- random_term_values(run, t)$values[positions, , drop = FALSE]
    if (!sequential_rule(cbind(values, 1))[ncol(values) + 1L]) {
      return(TRUE)
    }
  }
  FALSE
}

# assignment.design_df: the degrees of freedom between the levels of the unit
# after the fixed effects, J + r - k on the rows of the assignment, where k
# is the number of columns of X that the sequential rule keeps on these rows
# and r the within-level rank of those columns (within_level_rank()), and
# the declared blocks whose levels the fixed part does not separate.
audit_check_assignment_design_df <- function(run, entry, elements) {
  if (assignment_block_missing(run)) {
    return(check_unavailable("declaration_missing"))
  }
  units <- declared_units(run$declaration)
  lapply(elements, function(element) {
    found <- assignment_rows(run, entry, element)
    if (!assignment_applies(found)) {
      return(NULL)
    }
    x <- run$x[match(found$rows, run$design), , drop = FALSE]
    kept <- sequential_rule(x)
    within <- within_level_rank(x[, kept, drop = FALSE], found$unit, found$count)
    design_df <- found$count + sum(within) - sum(kept)
    blocks <- Filter(function(block) {
      !is.null(units[[block]]) &&
        !block_separated(x, value_codes(run, unit_label_columns(run$declaration, block),
                                        found$rows))
    }, found$blocks)
    statistics <- list(units = found$count, design_df = design_df,
                       missing_blocks = as.character(blocks), level_source = found$source)
    check_element(statistics, rules = c(design_df == 0, length(blocks) > 0L), rows = found$rows)
  })
}

# Whether the columns of X separate the levels of a block, whose codes are
# those of the rows of X, NA without a label: the sequential rule keeps no
# indicator column of a level after the columns of X, on the rows with a
# label. More levels than columns of X cannot all be separated.
block_separated <- function(x, code) {
  labelled <- !is.na(code)
  x <- x[labelled, , drop = FALSE]
  code <- match(code[labelled], unique(code[labelled]))
  count <- length(unique(code))
  if (count > ncol(x)) {
    return(FALSE)
  }
  indicators <- outer(code, seq_len(count), "==") + 0
  !any(sequential_rule(cbind(x, indicators))[ncol(x) + seq_len(count)])
}
