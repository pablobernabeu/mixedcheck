# The plots of a plan (docs/spec/documents.md, The description and the plots
# of a plan): the cells of each plot, which both packages compute
# identically from the plan alone, and their drawing with base graphics.

#' Plot the random effects of a plan
#'
#' Draws the random effects of a plan with base graphics on the current
#' device. The plot 'random_effects', the default, shows each grouping
#' factor of the ceiling with each term, the intercept first. It shows
#' whether rung 0 has a random effect of the term, or whether the ceiling
#' has one that rung 0 leaves out because the design cannot tell it apart
#' from the other parts of the model. Otherwise, it shows why the ceiling has no
#' random slope of the term. A term of one variable is then constant within
#' the groups, and an interaction has a variable that does not vary within
#' them. The plot 'ladder' shows the random effects that each rung holds,
#' correlated or uncorrelated, and, for each execution binding, whether its
#' engine can express the rung. A random effect is the same in every rung
#' whatever the order in which a rung writes the variables of its term.
#'
#' Each cell is a box, set apart from its neighbours by a white gap and
#' labelled in words, so that no state is told by colour alone. In the plot
#' 'random_effects', the label 'in rung 0' is white on blue, 'excluded' black
#' on vermillion, and 'constant', for a term of one variable, and 'not all
#' vary', for an interaction, black on white. In the plot 'ladder',
#' 'correlated' is white on blue and 'uncorrelated' black on bluish green,
#' and a random effect that the rung lacks leaves its box white and empty.
#' The rows of the engines, set apart by a gap, read 'yes' or 'no'. Each
#' colour reaches at least 3:1 contrast against white. A thick black frame
#' marks each box that holds a random effect that the plan protects.
#'
#' The legend explains the states that the plot draws. Its key for the
#' protected random effects is a blue box with the thick frame. Since only
#' their words tell white boxes apart, the keys for 'constant' and 'not all
#' vary' read those words, and the key for the engines reads 'yes'. The
#' legend stands on the right of the grid when it takes at most half the
#' width of the figure and leaves the labels of the boxes their full size,
#' and below the grid otherwise.
#'
#' Each grouping factor is labelled with its grouping variables, joined by
#' ':' without the backquotes of the formula. A factor of the ceiling also
#' shows its number of groups in short form, such as '12 groups', 'fewer
#' than 10 groups' or 'groups withheld'. Every text is ASCII, with each other
#' character of a name written as its code point, such as `<U+00E9>`.
#'
#' The texts shrink to fit a small device. The labels in the boxes shrink no
#' further than 0.6 of the size of the text, and the other labels no further
#' than half of it. A long label of a row is wrapped after the name of its
#' grouping factor, and a long label of a column is wrapped before its number
#' of groups or rotated. A plan with many terms, factors or rungs reads best
#' on a large device.
#'
#' Like [describe_plan()], the plot reads the plan alone, never the data. It
#' moves to the figure region that it fills before it sets its margins, and
#' it restores them on exit. It can thus fill one panel of a layout, such as
#' one set by `par(mfrow = c(1, 2))` or [graphics::layout()].
#'
#' @inheritParams preregistration_text
#' @param which The plot to draw: 'random_effects', the default, or 'ladder'.
#' @return The cells of the plot, invisibly, as a data frame with one row for
#'   each cell. Its columns are `factor` (the name of the grouping factor),
#'   `term` (the name of the term, '(Intercept)' for the intercept), `state`
#'   and `protected` (a logical column). For 'random_effects', the rows go
#'   through the terms of each factor in turn, and `state` is 'rung_0',
#'   'excluded', 'constant' or 'not_all_vary'. The list column `levels`
#'   holds the number of groups of the factor as the plan records it, a
#'   number or, for a count that the privacy filter suppressed, a list such
#'   as `list(below = 10)`. For 'ladder', the rows go through the random
#'   effects of each rung in turn, and `rung` is the rung, counted from 0.
#'   Each `term` is named as the fixed term with the same variables is named,
#'   and `state` is 'correlated', 'uncorrelated' or 'absent'.
#' @section Errors: The errors of [validate_plan()]. A `which` other than
#'   'random_effects' or 'ladder' gives an ordinary error, and so does a
#'   device or panel too small for the plot, such as one of 2 by 2 inches. A
#'   device too small for the labels of the boxes at 0.6 of the size of the
#'   text gives a warning, and the labels are drawn at that size.
#' @family plans
#' @importFrom graphics axis grconvertX grconvertY par plot.new plot.window rect
#' @importFrom graphics strwidth text title
#' @importFrom grDevices grey
#' @export
#' @examples
#' fixture <- pathology_zoo("Z05N")
#' plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
#' # Each plot returns its cells, which state in text what the figure shows.
#' cells <- plot_plan(plan)
#' cells
#' ladder <- plot_plan(plan, "ladder")
#' ladder
plot_plan <- function(plan, which = c("random_effects", "ladder")) {
  which <- plot_which(which)
  plan <- plan_for_text(plan)
  found <- plot_cells(plan, which)
  if (which == "random_effects") {
    plot_random_effects(plan, found$cells)
  } else {
    plot_ladder(plan, found)
  }
  invisible(plot_cell_frame(found$cells, which))
}

