# plot_plan() and the cells of its plots (docs/spec/documents.md, The
# description and the plots of a plan).

plot_plan_at_zero <- function(...) {
  with_audit_time(design_plan(...), "0")
}

# Evaluates `code` with a PDF device of `width` by `height` inches open, and
# closes the device afterwards.
with_device <- function(width, height, code) {
  grDevices::pdf(NULL, width = width, height = height)
  device <- grDevices::dev.cur()
  on.exit(grDevices::dev.off(device), add = TRUE)
  code
}

# python/tests/test_plan_plot.py builds the plans below from the same
# layouts. These are the design-plan hashes that both packages give them, so
# that the cells that the two suites test belong to the same plans.
left_out_hash <- "sha256:799638773deba684430a6bcd1f9cb78f1815e0f077dd978f28e12b4a799de4cf"
block_hash <- "sha256:33fdd6dcedb1b924db00e8b2352b25e60c846da609faa732d617067dc16e742d"
crossed_hash <- "sha256:cf8c8fcc7225d8617d280fc55c7f88c682b8a5fc1a16184d037c47b4b264996c"
between_within_hash <- "sha256:cb4b0076045959a47dd809d5176571d562482a8a069521492fa7c83dc20d1f3b"
split_hash <- "sha256:bdf8e75909818bb9b37b9e9dc1c7434dc7691cc1b2f0f1fca253bd23efa8f8ec"
ascii_hash <- "sha256:72a4425ee4b4781583c5ad148aa9684531c9bb0ab75488f574595bb70f6a1f50"

# One row for each subject and condition, so that the slope of the condition
# is confounded with the residual, and an age that is constant within
# subjects. Rung 0 has the intercept and leaves out the slope of the
# condition, and the ceiling has no slope of the age.
left_out_plan <- function() {
  data <- expand.grid(cond = c("a", "b"), subject = sprintf("s%02d", 1:20),
                      stringsAsFactors = FALSE)
  data$age <- 20 + match(data$subject, unique(data$subject)) %% 7
  data$y <- NA_real_
  plot_plan_at_zero(data, "y ~ cond + age + (1 | subject)")
}

# Subjects crossed with items, as crossed_data() of
# python/tests/plan_helpers.py lays them out: a condition of two levels, a
# covariate that varies between items, a block of three levels within
# subjects and items, and a second row of every cell.
crossed_layout <- function() {
  grid <- expand.grid(item = sprintf("i%02d", 1:8), subject = sprintf("s%02d", 1:12),
                      rep = 1:2, stringsAsFactors = FALSE)
  item <- match(grid$item, unique(grid$item))
  subject <- match(grid$subject, unique(grid$subject))
  grid$cond <- ifelse((item + grid$rep) %% 2 == 0, "a", "b")
  grid$freq <- item / 4
  grid$block <- c("x", "y", "z")[(subject + grid$rep + item) %% 3 + 1]
  grid$rt <- NA_real_
  grid
}

# The declaration of the crossed layout, whose focal estimand is the effect
# of the block, so that its slopes are protected.
crossed_design <- function() {
  declaration(
    units = list(declare_unit("subject", "subject", role = "participant"),
                 declare_unit("item", "item", role = "item")),
    crossings = list(declare_crossing(c("subject", "item"))),
    observation = declare_observation(key = c("subject", "item", "rep")),
    variables = list(rt = declare_variable("outcome", measurement = "continuous"),
                     block = declare_variable("assigned")),
    estimands = list(declare_estimand("block", "block", kind = "total_effect")),
    features = "crossed_experiment"
  )
}

# A random intercept by subject alone: the simpler rung replaces the
# protected slope of the block by complex random intercepts.
block_plan <- function() {
  plot_plan_at_zero(crossed_layout(), "rt ~ block + (1 | subject)", crossed_design())
}

