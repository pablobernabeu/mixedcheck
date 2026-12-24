# The structure checks, in the parts that the audit corpus cannot reach: the
# tolerance of the parameter agreement, which tables of 40 rows cannot test,
# the connected components, the intraclass correlation, quantiles of more
# levels and grouping factors of several columns.

structure_key <- paste(sprintf("%02x", 0:31), collapse = "")

# The findings of one check for an audit in internal mode.
structure_findings <- function(data, formula, check, ...) {
  results <- audit(data, formula, ..., privacy = "internal", key = structure_key)
  Filter(function(finding) finding$check == check, results$document$findings)
}

statistic_values <- function(finding) {
  lapply(finding$statistics, function(statistic) statistic$value)
}

test_that("structure.within_between infers a between term with the tolerance of agreement", {
  # Ten schools of 20 rows, with x constant within each school but one row:
  # 199 of the 200 rows have the most frequent pattern of their school, and
  # 199 x 100 >= 99 x 200.
  school <- rep(sprintf("S%02d", 1:10), each = 20)
  x <- rep(1:10, each = 20)
  x[5L] <- 7
  data <- data.frame(y = seq_along(x), x = x, school = school)
  found <- structure_findings(data, "y ~ x + (1 + x | school)", "structure.within_between")[[1L]]
  values <- statistic_values(found)
  expect_identical(values$status, "between")
  expect_identical(values$varying_levels, 1)
  expect_identical(found$status$finding$value, "detectable_inconsequential")
  expect_identical(found$message$id, "between_slope")
  # Three miscoded rows leave 197 of 200, below the agreement.
  x[c(25L, 45L)] <- 9
  data$x <- x
  found <- structure_findings(data, "y ~ x + (1 + x | school)", "structure.within_between")[[1L]]
  expect_identical(statistic_values(found)$status, "partially_within")
  expect_identical(found$message$id, "partial_slope")
})

test_that("structure.connectivity lists a term constant with the tolerance of agreement as inexact", {
  # Two blocks of ten subjects crossed with ten items that no row links, and
  # 'group' constant within each block but one row.
  block <- function(subjects, items) {
    expand.grid(item = items, subject = subjects, stringsAsFactors = FALSE)
  }
  data <- rbind(block(sprintf("s%02d", 1:10), sprintf("i%02d", 1:10)),
                block(sprintf("s%02d", 11:20), sprintf("i%02d", 11:20)))
  data$group <- rep(c("A", "B"), each = 100)
  data$group[3L] <- "B"
  data$x <- seq_len(200) %% 7
  data$y <- seq_len(200)
  found <- structure_findings(data, "y ~ x + group + (1 | subject) + (1 | item)",
                              "structure.connectivity")[[1L]]
  values <- statistic_values(found)
  expect_identical(values$components, 2)
  expect_identical(values$between_component_terms, list("group"))
  expect_false(values$exact)
  expect_identical(found$status$finding$value, "detectable_inconsequential")
  expect_identical(found$message$id, "confounded")
  # Exactly constant within each block, the finding is consequential.
  data$group[3L] <- "A"
  found <- structure_findings(data, "y ~ x + group + (1 | subject) + (1 | item)",
                              "structure.connectivity")[[1L]]
  expect_true(statistic_values(found)$exact)
  expect_identical(found$status$finding$value, "consequential")
})

test_that("structure.id_scope_evidence keeps an attribute constant within 99% of the combinations", {
  # 60 pupils, each once in each of two schools, with one more row in which
  # pupil p01 has the other sex at S1: sex is constant within 119 of the 120
  # combinations. stype is constant within each school, so it is a candidate
  # only when the schools are the labels, where it changes for none.
  pupils <- sprintf("p%02d", 1:60)
  sex <- rep(c("F", "M"), 30)
  data <- data.frame(pupil = rep(pupils, 2), school = rep(c("S1", "S2"), each = 60),
                     sex = rep(sex, 2), stype = rep(c(1, 2), each = 60))
  data <- rbind(data, data.frame(pupil = "p01", school = "S1", sex = "M", stype = 1))
  data$y <- seq_len(nrow(data))
  found <- structure_findings(data, "y ~ sex + stype + (1 | school) + (1 | pupil)",
                              "structure.id_scope_evidence")[[1L]]
  values <- statistic_values(found)
  expect_identical(values$labels_column, list("pupil"))
  expect_identical(values$attributes, list("sex"))
  expect_identical(values$changing_labels, 1)
  expect_identical(values$shared_labels, 60)
  expect_false(values$tied)
  expect_identical(found$message$id, "some_change")
  expect_identical(found$status$finding$value, "detectable_inconsequential")
})