# The cells of a plot of a plan, which the parity harness compares across
# the packages (documents.md, The description and the plots of a plan). They
# form a list with `cells`, a list of records, and `availability`, a list of
# records that only the plot 'ladder' fills.
plan_plot_cells <- function(plan, which) {
  which <- plot_which(which)
  plot_cells(plan_for_text(plan), which)
}

# The plot that `which` names, or an ordinary error. The default of
# plot_plan(), both names, is the first.
plot_which <- function(which) {
  if (identical(which, c("random_effects", "ladder"))) {
    return("random_effects")
  }
  if (!is_string(which) || !which %in% c("random_effects", "ladder")) {
    stop("'which' must be 'random_effects' or 'ladder'.", call. = FALSE)
  }
  which
}

# --- Cells ----------------------------------------------------------------------------

# The cells of a plot of a validated plan. A record of 'random_effects' has
# the members factor, levels, term, state and protected, for each factor of
# the ceiling and each row, the intercept and then each fixed term in term
# order. A record of 'ladder' has rung, factor, term, state and protected,
# for each rung and each component of any rung, and one of the availability
# has engine, version, rung and available, for each binding and each rung.
# Two components are the same when they have the same factor and the same
# set of variables, each with its level.
plot_cells <- function(plan, which) {
  design <- plan$design
  rungs <- design$rungs
  groupings <- plan_factor_groupings(plan)
  predictors <- rungs[[1L]]$ir$predictors
  fixed <- plan_fixed_terms(rungs[[1L]]$ir)$terms
  protected_cell <- function(factor, variables, state) {
    grouping <- named_member(groupings, factor) %||% factor
    state != "absent" &&
      cell_protected(factor, grouping, variables, design$protected, predictors)
  }
  if (which == "random_effects") {
    in_ceiling <- ir_components(plan$ceiling$ir)
    in_rung_0 <- ir_components(rungs[[1L]]$ir)
    rows <- c(list(list(term = "(Intercept)", variables = character(0),
                        labels = character(0))),
              lapply(fixed, function(term) {
                variables <- vapply(term$variables, function(v) v[["variable"]], "")
                list(term = term$name, variables = variables,
                     labels = rep(NA_character_, length(variables)))
              }))
    cells <- list()
    for (f in plan$ceiling$factors) {
      for (row in rows) {
        state <- if (holds_component(in_rung_0, f$factor, row)) {
          "rung_0"
        } else if (holds_component(in_ceiling, f$factor, row)) {
          "excluded"
        } else if (length(row$variables) >= 2L) {
          "not_all_vary"
        } else {
          "constant"
        }
        cells[[length(cells) + 1L]] <- list(
          factor = f$factor, levels = f$levels, term = row$term, state = state,
          protected = protected_cell(f$factor, row$variables, state)
        )
      }
    }
    return(list(cells = cells, availability = list()))
  }
  components <- ladder_components(plan, fixed)
  cells <- list()
  for (r in seq_along(rungs)) {
    held <- ir_components(rungs[[r]]$ir)
    for (component in components) {
      found <- Filter(function(x) {
        x$factor == component$factor && same_term(x, component)
      }, held)
      state <- if (!length(found)) {
        "absent"
      } else if (found[[1L]]$terms >= 2L) {
        "correlated"
      } else {
        "uncorrelated"
      }
      cells[[length(cells) + 1L]] <- list(
        rung = r - 1L, factor = component$factor, term = component$name, state = state,
        protected = protected_cell(component$factor, component$variables, state)
      )
    }
  }
  availability <- list()
  for (entry in plan$bindings) {
    binding <- entry$binding
    for (r in seq_along(binding$rungs)) {
      availability[[length(availability) + 1L]] <- list(
        engine = binding$engine$name, version = binding$engine$version, rung = r - 1L,
        available = identical(binding$rungs[[r]]$availability$value, "available")
      )
    }
  }
  list(cells = cells, availability = availability)
}

# Whether two terms, each with its variables and the labels of the levels
# that they carry, NA for none, have the same set of variables, each with
# its level, whatever the order in which they write them.
same_term <- function(a, b) {
  identity <- function(term) {
    ifelse(is.na(term$labels), term$variables, paste0(term$variables, "\001", term$labels))
  }
  length(a$variables) == length(b$variables) && setequal(identity(a), identity(b))
}