# Random intercepts by subject and by item, with the covariate of the items.
crossed_plan <- function() {
  plot_plan_at_zero(crossed_layout(), "rt ~ block + freq + (1 | subject) + (1 | item)",
                    crossed_design())
}

# An interaction of a group, which varies between subjects, and a kind,
# which varies within them: the ceiling has a slope of the kind by subject
# and none of the interaction.
between_within_plan <- function() {
  grid <- expand.grid(r = 0:1, kind = c("a", "b"), subject = sprintf("s%02d", 1:20),
                      stringsAsFactors = FALSE)
  subject <- match(grid$subject, unique(grid$subject))
  data <- data.frame(subject = grid$subject, kind = grid$kind,
                     group = ifelse(subject %% 2 == 1, "g", "h"), stringsAsFactors = FALSE)
  data$y <- NA_real_
  plot_plan_at_zero(data, "y ~ group * kind + (1 | subject)")
}

# An interaction of a block of three levels and a covariate, both within
# subjects, which the simpler rungs write as 'freq:block' and then split by
# the levels of the block.
split_plan <- function() {
  grid <- expand.grid(f = 1:4, block = c("x", "y", "z"), subject = sprintf("s%02d", 1:12),
                      stringsAsFactors = FALSE)
  subject <- match(grid$subject, unique(grid$subject))
  data <- data.frame(subject = grid$subject, block = grid$block,
                     freq = ((grid$f + subject) %% 5) / 2, stringsAsFactors = FALSE)
  data$y <- NA_real_
  plot_plan_at_zero(data, "y ~ block * freq + (1 | subject)")
}

cell <- function(...) {
  list(...)
}

# The cells of a plot as text, one string for each cell.
cell_text <- function(cells, ...) {
  vapply(cells, function(c) paste(unlist(c[c(...)]), collapse = " "), "")
}

test_that("the cells of 'random_effects' compare rung 0 with the ceiling", {
  plan <- left_out_plan()
  expect_identical(plan$design_plan_hash, left_out_hash)
  plan$bindings <- list()
  found <- mixedcheck:::plan_plot_cells(plan, "random_effects")
  expect_identical(found, list(
    cells = list(
      cell(factor = "subject", levels = 20, term = "(Intercept)", state = "rung_0",
           protected = FALSE),
      cell(factor = "subject", levels = 20, term = "cond", state = "excluded", protected = FALSE),
      cell(factor = "subject", levels = 20, term = "age", state = "constant", protected = FALSE)
    ),
    availability = list()
  ))
  # A count that the privacy filter suppresses is kept as the plan records it.
  plan$ceiling$factors[[1L]]$levels <- list(below = 10)
  found <- mixedcheck:::plan_plot_cells(plan, "random_effects")
  expect_identical(found$cells[[1L]]$levels, list(below = 10))
})

# On CRAN, the first of the next four tests of the cells runs, since no
# other test there gives the state 'not_all_vary', and the other three are
# skipped. The test above checks the other cells of 'random_effects', and
# the tests of plot_plan() below check the cells of 'ladder', with complex
# random intercepts, and the boxes, keys and engines that the plots draw.
# CI runs every test.
test_that("a term of several variables that the ceiling lacks is 'not_all_vary'", {
  plan <- between_within_plan()
  expect_identical(plan$design_plan_hash, between_within_hash)
  cells <- mixedcheck:::plan_plot_cells(plan, "random_effects")$cells
  expect_identical(cell_text(cells, "term", "state"), c(
    "(Intercept) rung_0", "group constant", "kind rung_0", "group:kind not_all_vary"
  ))
  # The legend explains the states that the plot draws and no other.
  keys <- mixedcheck:::plot_legend_keys(cells, "random_effects")
  expect_identical(vapply(keys, function(key) key$label, ""), c(
    "In rung 0", "Constant within the groups",
    "Not every variable of the term varies within the groups"
  ))
  # Only their words tell the two white states apart, so their keys read
  # them, in boxes wide enough for 'not all vary'.
  expect_identical(vapply(keys, function(key) key$word, NA), c(FALSE, TRUE, TRUE))
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::plot.new()
  expect_gt(mixedcheck:::plot_key_box(keys),
            graphics::strwidth("not all vary", units = "inches", cex = 0.6))
  expect_identical(mixedcheck:::plot_key_box(keys[1L]), 0.36)
  drawn <- character(0)
  local_mocked_bindings(plot_box = function(x, y, style, protected, cex,
                                            label = style[["label"]]) {
    drawn[length(drawn) + 1L] <<- label
    invisible()
  })
  plot_plan(plan)
  expect_identical(utils::tail(drawn, 3L), c("", "constant", "not all vary"))
})

