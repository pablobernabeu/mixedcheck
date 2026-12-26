# Build a design declaration in code

Assembles a declaration of vocabulary 0.1 from its blocks and validates
it with
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md).
The entries of the blocks come from `declare_unit()`,
`declare_crossing()`, `declare_observation()`, `declare_assignment()`,
`declare_variable()` and `declare_estimand()`, or are written as named
lists. A block left `NULL` is absent. The result is the declaration that
the same JSON file gives, with the same hash.

## Usage

``` r
declaration(
  units = NULL,
  crossings = NULL,
  observation = NULL,
  assignment = NULL,
  variables = NULL,
  estimands = NULL,
  table = NULL,
  title = NULL,
  goal = NULL,
  features = NULL,
  disclosure_unit = NULL,
  provenance = NULL,
  vocabulary = "0.1.0",
  minimal = FALSE
)

declare_unit(
  name,
  columns,
  nested_in = NULL,
  id_scope = NULL,
  membership = NULL,
  role = NULL
)

declare_crossing(units, list_column = NULL)

declare_observation(
  key = NULL,
  unit = NULL,
  time_column = NULL,
  time_kind = NULL,
  time_within = NULL
)

declare_assignment(column, unit, randomised, level = NULL, blocks = NULL)

declare_variable(
  role,
  measurement = NULL,
  derived_from = NULL,
  bounds = NULL,
  event_level = NULL,
  trials = NULL,
  exposure_column = NULL,
  exposure_scale = NULL
)

declare_estimand(id, term, kind = NULL, focal = NULL, outcome = NULL)
```

## Arguments

- units:

  For `declaration()`, `NULL` or a list of units, each from
  `declare_unit()` or a named list. For `declare_crossing()`, the names
  of the two crossed units.

- crossings:

  `NULL` or a list of crossings, each from `declare_crossing()` or a
  named list.

- observation:

  `NULL` or the observation block, from `declare_observation()` or a
  named list.

- assignment:

  `NULL` or a list of assignments, each from `declare_assignment()` or a
  named list.

- variables:

  `NULL` or a list of variables named by column, each from
  `declare_variable()` or a named list.

- estimands:

  `NULL` or a list of estimands, each from `declare_estimand()` or a
  named list.

- table:

  `NULL` or the table block, a named list in the form of
  [declarations.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md)
  (table).

- title, goal, disclosure_unit:

  `NULL` or a string. `title` is the title of the study, `goal` is
  'confirmatory' or 'exploratory', and `disclosure_unit` names the
  declared unit whose distinct members the privacy rules count.

- features:

  `NULL` or a character vector of features, any of 'cluster_randomised',
  'multisite', 'stepped_wedge', 'partially_nested', 'longitudinal',
  'intensive_longitudinal', 'family', 'crossed_experiment',
  'counterbalanced', 'trial_level', 'corpus' and 'observational'.

- provenance:

  `NULL` or the provenance block as a named list.

- vocabulary:

  The vocabulary version.