# Whether a list of components holds a component of a grouping factor, given
# by name, with the same term as `term`.
holds_component <- function(components, factor, term) {
  any(vapply(components, function(component) {
    component$factor == factor && same_term(component, term)
  }, NA))
}

# The components of the rungs of a plan in the order of the plot 'ladder'.
# They go by grouping factor, those of the ceiling in IR order, each
# followed by the complex factors whose parent it is. Any other factor comes
# last. The complex and the other factors keep the order in which they first
# appear in the rungs. Within a factor, the intercept comes first and the
# other terms follow in the order in which they first appear. Each component
# holds the name of its term, `name`, as the fixed terms `fixed` name it.
ladder_components <- function(plan, fixed) {
  seen <- list()
  for (rung in plan$design$rungs) {
    for (component in ir_components(rung$ir)) {
      if (!any(vapply(seen, function(x) {
        x$factor == component$factor && same_term(x, component)
      }, NA))) {
        component$complex <- is_complex_factor(component$grouping, rung$ir$predictors)
        component$name <- component_name(component, fixed)
        seen[[length(seen) + 1L]] <- component
      }
    }
  }
  factors <- unique(vapply(seen, function(x) x$factor, ""))
  parent_of <- vapply(factors, function(factor) {
    first <- Filter(function(x) x$factor == factor, seen)[[1L]]
    if (!first$complex) {
      return(NA_character_)
    }
    grouping <- first$grouping
    paste(formula_variable_text(grouping[-length(grouping)]), collapse = ":")
  }, "", USE.NAMES = FALSE)
  # A complex factor that the formula writes itself is a factor of the
  # ceiling and stands there, not again after its parent.
  ceiling <- vapply(plan$ceiling$factors, function(f) f$factor, "")
  ordered <- character(0)
  for (factor in ceiling) {
    ordered <- c(ordered, factors[factors == factor],
                 factors[!is.na(parent_of) & parent_of == factor & !factors %in% ceiling])
  }
  ordered <- c(ordered, factors[!factors %in% ordered])
  unlist(lapply(ordered, function(factor) {
    own <- Filter(function(x) x$factor == factor, seen)
    intercept <- vapply(own, function(x) !length(x$variables), NA)
    c(own[intercept], own[!intercept])
  }), recursive = FALSE)
}

# The name of the term of a component: that of the fixed term with the same
# set of variables, each variable followed by the level that it carries, or
# the term's own name when no fixed term has that set.
component_name <- function(component, fixed) {
  if (!length(component$variables)) {
    return("(Intercept)")
  }
  for (term in fixed) {
    variables <- vapply(term$variables, function(v) v[["variable"]], "")
    if (length(variables) == length(component$variables) &&
        setequal(variables, component$variables)) {
      return(term_name_of(variables, component$labels[match(variables, component$variables)]))
    }
  }
  component$term
}

# Whether a cell that is not absent is protected: a protected component has
# its factor and the set of variables of its term, or, for the intercept of
# a complex factor, has the factor's parent and its last grouping variable.
cell_protected <- function(factor, grouping, variables, protected, predictors) {
  k <- length(grouping)
  parent <- if (!length(variables) && is_complex_factor(grouping, predictors)) {
    paste(formula_variable_text(grouping[-k]), collapse = ":")
  }
  any(vapply(protected, function(component) {
    wanted <- as.character(unlist(component$variables))
    (identical(component$factor, factor) && length(wanted) == length(variables) &&
       setequal(wanted, variables)) ||
      (!is.null(parent) && identical(component$factor, parent) &&
         identical(wanted, grouping[k]))
  }, NA))
}

# The cells as the data frame that plot_plan() returns.
plot_cell_frame <- function(cells, which) {
  column <- function(name, value) vapply(cells, function(cell) cell[[name]], value)
  frame <- data.frame(factor = column("factor", ""), term = column("term", ""),
                      state = column("state", ""), protected = column("protected", NA),
                      stringsAsFactors = FALSE)
  if (which == "random_effects") {
    frame$levels <- I(lapply(cells, function(cell) cell$levels))
    frame[c("factor", "levels", "term", "state", "protected")]
  } else {
    frame$rung <- column("rung", 0L)
    frame[c("rung", "factor", "term", "state", "protected")]
  }
}

# --- Drawing --------------------------------------------------------------------------