test_that("the cells of 'ladder' follow the components and the protected set", {
  skip_on_cran()
  plan <- block_plan()
  expect_identical(plan$design_plan_hash, block_hash)
  bound <- plan
  plan$bindings <- list()
  found <- mixedcheck:::plan_plot_cells(plan, "ladder")
  # The complex factor follows its parent, and the cells of its intercept
  # are protected through the protected slope of the block by subject. A
  # cell that the rung leaves out is never protected.
  expect_identical(found, list(
    cells = list(
      cell(rung = 0L, factor = "subject", term = "(Intercept)", state = "correlated",
           protected = TRUE),
      cell(rung = 0L, factor = "subject", term = "block", state = "correlated", protected = TRUE),
      cell(rung = 0L, factor = "subject:block", term = "(Intercept)", state = "absent",
           protected = FALSE),
      cell(rung = 1L, factor = "subject", term = "(Intercept)", state = "uncorrelated",
           protected = TRUE),
      cell(rung = 1L, factor = "subject", term = "block", state = "absent", protected = FALSE),
      cell(rung = 1L, factor = "subject:block", term = "(Intercept)", state = "uncorrelated",
           protected = TRUE)
    ),
    availability = list()
  ))
  random <- mixedcheck:::plan_plot_cells(plan, "random_effects")$cells
  expect_identical(cell_text(random, "term", "state", "protected"),
                   c("(Intercept) rung_0 TRUE", "block rung_0 TRUE"))
  skip_if_not_installed("lme4")
  # The binding for lme4 alone, whether or not brms is installed.
  bound$bindings <- Filter(function(entry) entry$binding$engine$name == "lme4", bound$bindings)
  availability <- mixedcheck:::plan_plot_cells(bound, "ladder")$availability
  version <- bound$bindings[[1L]]$binding$engine$version
  expect_identical(availability, list(
    cell(engine = "lme4", version = version, rung = 0L, available = TRUE),
    cell(engine = "lme4", version = version, rung = 1L, available = TRUE)
  ))
  # A rung that the engine cannot express.
  entry <- bound$bindings[[1L]]
  entry$binding$rungs[[2L]] <- list(availability = list(
    value = "not_available", reason = "not_expressible", detail = "lme4"
  ))
  entry$hash <- canonical_hash(entry$binding, "hashable")
  bound$bindings <- list(entry)
  availability <- mixedcheck:::plan_plot_cells(bound, "ladder")$availability
  expect_identical(vapply(availability, function(a) a$available, NA), c(TRUE, FALSE))
})