test_that("a condition stated to vary within the units is no evidence on their labels", {
  # 24 subjects crossed with 16 items, a condition in a Latin square, an item
  # attribute and a subject attribute. By construction, each label is one unit.
  data <- expand.grid(item = sprintf("i%02d", 1:16), subject = sprintf("s%02d", 1:24),
                      stringsAsFactors = FALSE)
  subject <- match(data$subject, unique(data$subject))
  item <- match(data$item, unique(data$item))
  data$cond <- ifelse((subject + item) %% 2 == 0, "related", "unrelated")
  data$freq <- (item * 7) %% 17
  data$age <- 20 + (subject * 7) %% 13
  data$y <- seq_len(nrow(data))
  outcome <- function(formula, declaration = NULL) {
    found <- structure_findings(data, formula, "structure.id_scope_evidence",
                                declaration = declaration)[[1L]]
    values <- statistic_values(found)
    expect_match(found$message$text, "Declare the scope of the labels", fixed = TRUE)
    c(found$message$id, values$labels_column[[1L]], values$changing_attribute[[1L]])
  }
  # A random slope by the labels column states the variation, also as one
  # variable of an interaction or in a grouping factor that includes the column.
  expect_identical(outcome("y ~ cond + freq + (1 + cond | subject) + (1 | item)"),
                   c("no_change", "item", "freq"))
  expect_identical(outcome("y ~ cond + age + (1 | subject) + (1 + cond | item)"),
                   c("no_change", "subject", "age"))
  expect_identical(outcome("y ~ cond + freq + (1 + cond:freq | subject) + (1 | item)"),
                   c("no_change", "item", "freq"))
  # A slope by the other column states nothing about the units of this one.
  expect_identical(outcome("y ~ cond + freq + (1 | subject) + (1 + cond | item)"),
                   c("reuse_likely", "subject", "cond"))
  expect_identical(outcome("y ~ cond + age + (1 + cond | subject) + (1 | item)"),
                   c("reuse_likely", "item", "cond"))
  # Without an attribute that stays constant, nothing shows the direction.
  expect_identical(outcome("y ~ cond + (1 + cond | subject) + (1 | item)"),
                   c("tied", "item", "cond"))
  expect_identical(outcome("y ~ cond + (1 | subject) + (1 + cond | item)"),
                   c("tied", "subject", "cond"))
  # A role of time states it in both directions, unless it is inferred, and so
  # does the time column of the observation block.
  formula <- "y ~ cond + freq + (1 | subject) + (1 | item)"
  for (name in c("time", "time_varying_covariate")) {
    role <- list(vocabulary = "0.1.0", variables = list(cond = list(role = name)))
    expect_identical(outcome(formula, role), c("no_change", "item", "freq"))
    expect_identical(outcome("y ~ cond + age + (1 | subject) + (1 | item)", role),
                     c("no_change", "subject", "age"))
    role$provenance <- list(inferred = list("/variables/cond/role"))
    expect_identical(outcome(formula, role), c("reuse_likely", "subject", "cond"))
  }
  time <- list(vocabulary = "0.1.0", observation = list(
    key = list("subject", "item"), time = list(column = "cond", kind = "trial_index")
  ))
  expect_identical(outcome(formula, time), c("no_change", "item", "freq"))
  time$provenance <- list(inferred = list("/observation/time"))
  expect_identical(outcome(formula, time), c("reuse_likely", "subject", "cond"))
  # Time that runs within a unit states it for the labels of that unit. For
  # other labels, its value in the one row of a combination shows nothing.
  time$provenance <- NULL
  time$observation$time$within <- "person"
  time$units <- list(list(name = "person", columns = list("subject")))
  expect_identical(outcome(formula, time), c("no_change", "item", "freq"))
  time$units[[1L]]$columns <- list("item")
  for (kind in c("trial_index", "occasion")) {
    time$observation$time$kind <- kind
    expect_identical(outcome(formula, time), c("no_change", "item", "freq"))
  }
  # One repeated row decides nothing. When most combinations have several rows,
  # an occasion can show that labels are reused, and a trial index cannot.
  time$observation$key <- NULL
  single <- data
  data <- single[c(seq_len(nrow(single)), 1L), ]
  expect_identical(outcome(formula, time), c("no_change", "item", "freq"))
  data <- rbind(single, single)
  expect_identical(outcome(formula, time), c("reuse_likely", "subject", "cond"))
  time$observation$time$kind <- "trial_index"
  expect_identical(outcome(formula, time), c("no_change", "item", "freq"))
  # A position that is the same for every subject is no attribute of the items,
  # whose labels it would otherwise show to denote one unit each.
  data <- single
  data$freq <- subject %% 2 * 5 + (item * 7) %% 17
  data$trial <- item
  for (unit in c("subject", "item")) {
    for (kind in c("trial_index", "occasion")) {
      time$observation$time <- list(column = "trial", kind = kind, within = "person")
      time$units[[1L]]$columns <- list(unit)
      expect_identical(outcome("y ~ freq + age + trial + (1 | subject) + (1 | item)", time),
                       c("reuse_likely", "item", "freq"))
    }
  }
  data <- single
  # The role assigned states nothing about the level, nor does an entry of the
  # assignment block without one, with one between units or with one within
  # units that the labels do not denote.
  role <- list(vocabulary = "0.1.0", variables = list(cond = list(role = "assigned")))
  expect_identical(outcome(formula, role), c("reuse_likely", "subject", "cond"))
  assigned <- function(...) {
    list(vocabulary = "0.1.0",
         units = list(list(name = "person", columns = list("subject"))),
         assignment = list(list(column = "cond", unit = "person", randomised = TRUE, ...)))
  }
  expect_identical(outcome(formula, assigned()), c("reuse_likely", "subject", "cond"))
  expect_identical(outcome(formula, assigned(level = "within_unit")),
                   c("no_change", "item", "freq"))
  expect_identical(outcome(formula, assigned(level = "between_unit")),
                   c("reuse_likely", "subject", "cond"))
  for (level in c("between_unit", "within_unit")) {
    other <- assigned(level = level)
    other$units[[1L]]$columns <- list("item")
    expect_identical(outcome(formula, other), c("reuse_likely", "subject", "cond"))
  }
})