# The look of the boxes of each state, after the rules for figures of
# 02-decisions.md (Q5): the fill, the colour of the label and the label.
# The label names the state in words, so that no state is told by colour
# alone. Blue #0072B2, vermillion #D55E00 and bluish green #009E73 each
# reach at least 3:1 against white, and a white box has a grey outline. Each
# label reaches 4.5:1 against its fill, so 'excluded' is black on
# vermillion. The states 'yes' and 'no' are those of the availability of a
# rung to an engine, and 'protected' is the blue box of the key of the
# protected cells.
plot_styles <- list(
  rung_0 = c(fill = "#0072B2", text = "white", label = "in rung 0"),
  excluded = c(fill = "#D55E00", text = "black", label = "excluded"),
  constant = c(fill = "white", text = "black", label = "constant"),
  not_all_vary = c(fill = "white", text = "black", label = "not all vary"),
  correlated = c(fill = "#0072B2", text = "white", label = "correlated"),
  uncorrelated = c(fill = "#009E73", text = "black", label = "uncorrelated"),
  absent = c(fill = "white", text = "black", label = ""),
  yes = c(fill = "white", text = "black", label = "yes"),
  no = c(fill = "white", text = "black", label = "no"),
  protected = c(fill = "#0072B2", text = "white", label = "")
)

# The keys of the legend for the states of each plot, in their order. The
# specification leaves these texts, the titles and the labels of the axes to
# the packages, which keep them alike.
plot_keys_of <- list(
  random_effects = c(rung_0 = "In rung 0", excluded = "Excluded: left out of rung 0",
                     constant = "Constant within the groups",
                     not_all_vary = "Not every variable of the term varies within the groups"),
  ladder = c(correlated = "Correlated", uncorrelated = "Uncorrelated", absent = "Absent")
)

# The keys of the legend of a plot: one for each state that its cells take
# and one for the frame of the protected cells when a cell is protected.
# Since only their words tell white boxes apart, the box of a key whose
# state is white reads the word of that state. With `engines`, a last key
# stands for the cells of availability, and its box reads 'yes'.
plot_legend_keys <- function(cells, which, engines = FALSE) {
  states <- vapply(cells, function(cell) cell$state, "")
  labels <- plot_keys_of[[which]]
  keys <- lapply(names(labels)[names(labels) %in% states], function(state) {
    style <- plot_styles[[state]]
    list(label = labels[[state]], state = state,
         word = style[["fill"]] == "white" && nzchar(style[["label"]]))
  })
  if (any(vapply(cells, function(cell) cell$protected, NA))) {
    keys[[length(keys) + 1L]] <- list(label = "Protected", state = "protected", protected = TRUE)
  }
  if (engines) {
    keys[[length(keys) + 1L]] <- list(label = "Engine can express the rung: yes or no",
                                      state = "yes", word = TRUE)
  }
  keys
}

# The width in inches of the box of each key: 0.36 inches, or enough for
# the widest word that a key reads with 0.05 inches on each side.
plot_key_box <- function(keys) {
  words <- vapply(keys, function(key) {
    if (isTRUE(key$word)) plot_styles[[key$state]][["label"]] else ""
  }, "")
  max(0.36, strwidth(words, units = "inches", cex = 0.6) + 0.1)
}

# Draws a box of a state between the user coordinates `x` and `y`: its
# fill, a thick black frame when it is protected and otherwise a grey
# outline when it is white, and its label, if any, in the middle.
plot_box <- function(x, y, style, protected, cex, label = style[["label"]]) {
  white <- style[["fill"]] == "white"
  rect(x[1L], y[1L], x[2L], y[2L], col = style[["fill"]],
       border = if (protected) "black" else if (white) grey(0.5) else NA,
       lwd = if (protected) 3 else 1, ljoin = "mitre", xpd = NA)
  if (nzchar(label)) {
    text(mean(x), mean(y), label, col = style[["text"]], cex = cex, xpd = NA)
  }
  invisible()
}

# The number of groups of a factor in short form: '1 group', 'n groups',
# 'fewer than k groups' for a count below k, or 'groups withheld' for a
# count that the privacy filter suppressed by another rule.
plot_groups_text <- function(value) {
  if (is.list(value) && !is.null(value$below)) {
    paste("fewer than", format_integer(value$below), "groups")
  } else if (is.list(value)) {
    "groups withheld"
  } else {
    paste(format_integer(value), if (value == 1) "group" else "groups")
  }
}

# The label of a grouping factor, made ASCII: its grouping variables joined
# by ':', without the backquotes of the formula. For a factor of the
# ceiling, its number of groups follows between brackets after `space`,
# which is a space or, for a label wrapped onto two lines, a line feed.
plot_factor_label <- function(plan, factor, groupings = plan_factor_groupings(plan),
                              space = " ") {
  label <- plot_ascii(paste(named_member(groupings, factor) %||% factor, collapse = ":"))
  factors <- vapply(plan$ceiling$factors, function(f) f$factor, "")
  i <- match(factor, factors)
  if (!is.na(i)) {
    label <- paste0(label, space, "(", plot_groups_text(plan$ceiling$factors[[i]]$levels), ")")
  }
  label
}