test_that("complex intercepts follow their parents and share their protection", {
  skip_on_cran()
  plan <- crossed_plan()
  expect_identical(plan$design_plan_hash, crossed_hash)
  plan$bindings <- list()
  steps <- vapply(plan$design$rungs[-1L], function(rung) rung$step$kind, "")
  expect_identical(steps, c("complex_intercepts", "decorrelate", "complex_intercepts",
                            "drop_terms"))
  cells <- mixedcheck:::plan_plot_cells(plan, "ladder")$cells
  rung_0 <- Filter(function(c) c$rung == 0L, cells)
  expect_identical(cell_text(rung_0, "factor", "term", "protected"), c(
    "subject (Intercept) TRUE", "subject block TRUE", "subject freq FALSE",
    "subject:block (Intercept) FALSE", "item (Intercept) TRUE", "item block TRUE",
    "item:block (Intercept) FALSE"
  ))
  complex <- Filter(function(c) c$factor == "subject:block", cells)
  expect_identical(cell_text(complex, "state", "protected"), c(
    "absent FALSE", "uncorrelated TRUE", "uncorrelated TRUE", "uncorrelated TRUE",
    "uncorrelated TRUE"
  ))
  random <- mixedcheck:::plan_plot_cells(plan, "random_effects")$cells
  expect_identical(cell_text(random, "factor", "term", "state", "protected"), c(
    "subject (Intercept) rung_0 TRUE", "subject block rung_0 TRUE",
    "subject freq rung_0 FALSE", "item (Intercept) rung_0 TRUE", "item block rung_0 TRUE",
    "item freq constant FALSE"
  ))
})

test_that("a random effect of the ladder is one row whatever the order of its variables", {
  skip_on_cran()
  plan <- split_plan()
  expect_identical(plan$design_plan_hash, split_hash)
  plan$bindings <- list()
  # Rung 1 writes the interaction as 'freq:block', and rung 2 splits it by
  # the levels of the block.
  terms <- function(rung) {
    unlist(lapply(plan$design$rungs[[rung + 1L]]$ir$random,
                  function(random) vapply(random$terms, function(term) term$name, "")))
  }
  expect_identical(terms(1L), c("(Intercept)", "freq", "freq:block", "(Intercept)"))
  expect_identical(terms(2L), c("(Intercept)", "freq", "freq:block[y]", "freq:block[z]",
                                "(Intercept)"))
  # Each row is named as the fixed term with the same variables is named.
  cells <- mixedcheck:::plan_plot_cells(plan, "ladder")$cells
  expect_identical(unique(cell_text(cells, "factor", "term")), c(
    "subject (Intercept)", "subject block", "subject freq", "subject block:freq",
    "subject block[y]:freq", "subject block[z]:freq", "subject:block (Intercept)"
  ))
  state <- function(rung, term) {
    Filter(function(c) c$rung == rung && c$factor == "subject" && c$term == term, cells)[[1L]]$state
  }
  expect_identical(state(1L, "block:freq"), "correlated")
  expect_identical(state(2L, "block:freq"), "absent")
  expect_identical(state(2L, "block[y]:freq"), "uncorrelated")
})

test_that("each grouping factor is labelled with its variables and a short count", {
  expect_identical(mixedcheck:::plot_groups_text(1), "1 group")
  expect_identical(mixedcheck:::plot_groups_text(12), "12 groups")
  expect_identical(mixedcheck:::plot_groups_text(list(below = 10)), "fewer than 10 groups")
  expect_identical(mixedcheck:::plot_groups_text(list(suppressed = "min_count_rule")),
                   "groups withheld")
  plan <- block_plan()
  expect_identical(mixedcheck:::plot_factor_label(plan, "subject"), "subject (12 groups)")
  expect_identical(mixedcheck:::plot_factor_label(plan, "subject", space = "\n"),
                   "subject\n(12 groups)")
  # A complex factor lies outside the ceiling, so it has no count.
  expect_identical(mixedcheck:::plot_factor_label(plan, "subject:block"), "subject:block")
  plan$ceiling$factors[[1L]]$levels <- list(below = 10)
  expect_identical(mixedcheck:::plot_factor_label(plan, "subject"),
                   "subject (fewer than 10 groups)")
})

