# Package index

## Declaring a design

Build a declaration of a study’s design in code, draft one from the
grouping columns of the data and validate a declaration held in memory
or in a JSON or YAML file.

- [`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_unit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_crossing()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_observation()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_assignment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_variable()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  [`declare_estimand()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  : Build a design declaration in code
- [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
  : Draft a design declaration from the data
- [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  : Validate a design declaration

## Planning before the outcome

Build a plan of nested random-effects structures without reading the
outcome, then validate it, state it for a preregistration, describe it
in plain language and plot it.

Plans written by 0.x releases, this one included, are not for
preregistration, and both the plan and its text say so.

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  : Build the plan of a design
- [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  : Validate a plan
- [`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
  : Write the preregistration text of a plan
- [`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
  : Describe a plan in plain words
- [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
  : Plot the random effects of a plan

## Auditing a design

Run the checks of the registry on the design of a model before it is
fitted, with every access to the outcome logged and, in the default
shareable mode, the findings passed through the privacy filter.

Each finding states whether the check ran, whether it can detect what it
looks for in this design, whether a statistic lies near a threshold and
whether the threshold is validated. No threshold of registry 0.1.0 has
been validated yet, so each is descriptive. The thresholds are taken
from the literature or from lme4, or set by convention, and the
documentation of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains each status. [The checks of an
audit](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.md)
lists every check and explains what its findings mean.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  : Audit the design of a mixed-effects model

## Formulas and design matrices

Parse an lme4-style formula into the canonical intermediate
representation (IR) of the model, which both packages compute
identically, and build its design and analysis samples, its
fixed-effects matrix X and its sparse random-effects matrix Z.

- [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  : Build the canonical IR of a model
- [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
  : Build the design matrices of an IR
- [`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
  : The design and analysis samples of an IR

## Results documents and tables

Write the results document of an audit with its internal sidecar and
validate them, and read CSV tables and JSON documents by the strict
rules of the shared specification.

The [Python
reference](https://pablobernabeu.github.io/mixedcheck/python/api/#results-documents-and-tables)
also lists here `Results`, the class of the results object that
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
returns. In R, a results object is a list of class `mixedcheck_results`.

- [`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
  : Write a results document and its internal sidecar
- [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
  : Validate a results document and verify its sidecar
- [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  : Read a data table with the strict reader
- [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  : Read JSON text with the strict reader

## Commitments and hashes

Create commitment keys and the keyed commitments that shareable files
carry in place of hashes of person-level data, write a value as
canonical JSON, and hash values, bytes and files.

- [`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md)
  : Keyed commitments
- [`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
  [`commitment_key_id()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
  : Commitment keys
- [`hash_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  [`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  : SHA-256 hashes of bytes and files
- [`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md)
  : Canonical bytes of a value
- [`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
  : Hash of the canonical bytes of a value

## The shared specification

Read the registry of checks and the versions of the specification, and
load the pathology zoo of small simulated data sets, all installed with
the package.

The [Python
reference](https://pablobernabeu.github.io/mixedcheck/python/api/#the-shared-specification)
also names here `mixedcheck.__version__`, the version of the package,
which R gives through `packageVersion("mixedcheck")`. It has one more
group, ‘Errors and warnings’, for its classes `MixedcheckError` and
`MixedcheckWarning`. In R, a problem with a code of the shared [error
catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md)
is an error of class `mixedcheck_error` or a warning of class
`mixedcheck_warning`, whose element `issues` holds the codes, and the
help pages list them under Errors.

- [`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
  : The registry of checks
- [`spec_versions()`](https://pablobernabeu.github.io/mixedcheck/r/reference/spec_versions.md)
  : Versions of the shared specification
- [`pathology_zoo()`](https://pablobernabeu.github.io/mixedcheck/r/reference/pathology_zoo.md)
  : The pathology zoo