# The plot 'random_effects': a row for each term and a column for each
# grouping factor of the ceiling.
plot_random_effects <- function(plan, cells) {
  terms <- unique(vapply(cells, function(cell) cell$term, ""))
  factors <- unique(vapply(cells, function(cell) cell$factor, ""))
  groupings <- plan_factor_groupings(plan)
  grid <- lapply(cells, function(cell) {
    list(row = match(cell$term, terms), column = match(cell$factor, factors),
         state = cell$state, protected = cell$protected)
  })
  label <- function(space) {
    vapply(factors, plot_factor_label, "", plan = plan, groupings = groupings, space = space,
           USE.NAMES = FALSE)
  }
  plot_grid(
    rows = plot_ascii(terms), columns = label(" "), wrapped_columns = label("\n"),
    grid = grid, title = "Random effects of rung 0", xlab = "Grouping factor", ylab = "Term",
    keys = plot_legend_keys(cells, "random_effects")
  )
}

# The plot 'ladder': a row for each component of any rung and a column for
# each rung. Below them, set apart by a gap, a row for each binding has
# boxes that read 'yes' where the engine can express the rung and 'no' where
# it cannot. A long label of a row can be wrapped after the label of its
# factor. The texts of the legend, the title and the axes are those of the
# Python package.
plot_ladder <- function(plan, found) {
  cells <- found$cells
  groupings <- plan_factor_groupings(plan)
  ids <- paste(vapply(cells, function(cell) cell$factor, ""),
               vapply(cells, function(cell) cell$term, ""), sep = "\001")
  components <- unique(ids)
  first <- match(components, ids)
  heads <- vapply(first, function(i) {
    paste0(plot_factor_label(plan, cells[[i]]$factor, groupings), ":")
  }, "")
  terms <- plot_ascii(vapply(first, function(i) cells[[i]]$term, ""))
  engines <- plot_ascii(vapply(plan$bindings, function(entry) {
    binding <- entry$binding
    paste0(binding$engine$name, " ", binding$engine$version, " (", binding$language, ")")
  }, ""))
  grid <- lapply(seq_along(cells), function(i) {
    list(row = match(ids[i], components), column = cells[[i]]$rung + 1L,
         state = cells[[i]]$state, protected = cells[[i]]$protected)
  })
  # The records of the availability come binding by binding, each with one
  # for each rung.
  per_binding <- length(plan$design$rungs)
  for (i in seq_along(found$availability)) {
    record <- found$availability[[i]]
    grid[[length(grid) + 1L]] <- list(
      row = length(components) + (i - 1L) %/% per_binding + 1L, column = record$rung + 1L,
      state = if (record$available) "yes" else "no", protected = FALSE
    )
  }
  plot_grid(
    rows = c(paste(heads, terms), engines), wrapped = c(paste0(heads, "\n", terms), engines),
    split = length(components), columns = as.character(seq_along(plan$design$rungs) - 1L),
    grid = grid, title = "Random effects of each rung", xlab = "Rung",
    ylab = if (length(engines)) "Random effect or engine" else "Random effect",
    keys = plot_legend_keys(cells, "ladder", engines = length(engines) > 0L)
  )
}

# Draws a grid of cells with base graphics. The labels of the rows stand on
# the left and those of the columns below, wrapped or turned when they
# would overlap. Each entry of `grid` is a box, set apart from its
# neighbours by a white gap, and the legend shows `keys`. Every text is
# ASCII already. The rows after the first `split` are set apart from the
# others by a gap of half a row, and `wrapped` and `wrapped_columns` hold
# the labels of the rows and of the columns as they read when wrapped. The
# plot moves to its figure region first and then sizes its margins for
# that region, so that it can fill one panel of a layout. For each place of
# the legend, the labels of the rows are wrapped when that makes the
# smallest label of the grid larger. As in the Python package, the legend
# stands on the right of the grid when it takes at most half the width of
# the figure and leaves the labels of the boxes their full size. Otherwise
# it stands wherever the smallest label of the grid is the larger. The plot
# restores on exit the graphical parameters that it sets. The layout and the
# drawing run in draw_grid() through recordGraphics(), so that a device that
# replays its display list, as a resized plot window and the figures of
# pkgdown's examples do, lays the plot out again for its own size.
# draw_grid() returns how the plot fitted, and the error or the warning is
# raised here, once recordGraphics() has returned, since an error inside it
# would leave the device locked.
plot_grid <- function(rows, columns, grid, title, xlab, ylab, keys, wrapped = rows,
                      split = length(rows), wrapped_columns = columns) {
  # plot.new() comes first, because the layout reads the size of the figure
  # region of the panel that the plot fills.
  old <- par(mai = c(0, 0, 0, 0), xpd = FALSE)
  on.exit(par(old))
  plot.new()
  fit <- grDevices::recordGraphics(
    draw_grid(rows, columns, grid, title, xlab, ylab, keys, wrapped, split, wrapped_columns),
    list(rows = rows, columns = columns, grid = grid, title = title, xlab = xlab, ylab = ylab,
         keys = keys, wrapped = wrapped, split = split, wrapped_columns = wrapped_columns),
    asNamespace("mixedcheck")
  )
  if (identical(fit, "too small")) {
    stop("The device or panel is too small for this plot.", call. = FALSE)
  }
  if (identical(fit, "cramped")) {
    warning("The device is too small for the labels of the boxes, so draw the plot on a ",
            "larger device.", call. = FALSE)
  }
  invisible()
}

