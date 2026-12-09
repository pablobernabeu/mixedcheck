# Changelog

## mixedcheck 0.1.1

First release. mixedcheck audits the design of a study before a
mixed-effects model is fitted, plans the random effects of the model
without reading the outcome and writes results documents that record
each access to the outcome. It shares one specification with the Python
package of the same name: the registry of checks, the schemas, the error
catalogue and the test fixtures.

Version 0.1.0 was submitted to CRAN on 5 December 2026 and was replaced
by this version before it was reviewed, so it was never published.

### Declaring a design

- [`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  and the helpers
  [`declare_unit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_crossing()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_observation()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_assignment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md),
  [`declare_variable()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  and
  [`declare_estimand()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
  build a declaration of the design in code.
  [`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
  writes a draft declaration from the grouping columns of the data
  without reading the outcome. It marks every entry as inferred, and
  each counts as absent until the analyst accepts it.

- [`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
  checks a declaration of vocabulary 0.1, read from a JSON or YAML file
  or given in memory, in the five stages of the [declaration
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md),
  and reports every problem of the first stage that finds any.

### Planning before the outcome

- [`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
  builds the plan of a design without reading the outcome. The plan
  holds the design-implied ceiling, with the counts of each grouping
  factor and the identifiability verdict of the whole ceiling, and rung
  0, the ceiling restricted to identifiable terms. It also holds a
  ladder of simpler rungs, the random effects that the declared units
  and focal estimands protect, the stopping rule, the terminal state and
  the design-plan hash. The terminal state is no_confirmatory_model or,
  for nested grouping factors, cluster_robust_cr2, which the Python
  package does not accept in a plan. This release records the stopping
  rule and fits no model. Plans of 0.x releases are not for
  preregistration, and both the plan and its text say so.

- A plan records the family of the model with its link and where the
  family came from, which is the argument `family`, the measurement that
  the declaration gives the response or, without either, the Gaussian
  family by default. The design-plan hash covers the family, so two
  plans that differ only in their family, or in its source, have
  different hashes.

- When lme4 is installed, a plan holds an execution binding for lme4. It
  names the function that fits the family, which is `lmer()`, `glmer()`
  with its family argument, such as `binomial(link = "logit")`, or
  `glmer.nb()`. It writes each rung as an lme4 formula, with the
  response as lme4 reads it, such as `cbind(y, n - y)` for events out of
  trials. The formula leaves out the weights of a plan with weights,
  which lme4 takes as the argument `weights` of the function. lme4 fits
  neither the beta nor the cumulative family, so for these no rung of
  the binding is available.

- When brms is installed, a plan holds a binding for brms. It names
  `brm()` with the brms family and link of the plan, such as
  `bernoulli(link = "logit")` for a binary outcome, and states that the
  default priors of brms apply, because the plan records none. Each rung
  is written as a brms formula, with the addition terms `trials(n)` and
  `weights(w)` where the model has them, and the binding records the new
  names of the columns whose names brms does not accept. brms can
  express every rung.

- [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  validates a plan. It reports E7318 when the ceiling does not list the
  grouping factors of its intermediate representation (IR) each once and
  in IR order, and E7319 when the family comes from the declaration but
  rung 0 has no response.
  [`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
  states a plan in words that both packages write identically, including
  the family, any weights, the coding of each categorical predictor and
  the function of each binding.
  [`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
  states a plan in plain language for readers with little or moderate
  statistical training, and
  [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
  draws its random effects with base graphics, rung 0 against the
  ceiling or every rung of the ladder. Both read the plan alone, never
  the data.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  takes a plan in its argument `plan`, refuses a run that does not
  belong to it (E7310) and records accesses to the outcome at T1 and T2
  as planned.

### Auditing a design

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  runs the 24 checks of the
  [registry](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)
  on the design of a model and returns a results object, with an access
  log that commits to every outcome column read. The checks of tier T0
  never read the response, its trials or a declared outcome column, and
  a run in which they would read one gives E6069. Those of tier T1 read
  the outcome marginally or by grouping factor when `outcome_access`
  asks for them with a reason. The exploratory check of tier T2,
  outcome.separation, relates the outcome to the predictors by linear
  programs, which lpSolve solves.

- Among the checks are the identifiability of the covariance parameters,
  from the rank of their Gram matrix, and the connected components of
  two crossed grouping factors. Others give the generalised variance
  inflation factor of each main-effect term and the design degrees of
  freedom of an assignment. A model with hundreds of random terms is
  checked in seconds, and outcome.separation limits the size of its
  linear programs, beyond which it is not available or leaves out the
  bounds of the coefficients.

- Each finding states whether the check could run, whether it can detect
  the problem in this design, whether a statistic lies near a threshold
  and whether the thresholds are validated. Every threshold of registry
  0.1.0 is descriptive, taken from the literature or from lme4, or set
  by convention, so a threshold alone never makes a finding
  consequential. The help page of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  explains each status.

- In shareable mode, the default, the privacy filter of the [privacy
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md)
  writes as null the values that could disclose a person’s data, such as
  a count of persons below the minimum count of 10. It also writes as
  null the values from which a reader could infer them. It suppresses a
  finding of an outcome check that rests on such a value, renders
  messages from the written values and replaces labels with pseudonyms,
  which the internal sidecar maps back to them. Internal mode writes
  every value.

- [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  refuses a data frame whose column holds a value outside the declared
  categories of its field with E5012, as
  [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  refuses such a value in a file with E5007.

- The environment variable MIXEDCHECK_TIME fixes the times of a run and
  of a plan, so that either can be repeated byte for byte.

### Formulas and design matrices

- [`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
  parses an lme4-style formula with an in-house parser and builds the
  canonical IR of the model, which both packages compute identically and
  whose canonical hash is the IR hash. A categorical predictor has
  treatment contrasts against its first level unless the argument
  `coding` sets another contrast or reference level, since the level
  order and contrasts of a factor are ignored.

- [`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
  builds the design and analysis samples of an IR, the fixed-effects
  matrix X and the names of the columns that the sequential rule drops,
  the sparse random-effects matrix Z as a `Matrix::dgCMatrix`, and the
  response, trials, offset and weight vectors.
  [`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
  returns the two samples alone. Unlike
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
  neither function keeps a record of reading the outcome.

### Results documents and tables

- [`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
  writes a results document as its canonical bytes and its internal
  sidecar, whose file names must show the privacy mode (E7010).
  [`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
  validates a results document in the five stages of the [results
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md),
  including the rules that a shareable document must meet. With the
  sidecar and the data of the run, it also verifies the results file
  hash, the commitment keys and the commitments to the data. A document
  of another registry gives the warning W7090.

- [`read_table()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_table.md)
  reads a CSV file with the strict reader of the [table
  specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/tables.md),
  under the table block of a declaration or with the types inferred from
  the values.
  [`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
  reads JSON in the hashable or data profile or in the plain mode. Both
  report the first problem with a code of the shared error catalogue.

### Commitments and hashes

- [`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md)
  writes a value by RFC 8785 with ECMAScript number formatting, and
  [`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
  hashes those bytes.
  [`hash_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  and
  [`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
  return SHA-256 hashes.
  [`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md),
  [`commitment_key_id()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
  and
  [`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md)
  create the HMAC-SHA-256 keyed commitments that shareable files carry
  in place of hashes of person-level data.

- A new commitment key comes from /dev/urandom or, where that cannot be
  read, as on Windows, from
  [`openssl::rand_bytes()`](https://rdrr.io/pkg/openssl/man/rand_bytes.html).
  Without openssl, no key can be created there, and the error E1312 asks
  for openssl to be installed or for a key to be supplied.

### The shared specification and the pathology zoo

- The package installs the shared specification: the compiled registry
  of checks, the error catalogue, the schema bundle and the code points
  that Unicode 14.0 assigns.
  [`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
  returns the registry after checking its digest and version, and
  [`spec_versions()`](https://pablobernabeu.github.io/mixedcheck/r/reference/spec_versions.md)
  reports the versions of the registry, the schema bundle and the
  canonicaliser, all 0.1.0. The list of the code points is derived from
  the Unicode Character Database and keeps the Unicode License V3, whose
  notice the file COPYRIGHTS gives.

- [`pathology_zoo()`](https://pablobernabeu.github.io/mixedcheck/r/reference/pathology_zoo.md)
  lists the fixtures of the pathology zoo, small simulated data sets
  that each plant one problem of a study design or are the matched
  negative of one. Given an identifier, it returns a fixture with its
  data, declaration, formula, arguments of
  [`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
  and expected findings. The examples of the help pages use its fixtures
  in place of data of their own.

- The tests run the conformance corpora that both packages share. On
  CRAN, a subset of the tests runs that reaches every exported function,
  every check of the registry and each step and channel of the privacy
  filter, with the first case of each file of the audit corpus and 19
  cases that the tests name, 11 of the 60 fixtures of the zoo in
  internal mode and every seventh double of the corpus of message reals.
  CI runs every test.

### Documentation

- Three vignettes, ‘Get started’, ‘Nested designs: cluster-randomised
  and multisite trials’ and ‘Crossed designs: subjects and items’,
  declare, plan and audit example designs whose data they construct in
  code. The package’s website,
  <https://pablobernabeu.github.io/mixedcheck/r/>, shows them as its
  guides.

- The website also has three articles that are not installed with the
  package. ‘The checks of an audit’ lists every check of the registry
  and explains what its findings mean, ‘Terms used by mixedcheck’
  defines the terms that the guides and the help pages use, and ‘The R
  and Python packages’ sets out what the two packages share, how their
  agreement is tested and where they differ.

- A CITATION file gives the reference that `citation("mixedcheck")`
  prints. In this release, the reference gives the package’s website,
  since the DOI that CRAN registers for a package resolves only once
  CRAN has published it.

### Dependencies

- mixedcheck imports cli (\>= 3.2.0), graphics, grDevices, jsonlite (\>=
  1.6), Matrix (\>= 1.4-1), methods and utf8 (\>= 1.2.4). utf8
  implements Unicode normalisation form C (NFC) under Unicode 14.0, and
  [`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
  draws with graphics and grDevices.

- Of the suggested packages, knitr and rmarkdown build the vignettes,
  and lme4 gives the lme4 binding and serves the tests as an oracle for
  the design matrices. lpSolve solves the linear programs of
  outcome.separation, openssl creates commitment keys where /dev/urandom
  cannot be read, testthat runs the tests and yaml reads declarations
  written in YAML.