test_that("statements about schools leave the evidence on reused class labels", {
  # Classes labelled 1 to 4 anew in each of 24 schools, the arm given to whole
  # classes and the region to whole schools. No declaration states that the arm
  # varies within classes.
  data <- expand.grid(pupil = 1:6, class = paste0("c", 1:4), school = 1:24,
                      stringsAsFactors = FALSE)
  data$region <- paste0("region", data$school %% 3)
  data$arm <- ifelse((data$school + match(data$class, unique(data$class))) %% 2 == 0, "old", "new")
  data$school <- sprintf("s%02d", data$school)
  data$pupil <- data$y <- seq_len(nrow(data))
  units <- list(list(name = "school", columns = list("school")),
                list(name = "class", columns = list("class")))
  entry <- list(column = "arm", unit = "class", randomised = TRUE)
  declarations <- list(
    list(vocabulary = "0.1.0", units = units),
    list(vocabulary = "0.1.0", units = units, assignment = list(entry)),
    list(vocabulary = "0.1.0", units = units, variables = list(arm = list(role = "assigned"))),
    list(vocabulary = "0.1.0", units = units,
         assignment = list(c(entry, list(level = "between_unit")))),
    list(vocabulary = "0.1.0", units = units,
         assignment = list(list(column = "arm", unit = "school", randomised = TRUE,
                                level = "within_unit"))),
    list(vocabulary = "0.1.0", units = units, observation = list(
      key = list("pupil"), time = list(column = "arm", kind = "occasion", within = "school")
    ))
  )
  for (declaration in declarations) {
    found <- structure_findings(data, "y ~ arm + region + (1 | school) + (1 | class)",
                                "structure.id_scope_evidence", declaration = declaration)[[1L]]
    expect_identical(found$message$id, "reuse_likely")
    expect_identical(statistic_values(found)$labels_column[[1L]], "class")
  }
})