test_that("plot_plan() draws on the current device and restores its parameters", {
  plan <- block_plan()
  grDevices::pdf(NULL)
  device <- grDevices::dev.cur()
  on.exit(grDevices::dev.off(device), add = TRUE)
  # The parameters that the plot sets, and others that a caller may have set.
  settings <- function() graphics::par(c("mai", "mar", "xpd", "cex", "las", "mfrow"))
  before <- settings()
  expect_invisible(plot_plan(plan))
  expect_identical(settings(), before)
  cells <- plot_plan(plan)
  expect_identical(cells, data.frame(
    factor = c("subject", "subject"), levels = I(list(12, 12)), term = c("(Intercept)", "block"),
    state = c("rung_0", "rung_0"), protected = c(TRUE, TRUE), stringsAsFactors = FALSE
  ))
  ladder <- plot_plan(plan, "ladder")
  expect_identical(settings(), before)
  expect_identical(names(ladder), c("rung", "factor", "term", "state", "protected"))
  expect_identical(ladder$rung, rep(0:1, each = 3L))
  expect_identical(ladder$state, c("correlated", "correlated", "absent", "uncorrelated",
                                   "absent", "uncorrelated"))
  expect_identical(ladder$protected, c(TRUE, TRUE, FALSE, TRUE, FALSE, TRUE))
  # The two plots fill the two panels of a layout.
  graphics::par(mfrow = c(1L, 2L))
  plot_plan(plan)
  expect_identical(graphics::par("mfg"), c(1L, 1L, 1L, 2L))
  plot_plan(plan, "ladder")
  expect_identical(graphics::par("mfg"), c(1L, 2L, 1L, 2L))
})

# On CRAN, the next two tests of the layout are skipped, and the test above
# draws the plots in the two panels of a layout. CI runs every test.
test_that("plot_plan() sizes its margins to the panel it fills", {
  skip_on_cran()
  fixture <- pathology_zoo("Z05N")
  plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
  grDevices::pdf(NULL, width = 10, height = 5)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::layout(matrix(1:2, 1L), widths = c(7, 3))
  graphics::plot(1:10)
  expect_no_error(plot_plan(plan))
})

test_that("plot_plan() lays its plot out again when its device replays it", {
  skip_on_cran()
  fixture <- pathology_zoo("Z05N")
  plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
  # A binding for brms, which needs no engine to be installed, gives the
  # ladder the same row of engines on every machine, so that its layout
  # depends on the device alone.
  plan$bindings <- list(mixedcheck:::brms_binding(plan$design, plan$design_plan_hash, "2.23.0"))
  # The margins that each drawing gives the legend show the layout it used.
  margins <- list()
  draw_keys <- plot_keys
  local_mocked_bindings(plot_keys = function(keys, labels, layout) {
    margins[[length(margins) + 1L]] <<- layout$mai
    draw_keys(keys, labels, layout)
  })
  # Recorded on a square device and replayed on a wide one, as pkgdown draws
  # the figures of the examples.
  recorded <- with_device(7, 7, {
    grDevices::dev.control(displaylist = "enable")
    plot_plan(plan, "ladder")
    grDevices::recordPlot()
  })
  with_device(7.29, 4.51, grDevices::replayPlot(recorded))
  with_device(7.29, 4.51, plot_plan(plan, "ladder"))
  expect_length(margins, 3L)
  expect_equal(margins[[2L]], margins[[3L]])
  expect_false(isTRUE(all.equal(margins[[1L]], margins[[3L]])))
})