# Lays out and draws the grid of plot_grid() in the figure region that
# plot_grid() has opened. It returns "too small", before drawing anything,
# when no layout fits, "cramped" when the labels of the boxes overflow them
# at their smallest size, and "fitted" otherwise.
draw_grid <- function(rows, columns, grid, title, xlab, ylab, keys, wrapped, split,
                      wrapped_columns) {
  key_labels <- vapply(keys, function(key) key$label, "")
  inside <- vapply(grid, function(entry) plot_styles[[entry$state]][["label"]], "")
  inside <- unique(inside[nzchar(inside)])
  n <- length(rows)
  depth <- n + if (split < n) 0.5 else 0
  key_box <- plot_key_box(keys)
  layouts <- lapply(c(FALSE, TRUE), function(below) {
    flat <- plot_layout(rows, 1L, columns, wrapped_columns, key_labels, inside, depth, below,
                        key_box)
    if (identical(wrapped, rows)) {
      return(flat)
    }
    tall <- plot_layout(wrapped, 2L, columns, wrapped_columns, key_labels, inside, depth,
                        below, key_box)
    if (tall$smallest > flat$smallest + 0.02) tall else flat
  })
  right <- layouts[[1L]]
  under <- layouts[[2L]]
  layout <- if (right$box_cex >= 0.8) {
    right
  } else if (under$smallest > right$smallest + 0.02) {
    under
  } else {
    right
  }
  if (!is.finite(layout$smallest)) {
    return("too small")
  }
  # The labels in the boxes shrink no further than 0.6 of the size of the
  # text, and plot_grid() warns when they then overflow their boxes.
  cramped <- layout$box_cex < 0.6 && layout$cramped
  if (layout$box_cex < 0.6) {
    layout$box_cex <- 0.6
  }
  line <- par("csi")
  par(mai = layout$mai)
  plot.window(xlim = c(0, length(columns)), ylim = c(0, depth), xaxs = "i", yaxs = "i")
  # Row 1 is at the top, the rows after `split` lie half a row lower, and
  # the gap is converted from inches to the units of each axis.
  top <- depth - seq_len(n) + 1 - ifelse(seq_len(n) > split, 0.5, 0)
  step <- layout$gap * c(length(columns), depth) / par("pin")
  for (entry in grid) {
    x <- entry$column - c(1, 0) + c(1, -1) * step[1L]
    y <- top[entry$row] - c(1, 0) + c(1, -1) * step[2L]
    plot_box(x, y, plot_styles[[entry$state]], entry$protected, layout$box_cex)
  }
  # The labels of the rows and of the columns stand half a line from the
  # grid, and the lines of a wrapped label of a column run down from there.
  # They are sized to fit their cells, so axis() is told to draw each of
  # them, even where its default spacing would leave some out.
  if (layout$turned) {
    axis(1, at = seq_along(columns) - 0.5, labels = layout$columns, tick = FALSE, line = -0.5,
         las = 2, cex.axis = layout$column_cex, gap.axis = -1)
  } else {
    axis(1, at = seq_along(columns) - 0.5, labels = layout$columns, tick = FALSE, line = -1,
         padj = 1, las = 1, cex.axis = layout$column_cex)
  }
  axis(2, at = top - 0.5, labels = layout$rows, tick = FALSE, line = -0.5, las = 1,
       cex.axis = layout$row_cex, gap.axis = -1)
  # The title is centred over the grid and shrinks to stay within the
  # figure, and the title of the rows stands outside their widest label and
  # shrinks to the height of the figure.
  centre <- mean(grconvertX(c(0, 1), "npc", "nfc"))
  room <- 1.9 * min(centre, 1 - centre) * par("fin")[1L]
  main_cex <- par("cex.main")
  needed <- strwidth(title, units = "inches", cex = main_cex, font = par("font.main"))
  title(main = title, cex.main = if (needed > room) main_cex * room / needed else main_cex)
  title(xlab = xlab, line = layout$axis / line - 1)
  long <- strwidth(ylab, units = "inches", cex = par("cex.lab"))
  high <- 0.95 * par("fin")[2L]
  title(ylab = ylab, line = layout$mai[2L] / line - 1,
        cex.lab = if (long > high) par("cex.lab") * high / long else par("cex.lab"))
  plot_keys(keys, key_labels, layout)
  if (cramped) "cramped" else "fitted"
}

