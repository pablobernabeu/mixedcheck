# Validate a plan

Validates a plan in the four stages of the [plan
specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#plan-version-01)
and stops after the first stage that finds a problem. The first three
stages read the plan in the hashable profile, check the version at
`/plan_version` and check the structure against the plan schema, with
the schema of the intermediate representation (IR) for every IR. The
fourth applies the rules in code, which check the recorded hashes, the
rungs and verdicts of the design and its bindings, and the protected set
in every rung. They also check that the terminal state suits the design
and that the ceiling lists each grouping factor of its IR once and in IR
order. Last, they check that a family taken from the declaration has a
response in rung 0 and that every IR follows the rule of
[ir.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md)
(The IR document, Validation).

## Usage

``` r
validate_plan(plan)
```

## Arguments

- plan:

  A plan: the path of a file or the value that
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  returns, as
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  returns it.

## Value

The plan, invisibly: the value read from a file, or the plan given in
memory.

## Errors

A plan that is not valid gives an error of class `mixedcheck_error`,
whose element `issues` lists the problems of the first stage that finds
any, as
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
reports them. That stage gives a problem from reading, E1441 for the
version, the structural issues or the issues of the rules in code:
E1321, E6101, E7301 to E7306, E7308, E7309, E7318 and E7319. The Python
package also gives E7307, for the terminal state cluster_robust_cr2,
which only this package accepts in a plan. The issues are sorted by
pointer, code and message and capped at 100.

## See also

Other plans:
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md),
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md),
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)

## Examples

``` r
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
validate_plan(plan)

# A plan whose declaration hash was edited after the design-plan hash
# was recorded.
plan$design$declaration_hash <- hash_bytes(charToRaw("{}"))
problem <- tryCatch(validate_plan(plan), mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The hash at /design_plan_hash does not match the content it covers."
```