test_that("each box names its state in words and the protected ones are framed", {
  plan <- block_plan()
  # A binding for brms, which needs no engine to be installed, whose rungs
  # are all available.
  plan$bindings <- list(mixedcheck:::brms_binding(plan$design, plan$design_plan_hash, "2.23.0"))
  drawn <- list()
  local_mocked_bindings(plot_box = function(x, y, style, protected, cex,
                                            label = style[["label"]]) {
    drawn[[length(drawn) + 1L]] <<- c(fill = style[["fill"]], text = style[["text"]],
                                      label = label, protected = protected)
    invisible()
  })
  boxes <- function(which) {
    drawn <<- list()
    plot_plan(plan, which)
    do.call(rbind, drawn)
  }
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  blue <- c("#0072B2", "white")
  green <- c("#009E73", "black")
  white <- c("white", "black")
  # The two boxes of the grid, then the keys of the legend for the state
  # that the plot draws and for the protected cells, a blue box with the
  # thick frame. The boxes of the keys hold no label.
  expect_identical(boxes("random_effects"), rbind(
    c(blue, "in rung 0", "TRUE"), c(blue, "in rung 0", "TRUE"),
    c(blue, "", "FALSE"), c(blue, "", "TRUE")
  ), ignore_attr = TRUE)
  # The six boxes of the random effects, the two of the engine, which read
  # 'yes', and the five keys, the last of which, for the engine, holds 'yes'.
  expect_identical(boxes("ladder"), rbind(
    c(blue, "correlated", "TRUE"), c(blue, "correlated", "TRUE"), c(white, "", "FALSE"),
    c(green, "uncorrelated", "TRUE"), c(white, "", "FALSE"), c(green, "uncorrelated", "TRUE"),
    c(white, "yes", "FALSE"), c(white, "yes", "FALSE"),
    c(blue, "", "FALSE"), c(green, "", "FALSE"), c(white, "", "FALSE"), c(blue, "", "TRUE"),
    c(white, "yes", "FALSE")
  ), ignore_attr = TRUE)
  # A rung that the engine cannot express reads 'no'.
  plan$bindings[[1L]]$binding$rungs[[2L]] <- list(availability = list(
    value = "not_available", reason = "not_expressible", detail = "brms"
  ))
  plan$bindings[[1L]]$hash <- canonical_hash(plan$bindings[[1L]]$binding, "hashable")
  expect_identical(boxes("ladder")[7:8, 3L], c("yes", "no"))
})

# On CRAN, the next three tests of small devices and long labels are
# skipped, and the other tests draw the plots on devices of 7 by 7 inches.
# CI runs every test.
test_that("the plots fit small devices and long labels", {
  skip_on_cran()
  plan <- block_plan()
  plan$bindings <- list(mixedcheck:::brms_binding(plan$design, plan$design_plan_hash, "2.23.0"))
  for (size in list(c(7, 5), c(4, 3), c(3, 7))) {
    with_device(size[1L], size[2L], {
      expect_no_condition(plot_plan(plan))
      expect_no_condition(plot_plan(plan, "ladder"))
    })
  }
  with_device(7, 5, {
    graphics::plot.new()
    # A legend on the right leaves the grid of many rungs little room, so
    # the legend goes below it.
    layout <- function(below) {
      mixedcheck:::plot_layout(
        rows = rep("school:class (24 groups): (Intercept)", 9L), lines = 1L,
        columns = as.character(0:7), wrapped_columns = as.character(0:7),
        key_labels = c("Correlated", "Uncorrelated", "Absent", "Protected"),
        inside = c("correlated", "uncorrelated"), depth = 9, below = below
      )
    }
    right <- layout(FALSE)
    under <- layout(TRUE)
    expect_null(right$lines)
    expect_identical(under$lines, list(1:4))
    expect_gt(under$smallest, right$smallest)
  })
  # The labels of the columns are wrapped before their numbers of groups
  # when they are wider than their cells, and turned when even the wrapped
  # labels would not fit at 0.6 of the size of the text.
  columns <- c("subject (groups withheld)", "channel (8 groups)")
  wrapped <- c("subject\n(groups withheld)", "channel\n(8 groups)")
  column_layout <- function() {
    graphics::plot.new()
    mixedcheck:::plot_layout(
      rows = c("(Intercept)", "cond"), lines = 1L, columns = columns, wrapped_columns = wrapped,
      key_labels = "In rung 0", inside = "in rung 0", depth = 2, below = FALSE
    )
  }
  wide <- with_device(6, 3, column_layout())
  expect_identical(wide$columns, columns)
  expect_false(wide$turned)
  narrow <- with_device(5, 3, column_layout())
  expect_identical(narrow$columns, wrapped)
  expect_false(narrow$turned)
  expect_gte(narrow$column_cex, 0.6)
  narrowest <- with_device(4, 3, column_layout())
  expect_identical(narrowest$columns, columns)
  expect_true(narrowest$turned)
})

