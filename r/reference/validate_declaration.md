# Validate a design declaration

Reads a declaration of declaration vocabulary 0.1 and checks it in five
stages, stopping after the first stage that finds a problem: reading,
the vocabulary version, the structure against the declaration schema,
names and references, and the rules on meaning, including those of the
minimal declaration. A file whose name ends in '.yaml' or '.yml' is read
as YAML, with every scalar read as a string and converted to the type
that the schema requires at its position, which needs the package yaml.
Any other file is read as JSON with the strict reader in the hashable
profile, and a value in memory, such as a list written by hand, must
pass the writer's checks of the hashable profile.

## Usage

``` r
validate_declaration(declaration, minimal = FALSE)
```

## Arguments

- declaration:

  The path of a file, as a character string, or the declaration as a
  named list.

- minimal:

  Whether the declaration must be a minimal declaration. A minimal
  declaration names the units, says what a row is and how rows are
  identified, and declares at least one outcome, at least one focal
  estimand and, unless the study is observational, an assigned variable.
  A draft cannot serve as one.
  [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  requires one when the declaration names a focal estimand, and a
  confirmatory goal and the features cluster_randomised, stepped_wedge
  and partially_nested require one whatever this argument says.

## Value

The declaration, invisibly: objects as named lists, arrays as unnamed
lists, strings marked UTF-8, numbers as doubles and booleans as logical
values, as
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
returns them.

## Details

The declaration hash is the hash of the canonical bytes of the value
returned, so a YAML file and the JSON file it converts to have the same
hash. The value returned holds strings marked UTF-8, which
[`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
accepts in every locale, whereas an unmarked string outside ASCII in the
value passed in is marked only in a UTF-8 session.

## Errors

A declaration that is not valid gives an error of class
`mixedcheck_error`, whose element `issues` lists the problems found,
each with the `code` of the shared error catalogue and the rendered
`message`. Reading reports one problem, located by the byte `offset` in
the file or by the JSON Pointer of the converted YAML value as
`pointer`. The later stages report every problem they find, located by
JSON Pointer as `pointer`, sorted by pointer, code and message and
capped at 100. A `minimal` that is not `TRUE` or `FALSE` gives an
ordinary error.

## See also

Other declarations:
[`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)

## Examples

``` r
# The declaration of fixture Z19N of the pathology zoo (pathology_zoo()):
# pupils in schools, with a baseline score as a covariate.
declaration <- pathology_zoo("Z19N")$declaration
value <- validate_declaration(declaration)
canonical_hash(value, "hashable")
#> [1] "sha256:3636a6607c536ec9935a580c1730601915e6c40ea7627b9ea11b67ae2e0f5ec2"

# A minimal declaration also states the estimands and an assigned variable.
problem <- tryCatch(validate_declaration(declaration, minimal = TRUE),
                    mixedcheck_error = function(e) e)
vapply(problem$issues, function(issue) issue$code, "")
#> [1] "E2028" "E2030"

# A unit nested in a unit that is not declared.
declaration$units[[2]]$nested_in <- "class"
problem <- tryCatch(validate_declaration(declaration), mixedcheck_error = function(e) e)
problem$issues[[1]]$message
#> [1] "The unit 'class' at /units/1/nested_in is not declared in the units block."
```