- minimal:

  Whether the declaration must be a minimal declaration, as
  [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  defines it.

- name:

  The name of the unit, unique among the units.

- columns:

  The columns whose values together label a member of the unit.

- nested_in, id_scope, membership:

  `NULL` or a string, as
  [declarations.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md)
  (units) defines them. `nested_in` names the declared unit whose
  members contain the members of this unit. `id_scope` is 'global', when
  a label denotes the same member wherever it appears, or
  'within_parent', when labels are unique only within a member of the
  parent unit. It is required with `nested_in` and allowed only with it.
  `membership`, allowed only with `nested_in`, is 'fixed', the default,
  when each member stays in one member of the parent unit,
  'may_change_over_time' or 'multiple'.

- role:

  For `declare_unit()`, `NULL` or the role of the members of the unit,
  one of 'participant', 'item', 'cluster', 'site', 'family', 'dyad',
  'rater', 'session', 'trial', 'channel' and 'other'. For
  `declare_variable()`, the role of the column, one of 'outcome',
  'assigned', 'baseline_covariate', 'time_varying_covariate',
  'post_assignment_covariate', 'mediator', 'outcome_derived', 'time',
  'block', 'weight', 'offset', 'exclusion_flag', 'id' and 'auxiliary'.

- list_column:

  `NULL` or the column that holds the counterbalancing list, the member
  `list` of a crossing.

- key:

  `NULL` or the columns whose values together identify a row.

- unit:

  For `declare_observation()`, `NULL` or the declared unit of which each
  row is one member. For `declare_assignment()`, the declared unit whose
  members were assigned.

- time_column, time_kind, time_within:

  `NULL` or a string, the members of `time`. `time_column` is the column
  that places a row in time, `time_kind` is 'occasion', 'timestamp',
  'trial_index' or 'duration_since_start', and `time_within` names the
  declared unit within whose members time runs.

- column:

  The assigned column.

- randomised:

  Whether the assignment was randomised.

- level:

  `NULL`, 'between_unit' or 'within_unit'. It is 'between_unit' when
  every member of the unit has one value of the column, and
  'within_unit' when the column varies within the members, as in a
  crossover design. Classes randomised within schools have the unit
  class, the level 'between_unit' and the block school. Without it, the
  level is inferred from the data.

- blocks:

  `NULL` or the declared units within whose members the assignment was
  made.

- measurement:

  `NULL` or the measurement level, one of 'continuous', 'binary',
  'binomial', 'count', 'bounded_score', 'ordinal' and
  'positive_duration'. Without a `family` argument, the measurement that
  the declaration gives the response sets the family class of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and the family that
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  records in a plan.

- derived_from:

  `NULL` or the columns the column was computed from.

- bounds:

  `NULL` or the lowest and highest possible values.

- event_level:

  `NULL` or the value of a binary outcome that counts as the event. It
  has the type of the column: a string for a column of strings or a
  factor, and a number for a column of numbers. A logical column needs
  none, since `TRUE` is its event. Every other value counts as a
  non-event, so code answers that are missing, such as time-outs, as
  missing values.

- trials:

  `NULL` or the column of the number of trials.

- exposure_column, exposure_scale:

  `NULL` or the column and scale, 'raw' or 'log', of the exposure, the
  members of `exposure`.

- id:

  The identifier of the estimand.

- term:

  The fixed-effect term, its variables joined by ':'.

- kind:

  `NULL`, 'total_effect', 'direct_effect' or 'association'.

- focal:

  `NULL`, `TRUE` or `FALSE`. Absent, an estimand is focal, and for each
  grouping factor that is a declared unit,
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  protects the slope of the variables of its term that vary within the
  factor.

- outcome:

  `NULL` or the outcome column of the estimand.

## Value

`declaration()` returns the declaration, invisibly, as
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
returns it. Each `declare_*()` helper returns a named list of the
members that its arguments give, without those left `NULL`, which is one
entry of its block of `declaration()` or, for `declare_observation()`,
the observation block itself.

## Details

`declare_unit()` describes one kind of unit of the design, such as the
pupils or the schools. `declare_crossing()` declares two units whose
members are crossed, as subjects with items, so that a member of each
meets several members of the other. `declare_observation()` says what a
row of the data is and, with the members of `time`, when it was
observed. `declare_assignment()` declares a column whose values were
assigned to the members of a unit, such as the arm of a trial.
`declare_variable()` declares the role of a column and, for a response,
how it was measured. `declare_estimand()` names an effect that the study
sets out to estimate.

Each `declare_*()` helper checks the types of its arguments, and
`declaration()` checks their values when it validates the declaration
that holds the entry.

## Errors

Arguments of the wrong type give an ordinary error, and a declaration
that is not valid the error of
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md).

## See also

Other declarations:
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md),
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)

## Examples

``` r
# Pupils in classes randomised within schools.
d <- declaration(
  units = list(
    declare_unit("school", "school", role = "cluster"),
    declare_unit("class", "class", nested_in = "school", id_scope = "within_parent",
                 role = "cluster"),
    declare_unit("pupil", "pupil", nested_in = "class", id_scope = "global",
                 role = "participant")
  ),
  observation = declare_observation(key = "pupil", unit = "pupil"),
  assignment = list(declare_assignment("arm", "class", randomised = TRUE,
                                       level = "between_unit", blocks = "school")),
  variables = list(score = declare_variable("outcome", measurement = "continuous"),
                   arm = declare_variable("assigned")),
  estimands = list(declare_estimand("itt", "arm", kind = "total_effect")),
  features = "cluster_randomised",
  goal = "confirmatory"
)
canonical_hash(d, "hashable")
#> [1] "sha256:e438b83245fc83ad5000fa3437d555404eae6efd811aec053a0be7ba590fe491"

# Subjects crossed with items, with the condition randomised within subjects.
crossed <- declaration(
  units = list(
    declare_unit("subject", "subject", role = "participant"),
    declare_unit("item", "item", role = "item")
  ),
  crossings = list(declare_crossing(c("subject", "item"))),
  observation = declare_observation(key = c("subject", "item")),
  assignment = list(declare_assignment("cond", "subject", randomised = TRUE,
                                       level = "within_unit")),
  variables = list(rt = declare_variable("outcome", measurement = "positive_duration"),
                   cond = declare_variable("assigned")),
  estimands = list(declare_estimand("priming", "cond", kind = "total_effect")),
  features = "crossed_experiment",
  goal = "confirmatory"
)
canonical_hash(crossed, "hashable")
#> [1] "sha256:44b1a6b2778c8da15dd91070e15327f3fc46e570158b40338d9079fbbf496f7b"
```