test_that("a device too small for the plot gives a clear error", {
  skip_on_cran()
  plan <- block_plan()
  grDevices::pdf(NULL, width = 2, height = 2)
  on.exit(grDevices::dev.off(), add = TRUE)
  expect_error(plot_plan(plan), "too small")
  expect_error(plot_plan(plan, "ladder"), "too small")
})

test_that("labels that overflow their boxes at their smallest size give a warning", {
  skip_on_cran()
  plan <- crossed_plan()
  plan$bindings <- list(mixedcheck:::brms_binding(plan$design, plan$design_plan_hash, "2.23.0"))
  with_device(7, 5, expect_no_warning(plot_plan(plan, "ladder")))
  with_device(5, 4, expect_warning(
    plot_plan(plan, "ladder"),
    "The device is too small for the labels of the boxes, so draw the plot on a larger device.",
    fixed = TRUE
  ))
})

test_that("plot_plan() draws only the plots it knows", {
  plan <- left_out_plan()
  message <- "'which' must be 'random_effects' or 'ladder'."
  expect_error(plot_plan(plan, "both"), message, fixed = TRUE)
  expect_error(plot_plan(plan, c("ladder", "random_effects")), message, fixed = TRUE)
  expect_error(plot_plan(plan, NA_character_), message, fixed = TRUE)
  expect_error(mixedcheck:::plan_plot_cells(plan, "both"), message, fixed = TRUE)
  # A plot validates its plan first.
  plan$design$family$source <- "argument"
  issue <- tryCatch(plot_plan(plan), mixedcheck_error = function(e) e$issues[[1L]])
  expect_identical(paste(issue$code, issue$pointer), "E1321 /design_plan_hash")
})

test_that("the text of a plot is ASCII", {
  expect_identical(mixedcheck:::plot_ascii(c("sch\u00fcler (12 groups)", "item")),
                   c("sch<U+00FC>ler (12 groups)", "item"))
  # As in the Python package, a control character is written as its code
  # point too, so that every text is printable.
  expect_identical(mixedcheck:::plot_ascii("a\tb\u00e9"), "a<U+0009>b<U+00E9>")
  # The label of a factor leaves out the backquotes of the formula.
  name <- "\u00e9l\u00e8ve"
  subject <- rep(1:12, each = 4L)
  trial <- rep(0:3, 12L)
  data <- data.frame(id = sprintf("e%02d", subject),
                     cond = ifelse((subject + trial) %% 2 == 1, "a", "b"))
  names(data)[1L] <- name
  data$y <- NA_real_
  plan <- plot_plan_at_zero(data, paste0("y ~ cond + (1 | `", name, "`)"))
  expect_identical(plan$design_plan_hash, ascii_hash)
  factor <- plan$ceiling$factors[[1L]]$factor
  expect_identical(factor, paste0("`", name, "`"))
  expect_identical(mixedcheck:::plot_factor_label(plan, factor), "<U+00E9>l<U+00E8>ve (12 groups)")
})

test_that("a factor that the formula writes beside its parent has one row for each rung", {
  data <- expand.grid(rep = 1:5, scene = c("a", "b", "c", "d"), rater = 1:16,
                      stringsAsFactors = FALSE)
  data$z <- (data$rep * 7 + data$rater * 3) %% 11
  data$rater <- sprintf("r%02d", data$rater)
  data$score <- NA_real_
  plan <- plot_plan_at_zero(data, "score ~ scene + z + (1 | rater) + (1 | rater:scene)")
  cells <- mixedcheck:::plan_plot_cells(plan, "ladder")$cells
  expect_identical(anyDuplicated(cell_text(cells, "rung", "factor", "term")), 0L)
  expect_length(cells, 4L * length(plan$design$rungs))
})