test_that("the checks of a pair of columns read the rows in which both are present", {
  # Four classes crossed with two schools, a class-level attribute a and a
  # 17th row of c1 without a school, in which a is 9. Over the rows of the
  # pair, a is constant within c1 and changes for no shared label.
  classes <- rep(c("c1", "c2", "c3", "c4"), each = 4L)
  data <- data.frame(y = 1:17, class = c(classes, "c1"),
                     school = c(rep(c("S1", "S1", "S2", "S2"), 4L), NA),
                     a = c(match(classes, c("c1", "c2", "c3", "c4")), 9))
  declaration <- list(vocabulary = "0.1.0", units = list(
    list(name = "school", columns = list("school"), role = "cluster"),
    list(name = "campus", columns = list("school"), role = "cluster"),
    list(name = "class", columns = list("class"), nested_in = "school", id_scope = "global",
         role = "cluster")))
  found <- structure_findings(data, "y ~ a + (1 | class)", "structure.id_scope_evidence",
                              declaration = declaration)[[1L]]
  values <- statistic_values(found)
  expect_identical(values$attributes, list("a"))
  expect_identical(values$changing_labels, 0)
  expect_false(values$tied)
  expect_identical(found$message$id, "no_change")
  # Twenty classes of two pupils with a school missing in the first row: the
  # class c01 has one pupil in the rows of the pair, so the counts of the
  # levels of 'class' there are person counts, whereas over the design
  # sample, which structure.cluster_sizes reads, they are not.
  data <- data.frame(y = 1:40, class = rep(sprintf("c%02d", 1:20), each = 2L),
                     school = c(NA, rep(c("S1", "S2"), 20L)[-1L]), pupil = sprintf("p%02d", 1:40))
  declaration <- list(vocabulary = "0.1.0", units = list(
    list(name = "school", columns = list("school"), role = "cluster"),
    list(name = "class", columns = list("class"), nested_in = "school", id_scope = "global",
         role = "cluster"),
    list(name = "pupil", columns = list("pupil"), nested_in = "class", id_scope = "global",
         role = "participant")))
  incidence <- structure_findings(data, "y ~ 1 + (1 | class)", "structure.label_incidence",
                                  declaration = declaration)[[1L]]
  sizes <- structure_findings(data, "y ~ 1 + (1 | class)", "structure.cluster_sizes",
                              declaration = declaration)[[1L]]
  expect_identical(incidence$statistics$levels_first$value, 20)
  expect_identical(incidence$statistics$levels_first$count_class, "person")
  expect_identical(sizes$statistics$levels$value, 20)
  expect_identical(sizes$statistics$levels$count_class, "non_person")
})

test_that("connected components agree with a breadth-first search", {
  components <- mixedcheck:::bipartite_components
  search <- function(a, b, count_a, count_b) {
    found <- integer(count_a + count_b)
    v <- c(a, count_a + b)
    w <- c(count_a + b, a)
    k <- 0L
    for (start in seq_along(found)) {
      if (found[start]) {
        next
      }
      k <- k + 1L
      found[start] <- k
      frontier <- start
      while (length(frontier)) {
        reached <- unique(w[v %in% frontier])
        frontier <- reached[!found[reached]]
        found[frontier] <- k
      }
    }
    found
  }
  local_seed(9)
  for (trial in 1:50) {
    count_a <- sample(1:15, 1)
    count_b <- sample(1:15, 1)
    m <- sample(1:25, 1)
    a <- c(seq_len(count_a), sample(count_a, count_b + m, TRUE))
    b <- c(sample(count_b, count_a, TRUE), seq_len(count_b), sample(count_b, m, TRUE))
    expect_identical(components(a, b, count_a, count_b), search(a, b, count_a, count_b))
  }
  # A path through 2,000 levels with shuffled numbers is one component.
  first <- sample(1000)
  second <- sample(1000)
  path <- components(c(first, first[-1L]), c(second, second[-1000L]), 1000L, 1000L)
  expect_true(all(path == 1))
})

test_that("structure.connectivity resolves its components by the levels of interaction factors", {
  data <- data.frame(
    y = 1:8,
    subject = c("s1", "s1", "s2", "s2", "s3", "s3", "s4", "s4"),
    item = c("i1", "i2", "i1", "i2", "i1", "i2", "i1", "i2"),
    session = c("a", "a", "a", "a", "b", "b", "b", "b")
  )
  declaration <- list(vocabulary = "0.1.0", units = list(
    list(name = "subject", columns = list("subject"), role = "participant")
  ))
  found <- structure_findings(data, "y ~ 1 + (1 | subject) + (1 | item:session)",
                              "structure.connectivity", declaration = declaration)[[1L]]
  expect_identical(found$scope, list(first = "item:session", second = "subject"))
  expect_identical(found$statistics$components$value, 2)
  expect_identical(found$statistics$components$count_class, "person")
  expect_identical(found$message$id, "disconnected")
})