# The layout of a grid of `depth` rows deep with its legend on the right or
# below. The labels of its rows, `rows`, have up to `lines` lines, and those
# of its columns read `columns`, or `wrapped_columns` on two lines. `cex` is
# the size of the labels of the legend, `box_cex` that of the labels in the
# boxes, `row_cex` that of the labels of the rows and `column_cex` that of
# the labels of the columns. `smallest` is the
# smallest of these, and `cramped` tells whether the labels of the boxes
# overflow them at 0.6 of the size of the text. `rows` and `columns` are
# the labels as drawn, `mai` the margins in inches and `turned` whether the
# labels of the columns are turned. `axis` is the depth in inches of the
# labels of the columns and the title of their axis, and `gap` the white
# gap in inches that a box leaves on each side. For a legend below, `lines`
# holds the keys of each of its lines and `widths` the width in inches of
# each key. A key is a box `key_box` inches wide, from plot_key_box(), and
# its label 0.1 inches after it. On the right, the keys stand 0.15 inches
# from the grid, 0.3 inches
# apart, and below it, 0.3 inches apart on each line. A layout that leaves
# the grid no room, or whose legend on the right takes more than half the
# width of the figure or more than its height, has a `box_cex` of -Inf.
plot_layout <- function(rows, lines, columns, wrapped_columns, key_labels, inside, depth,
                        below, key_box = 0.36) {
  line <- par("csi")
  size <- par("fin")
  height <- par("cin")[2L]
  width <- function(labels, cex) max(0, strwidth(labels, units = "inches", cex = cex))
  # The size that makes labels of `needed` inches at the size `cex` fit
  # `room` inches, down to half the size of the text.
  fit <- function(cex, needed, room) if (needed > room) max(0.5, cex * room / needed) else cex
  beside <- if (below) 0.1 else key_box + 0.35
  # The labels of the columns and of the legend are drawn at 0.8 of the size
  # of the text. They are smaller when a key would not fit the width of the
  # figure or a legend on the right would take more than half of it.
  cex <- fit(0.8, width(key_labels, 0.8), size[1L] - 0.66)
  if (!below) {
    cex <- fit(cex, width(key_labels, cex), 0.5 * size[1L] - beside)
  }
  # The labels of the rows take at most 0.45 of the width of the figure,
  # with 2.7 lines for the title of their axis, and shrink to fit it. Below
  # half the size of the text, the margin grows to fit them instead.
  row_cex <- fit(0.8, width(rows, 0.8), 0.45 * size[1L] - 2.7 * line)
  left <- width(rows, row_cex) + 2.7 * line
  right <- if (below) 0.1 else width(key_labels, cex) + beside
  # A label of a column wider than its cell is wrapped onto two lines before
  # its number of groups, when it then fits at 0.6 of the size of the text
  # or more. Otherwise the labels are turned, and then shrink to fit 0.4 of
  # the height of the figure.
  span <- (size[1L] - left - right) / length(columns)
  column_cex <- cex
  column_lines <- 1L
  turned <- width(columns, cex) > 0.9 * span
  if (turned && !identical(wrapped_columns, columns)) {
    wrapped_cex <- min(cex, 0.9 * span / width(wrapped_columns, 1))
    if (wrapped_cex >= 0.6) {
      columns <- wrapped_columns
      column_cex <- wrapped_cex
      column_lines <- 2L
      turned <- FALSE
    }
  }
  if (turned) {
    column_cex <- fit(cex, width(columns, cex), 0.4 * size[2L] - 2.3 * line)
  }
  axis <- (if (turned) width(columns, column_cex) else (column_lines - 0.2) * line) +
    2.3 * line
  # The keys of a legend below fill lines 0.3 inches deep across the width
  # of the figure.
  key_lines <- NULL
  widths <- key_box + 0.1 + vapply(key_labels, width, 0, cex = cex, USE.NAMES = FALSE)
  if (below) {
    key_lines <- list(integer(0))
    for (i in seq_along(key_labels)) {
      current <- c(key_lines[[length(key_lines)]], i)
      if (length(current) > 1L &&
          sum(widths[current]) + 0.3 * (length(current) - 1L) > size[1L] - 0.2) {
        key_lines[[length(key_lines) + 1L]] <- i
      } else {
        key_lines[[length(key_lines)]] <- current
      }
    }
  }
  bottom <- axis + 0.3 * length(key_lines)
  top <- 2 * line
  cell <- (size - c(left + right, bottom + top)) / c(length(columns), depth)
  gap <- min(0.03, 0.1 * min(cell))
  # The labels in the boxes, those of the rows and the turned labels of the
  # columns shrink to fit their cells. A label in a box takes at most three
  # quarters of its width, which leaves room for a thick frame. A label of a
  # row or a turned label of a column takes 0.8 of the height of a line of
  # text, and a wrapped label of a row a line more. A layout whose grid has
  # no room, or whose legend on the right does not fit the figure, is never
  # taken.
  box_cex <- cex
  cramped <- FALSE
  if (any(cell <= 0) || bottom + top > 0.8 * size[2L] || right > 0.5 * size[1L] ||
      (!below && 0.3 * length(key_labels) > size[2L] - top) || left + right >= size[1L]) {
    box_cex <- -Inf
  } else {
    if (length(inside)) {
      inner <- cell - 2 * gap
      box_cex <- min(cex, 0.75 * inner[1L] / width(inside, 1), inner[2L] / height)
      cramped <- 0.6 * width(inside, 1) > inner[1L] - 0.04 || 0.6 * height > inner[2L]
    }
    row_cex <- max(0.5, min(row_cex, cell[2L] / ((lines - 0.2) * height)))
    if (turned) {
      column_cex <- min(column_cex, cell[1L] / (0.8 * height))
    }
  }
  list(cex = cex, box_cex = box_cex, row_cex = row_cex, column_cex = column_cex,
       smallest = min(box_cex, row_cex, column_cex), cramped = cramped, rows = rows,
       columns = columns,
       mai = c(bottom, left, top, right), turned = turned, axis = axis, gap = max(gap, 0),
       lines = key_lines, widths = widths, key_box = key_box)
}

