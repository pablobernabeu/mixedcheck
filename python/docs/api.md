---
description: Every public name of the Python package mixedcheck, in the groups and order of the R package's reference index.
---

# API reference

Every public name of mixedcheck is documented here, in the groups of the
[R package's reference index](https://pablobernabeu.github.io/mixedcheck/r/reference/)
and in the same order, so that a function is filed under the same heading on
either site. Each name is importable from `mixedcheck` itself. The functions
have the same names and arguments in both languages, and for the same input
they give the same error codes, canonical bytes and hashes. The
[error catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md)
reserves a few codes for one language, such as E7307, which only the Python
package gives, for the terminal state cluster_robust_cr2. The functions
`design_matrices()` and `design_samples()` count rows from 0 here and from 1 in
R, and `design_matrices()` counts random terms in the same way. Indices inside
the intermediate representation (IR) of a model, which `formula_ir()` builds,
count from 0 in both, and a missing value is `None` here and `NA` in R. Where
the membership of a group differs from the R one, the group says so.

## Declaring a design

Build a declaration of a study's design in code, draft one from the grouping columns of the data and validate a declaration held in memory or in a JSON or YAML file.

::: mixedcheck.declaration

::: mixedcheck.declare_unit

::: mixedcheck.declare_crossing

::: mixedcheck.declare_observation

::: mixedcheck.declare_assignment

::: mixedcheck.declare_variable

::: mixedcheck.declare_estimand

::: mixedcheck.draft_design

::: mixedcheck.validate_declaration

## Planning before the outcome

Build a plan of nested random-effects structures without reading the outcome, then validate it, state it for a preregistration, describe it in plain language and plot it.

Plans written by 0.x releases, this one included, are not for preregistration,
and both the plan and its text say so.

::: mixedcheck.design_plan

::: mixedcheck.validate_plan

::: mixedcheck.preregistration_text

::: mixedcheck.describe_plan

::: mixedcheck.plot_plan

## Auditing a design

Run the checks of the registry on the design of a model before it is fitted, with every access to the outcome logged and, in the default shareable mode, the findings passed through the privacy filter.

Each finding states whether the check ran, whether it can detect what it looks
for in this design, whether a statistic lies near a threshold and whether the
threshold is validated. No threshold of registry 0.1.0 has been validated yet,
so each is descriptive. The thresholds are taken from the literature or from
lme4, or set by convention, and the documentation of `audit()` explains each
status. [The checks of an audit](checks.md) lists every check and explains what
its findings mean.

::: mixedcheck.audit

## Formulas and design matrices

Parse an lme4-style formula into the canonical intermediate representation (IR) of the model, which both packages compute identically, and build its design and analysis samples, its fixed-effects matrix X and its sparse random-effects matrix Z.

::: mixedcheck.formula_ir

::: mixedcheck.design_matrices

::: mixedcheck.design_samples

## Results documents and tables

Write the results document of an audit with its internal sidecar and validate them, and read CSV tables and JSON documents by the strict rules of the shared specification.

`Results`, the class of the results object that `audit()` returns, has no
counterpart in the R reference, since a results object in R is a list of class
`mixedcheck_results`.

::: mixedcheck.Results

::: mixedcheck.write_results

::: mixedcheck.validate_results

::: mixedcheck.read_table

::: mixedcheck.read_json_strict

## Commitments and hashes

Create commitment keys and the keyed commitments that shareable files carry in place of hashes of person-level data, write a value as canonical JSON, and hash values, bytes and files.

::: mixedcheck.keyed_commitment

::: mixedcheck.new_commitment_key

::: mixedcheck.commitment_key_id

::: mixedcheck.hash_bytes

::: mixedcheck.hash_file

::: mixedcheck.canonical_bytes

::: mixedcheck.canonical_hash

## The shared specification

Read the registry of checks and the versions of the specification, and load the pathology zoo of small simulated data sets, all installed with the package.

The version of the package itself is `mixedcheck.__version__`, a string such as
`'0.1.1'`, which `audit()` writes among the versions of a results document. It
has no counterpart in the R reference, since R gives the version through
`packageVersion("mixedcheck")`.

::: mixedcheck.read_registry

::: mixedcheck.spec_versions

::: mixedcheck.pathology_zoo

## Errors and warnings

The error and the warning that carry the issues of the shared [error catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md), each issue with its code, its message and, where the code has one, its location. The catalogue lists every code with its name and the condition that raises it.

This group is the Python reference's alone. In R, a problem with a code of the
shared error catalogue is an error of class `mixedcheck_error` or a warning of
class `mixedcheck_warning`, whose element `issues` holds the codes, and the help
pages list them under Errors.

::: mixedcheck.MixedcheckError

::: mixedcheck.MixedcheckWarning