test_that("structure.cluster_sizes takes the quantiles at positions ceil(J x p)", {
  # Seven levels of 1 to 7 rows: positions ceil(7/4) = 2, ceil(7/2) = 4 and
  # ceil(21/4) = 6.
  g <- rep(sprintf("g%d", 1:7), 1:7)
  data <- data.frame(y = seq_along(g), g = g)
  values <- statistic_values(structure_findings(data, "y ~ 1 + (1 | g)",
                                                "structure.cluster_sizes")[[1L]])
  expect_identical(values[c("smallest", "lower_quartile", "median", "upper_quartile", "largest")],
                   list(smallest = 1, lower_quartile = 2, median = 4, upper_quartile = 6,
                        largest = 7))
  expect_identical(values$effective_size, (28 - 140 / 28) / 6)
})

test_that("the intraclass correlation follows its definition", {
  local_seed(4)
  g <- sample(sprintf("g%d", 1:6), 40L, TRUE)
  x <- round(rnorm(40) + match(g, sort(unique(g))), 2)
  data <- data.frame(y = seq_along(x), x = x, g = g)
  values <- statistic_values(structure_findings(data, "y ~ x + (1 | g)",
                                                "structure.within_between")[[1L]])
  sizes <- as.vector(table(g))
  means <- as.vector(tapply(x, g, mean))
  ssb <- sum(sizes * (means - mean(x))^2)
  ssw <- sum((x - ave(x, g))^2)
  msb <- ssb / 5
  msw <- ssw / 34
  n0 <- (40 - sum(sizes^2) / 40) / 5
  expect_equal(values$icc, (msb - msw) / (msb + (n0 - 1) * msw), tolerance = 1e-12)
  expect_equal(values$within_share, ssw / (ssb + ssw), tolerance = 1e-12)
})

test_that("the intraclass correlation is the same at extreme magnitudes", {
  # The column is divided by its largest absolute value before any square,
  # so that values near 1e300 or 1e-300 give the statistics of the same data
  # at unit scale instead of NaN or an absent share.
  local_seed(7)
  g <- rep(sprintf("g%d", 1:6), each = 10L)
  base <- data.frame(y = seq_along(g), x = rnorm(60L) + rep(rnorm(6L), each = 10L), g = g)
  expected <- statistic_values(structure_findings(base, "y ~ x + (1 | g)",
                                                  "structure.within_between")[[1L]])
  for (scale in c(1e-310, 1e-200, 1e160, 1e300)) {
    data <- base
    data$x <- base$x * scale
    values <- statistic_values(structure_findings(data, "y ~ x + (1 | g)",
                                                  "structure.within_between")[[1L]])
    expect_equal(values$within_share, expected$within_share, tolerance = 1e-12, label = scale)
    expect_equal(values$icc, expected$icc, tolerance = 1e-12, label = scale)
  }
})

test_that("a rare event within every level varies within the levels", {
  # Two targets among the 200 trials of each of eight subjects: 1% of the
  # rows, in every subject.
  data <- data.frame(y = rep(c(400, 420, 390, 450, 430), 320),
                     subject = rep(sprintf("s%d", 1:8), each = 200),
                     target = rep(c(1, 1, rep(0, 198)), 8))
  status <- function(data, term) {
    found <- structure_findings(data, sprintf("y ~ %s + (1 | subject)", term),
                                "structure.within_between")[[1L]]
    statistic_values(found)$status
  }
  expect_identical(status(data, "target"), "within")
  plan <- design_plan(data, "y ~ target + (1 | subject)")
  expect_identical(plan$ceiling$ir$random[[1L]]$name, "1 + target | subject")
  # A treatment of the subjects with two miscoded rows stays between them.
  data$arm <- rep(c(0, 1), each = 800)
  data$arm[c(3, 900)] <- c(1, 0)
  expect_identical(status(data, "arm"), "between")
  # A subject whose two rows differ has no most frequent value, so it does not
  # make the subjects differ in theirs.
  data <- rbind(data[-3L], data.frame(y = 400, subject = "s9", arm = c(0, 1)))
  data$arm[1:1600] <- 0
  expect_identical(status(data, "arm"), "partially_within")
})