# The legend: for each key, a box of its state, framed for the key of the
# protected random effects and holding the label of its state when the key
# asks for it, followed by the key's label. On the right, the keys stand in
# one column from the top of the grid, and below, in the lines of the
# layout, each centred under the grid as far as the figure allows.
plot_keys <- function(keys, labels, layout) {
  inch_x <- diff(grconvertX(c(0, 1), "inches", "user"))
  inch_y <- diff(grconvertY(c(0, 1), "inches", "user"))
  if (is.null(layout$lines)) {
    x <- rep(grconvertX(1, "npc", "user") + 0.15 * inch_x, length(keys))
    y <- grconvertY(1, "npc", "user") - (seq_along(keys) - 0.5) * 0.3 * inch_y
  } else {
    x <- y <- numeric(length(keys))
    edges <- grconvertX(c(0, 1), "nfc", "user")
    middle <- mean(grconvertX(c(0, 1), "npc", "user"))
    top <- grconvertY(0, "npc", "user") - layout$axis * inch_y
    for (j in seq_along(layout$lines)) {
      on_line <- layout$lines[[j]]
      widths <- layout$widths[on_line] + 0.3
      total <- sum(widths) - 0.3
      start <- max(min(middle - total / 2 * inch_x, edges[2L] - (total + 0.1) * inch_x),
                   edges[1L] + 0.1 * inch_x)
      x[on_line] <- start + cumsum(c(0, widths))[seq_along(on_line)] * inch_x
      y[on_line] <- top - (j - 0.5) * 0.3 * inch_y
    }
  }
  for (i in seq_along(keys)) {
    style <- plot_styles[[keys[[i]]$state]]
    box <- x[i] + c(0, layout$key_box) * inch_x
    plot_box(box, y[i] + c(-0.09, 0.09) * inch_y, style, isTRUE(keys[[i]]$protected), 0.6,
             label = if (isTRUE(keys[[i]]$word)) style[["label"]] else "")
    text(box[2L] + 0.1 * inch_x, y[i], labels[i], adj = c(0, 0.5), cex = layout$cex, xpd = NA)
  }
  invisible()
}

# Texts made ASCII for a plot: each character outside printable ASCII is
# written as its code point, such as <U+00E9>.
plot_ascii <- function(x) {
  vapply(x, function(text) {
    codepoints <- utf8ToInt(enc2utf8(text))
    outside <- codepoints < 0x20L | codepoints > 0x7EL
    if (!any(outside)) {
      return(text)
    }
    pieces <- as.list(codepoints)
    pieces[outside] <- lapply(sprintf("<U+%04X>", codepoints[outside]), utf8ToInt)
    intToUtf8(unlist(pieces, use.names = FALSE))
  }, "", USE.NAMES = FALSE)
}
