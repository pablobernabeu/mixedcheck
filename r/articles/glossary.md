# Terms used by mixedcheck

The guides and the reference of mixedcheck use the terms below with the
meanings that the package’s shared specification gives them, in R and in
Python alike. The terms are in alphabetical order, and each entry ends
with a link to a guide section, a help page or a part of the
specification that uses its term. The specification sets out these
meanings in full, starting with the [terms that all its parts
share](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md#scope-and-terms).

## Access log

The access log of a [results document](#results-document) records which
[tiers](#tier) of checks an audit ran, and so whether it had access to
the [outcome](#outcome). Tier T0, whose checks read no outcome, has one
entry marked ‘outcome_blind’, and each higher tier that the run reached
has one entry for the response and one for any [trials
column](#trials-column). The later entries hold the reason given and a
[keyed commitment](#keyed-commitment) to the column. They are ‘planned’
when the run belongs to a [plan](#plan), which the log then names, and
‘exploratory’ when it does not. See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## Analysis sample

The analysis sample is the part of the [design sample](#design-sample)
in which the [response](#response) is present and, for a response with a
[trials column](#trials-column), the number of trials is present and
above 0. The checks of [tiers](#tier) T1 and T2 run on it.
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
gives it beside the design sample.

## Analysis table

The analysis table is the data of a run without the columns of the
[outcome](#outcome), which are the [response](#response), its [trials
column](#trials-column) and any column declared an outcome or derived
from one. Every results document of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
holds a [keyed commitment](#keyed-commitment) to it, and runs at T0 and
T1 on the same data under the same [commitment key](#commitment-key)
give the same commitment. See [Results documents and their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’.

## Assessability

Assessability is the status of a [finding](#finding) that says whether
its check can detect what it looks for in this design. It is ‘adequate’
when the check can, ‘weak’ when it can with reduced power and
‘not_assessable’ when it cannot, as when a prerequisite of the check is
not met. The help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains each status of a finding.

## Assignment

An assignment of a [declaration](#declaration) states how the values of
an assigned variable, such as a treatment arm or a condition, were given
out. It names the [unit](#unit) whose members were assigned and says
whether the assignment was random and whether the variable is constant
within each member (‘between_unit’) or varies within it (‘within_unit’).
It can also name blocks, such as the schools within which pupils were
randomised, and when it leaves out the level, the checks infer the level
from the data and say so. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and
[`declare_assignment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).

## Audit

An audit is a run of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
which applies the [checks](#check) of the [registry](#registry) to the
design of a model before the model is fitted. It returns a [results
object](#results-object) that holds the [results
document](#results-document), with the [findings](#finding) and the
[access log](#access-log), and its internal [sidecar](#sidecar). See
[Auditing the design against the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#auditing-the-design-against-the-plan)
in ‘Get started’.

## Availability

Availability says whether a [finding](#finding), a statistic or a
[rung](#rung) of an [execution binding](#execution-binding) could be
produced, with the value ‘available’ or ‘not_available’. A value that is
not available gives a reason, such as a missing package or declaration
field, a problem too large for the check, a rung that the
[engine](#engine) cannot express or suppression by the [privacy
filter](#privacy-filter). A finding that is not available has no other
status, as the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains.

## Binding

Binding is short for [execution binding](#execution-binding), the
translation of the rungs of a plan for one [engine](#engine). See
[Execution
bindings](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html#execution-bindings)
in the guide to crossed designs.

## Canonical hash

The canonical hash of a value is the [hash](#hash) of its [canonical
JSON](#canonical-json). Equal values have equal canonical hashes in R
and in Python, however they were built or read. The [declaration
hash](#declaration-hash), the hash of an [intermediate
representation](#intermediate-representation-ir) (IR) and the
[design-plan hash](#design-plan-hash) of the same input therefore agree
across the two packages.
[`canonical_hash()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_hash.md)
computes it.

## Canonical JSON

Canonical JSON is the one way of writing a JSON value that both packages
share, the JSON Canonicalization Scheme of RFC 8785. It puts the members
of every object in a fixed order, leaves out white space and writes each
number in a single form. Equal values therefore give equal bytes, the
canonical bytes, in R and in Python. Plans and results documents are
kept as these bytes, from which mixedcheck computes its hashes. See
[`canonical_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/canonical_bytes.md)
and the [rules of
serialisation](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md#serialisation).

## Ceiling

The ceiling of a [plan](#plan) is the most complex random-effects
structure that the plan considers. For each [grouping
factor](#grouping-factor), it holds a [random
intercept](#random-intercept) and a correlated [random
slope](#random-slope) for every fixed term whose variables all vary
within the factor. The plan derives the ceiling from the design, so
random slopes written in the formula are ignored. [Rung](#rung) 0 is the
ceiling restricted to the terms that the design identifies. See
[Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Check

A check is one entry of the [registry](#registry), named by an
identifier of lower-case parts joined by full stops, such as
structure.cluster_sizes. It has a [tier](#tier), reads the table, the
[design sample](#design-sample) or the [analysis
sample](#analysis-sample) and gives one [finding](#finding) for each
element of its [scope](#scope), such as each grouping factor.
[`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
returns the installed registry with all its checks.

## Cluster-randomised trial

A cluster-randomised trial assigns whole clusters, such as classes or
schools, to its arms at random, so the treatment is constant within each
cluster. The [feature](#feature) ‘cluster_randomised’ records this
design and requires a [minimal declaration](#minimal-declaration), and
when the clusters are a grouping factor, a plan protects their random
intercept as that of the [randomisation unit](#randomisation-unit). See
[A cluster-randomised
trial](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#a-cluster-randomised-trial)
in the guide to nested designs.

## Cluster-robust inference

Cluster-robust standard errors measure the uncertainty of the fixed
effects while allowing for any correlation between observations in the
same group, without modelling it, and CR2 is a small-sample correction
of them. A plan for a design whose grouping factors are nested can name
CR2 inference as its [terminal state](#terminal-state)
‘cluster_robust_cr2’, which only the R package offers. The standard
errors are then clustered on the grouping factor that holds all the
others, such as the schools in `(1 | school/class)`. See [The
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#the-plan)
in the guide to nested designs.

## Coding

The coding of a categorical predictor turns its [levels](#level) into
numeric columns of the fixed-effects matrix, one for each level other
than the reference level, by treatment (dummy), sum or simple contrasts.
With treatment coding, the default, each column compares one level with
the reference level, by default the first level, as ‘incongruent’ is
compared with ‘congruent’. A [plan](#plan) freezes the coding of every
categorical predictor, so that every rung, and every audit under the
plan, codes it in the same way. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md).

## Commitment

A commitment is a short value computed from data that later shows
whether the same data were used, without revealing them. Every
commitment that mixedcheck writes is a [keyed
commitment](#keyed-commitment). See [Results documents and their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’.

## Commitment key

A commitment key is a secret of 32 random bytes, written as 64
hexadecimal digits, under which a run computes its [keyed
commitments](#keyed-commitment). It is kept in the internal
[sidecar](#sidecar) and never in a shareable file, since anyone who
knows it can test guesses about the data against the commitments made
under it.
[`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
creates one from a secure source of random bytes, and
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
creates one when it is given none. See [Auditing the design against the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#auditing-the-design-against-the-plan)
in ‘Get started’.

## Contributor

The contributors to a [finding](#finding) are the members of the
[disclosure unit](#disclosure-unit) whose rows it rests on, such as the
participants. Without a disclosure unit, they are the levels of the
grouping factors or, in a model without grouping factors, the rows. The
[privacy filter](#privacy-filter) suppresses the real-valued statistics
and the counts of persons of a finding that has fewer contributors than
the [minimum count](#minimum-count). Under registry 0.1.0, it does the
same when the two largest contributors supply 90% or more of the
finding’s rows. See the [specification of the privacy
filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md).

## Counterbalancing

Counterbalancing rotates the conditions of an experiment over the
participants, so that every condition occurs equally often with each
item or in each position. With counterbalancing lists, each list fixes
the condition of every item and each participant receives one list. A
declaration records this design with the feature ‘counterbalanced’ and
names the column of the lists in its [crossing](#crossing). See [The
experiment](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html#the-experiment)
in the guide to crossed designs.

## Covariance parameters

The covariance parameters of a mixed-effects model are the variances of
its random effects, the covariances between those random effects of a
grouping factor that are allowed to correlate and, in a Gaussian model,
the residual variance. A model with a random intercept and two
correlated slopes by participant has seven of them, three variances and
three covariances for the participants and the residual variance. See
[Auditing the design against the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#auditing-the-design-against-the-plan)
in ‘Get started’.

## Crossed design

In a crossed design, levels of one grouping factor occur with several
levels of another and the reverse, as when each participant sees many
items and each item is seen by many participants. Neither factor is then
nested in the other. Such a design is disconnected when its rows fall
into groups that share no participant and no item, and the random
effects of the two factors are then compared only within each group. See
[Crossed designs: subjects and
items](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.md).

## Crossing

A crossing of a [declaration](#declaration) names two declared
[units](#unit) whose members are crossed, such as participants and
items, so that a label of one unit denotes the same member whichever
member of the other it meets. It can also name the column that holds the
counterbalancing list, and
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
infers a crossing where a label of each of two units meets several
labels of the other. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html#declaring-the-design)
in the guide to crossed designs and
[`declare_crossing()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).

## Declaration

A declaration states what the data alone cannot show about the design
behind them, such as the [units](#unit) and how they nest or cross, what
a row is, what was assigned and how, the [roles](#role) of the columns
and the [estimands](#estimand). It can be built in code or read from a
JSON or YAML file, and every part but the version of its vocabulary is
optional. A check that needs a part that is missing, or that
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
inferred and the analyst has not yet accepted, reports that it is not
available. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and the [specification of
declarations](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md).

## Declaration hash

The declaration hash is the [canonical hash](#canonical-hash) of a
declaration, provenance included, and identifies it. A JSON file that
holds the same declaration, or a YAML file that converts to the same
JSON, gives the same hash, and an audit under a [plan](#plan) must have
the plan’s declaration hash. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’.

## Degrees of freedom between levels

The degrees of freedom between the levels of a [grouping
factor](#grouping-factor) count the independent comparisons between its
levels that remain after the fixed effects. The 24 participants of ‘Get
started’ leave 22 once the intercept and the age group, which are
constant within participants, are taken out. An effect assigned to whole
units, such as schools, rests on these degrees of freedom of the
assigned unit. When the effect varies within a coarser factor, such as
an arm assigned to classes within schools, it has fewer, because the
comparison stays within the schools. When none remain, the variance of
the factor’s random intercept is not identified under restricted maximum
likelihood. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and [The
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#the-plan)
in the guide to nested designs.

## Design matrices

The design matrices of a model hold the numbers that its formula gives
to each row of the [design sample](#design-sample). The fixed-effects
matrix X has a column for each fixed-effect coefficient, and the
random-effects matrix Z has a column for each random effect of each
level of each grouping factor.
[`design_matrices()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_matrices.md)
builds both.

## Design-plan hash

The design-plan hash is the [canonical hash](#canonical-hash) of the
design section of a [plan](#plan). That section holds the hash of any
declaration, the [family](#family) with its [link](#link) and source,
the kind of [ladder](#ladder) and the IR of every [rung](#rung). For a
protected ladder, the section also holds the [protected
set](#protected-set), the [stopping rule](#stopping-rule) with its
version and the [terminal state](#terminal-state). The ceiling, the
verdicts, the [execution bindings](#execution-binding), the language and
the time lie outside the hash, so the R and Python packages give the
same hash for the same design. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
and [Checking and keeping the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#checking-and-keeping-the-plan)
in ‘Get started’.

## Design sample

The design sample is the set of rows in which no column that the model
reads, other than the [response](#response) and its [trials
column](#trials-column), is missing, nor any column that the argument
`sample_columns` names. The checks of [tier](#tier) T0 run on it or on
the whole table, so they read nothing of the outcome, and all the rungs
of a plan share the design sample of its ceiling.
[`design_samples()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_samples.md)
gives it beside the analysis sample.

## Digest

A digest is the value of 32 bytes, written as 64 hexadecimal digits,
that SHA-256 computes from data, or that HMAC-SHA-256, the keyed-hash
message authentication code built on SHA-256, computes from data and a
key. A [hash](#hash) is written as ‘sha256:’ followed by its digest, and
a [keyed commitment](#keyed-commitment) holds its digest in its member
`digest`.
[`hash_bytes()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md)
computes the hash of a sequence of bytes.

## Disclosure unit

The disclosure unit is the declared [unit](#unit) whose members the
[privacy filter](#privacy-filter) counts and protects, either the unit
that the declaration names in `disclosure_unit` or, by default, the one
unit with the role ‘participant’. When the declaration names none and
has no single unit with that role, a document has no disclosure unit,
and the filter counts the levels of the grouping factors, or the rows,
instead. See the [specification of the privacy
filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md).

## Draft declaration

A draft declaration lists under `/provenance/inferred` the [JSON
Pointers](#json-pointer) of the entries that were inferred from the data
and that the analyst has not yet accepted.
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
writes such a draft from the grouping columns of the formula, without
reading the outcome. An inferred entry counts as absent for every check
until the analyst accepts it by removing its pointer from that list, and
a draft cannot serve as a [minimal declaration](#minimal-declaration).
See [Drafting a declaration from the
data](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#drafting-a-declaration-from-the-data)
in ‘Get started’.

## Engine

An engine is the software that fits the models of a plan, such as lme4
and brms in R or the MixedLM model of statsmodels in Python. An engine
can express a [rung](#rung) when it can fit that model as the plan
writes it, and the plan’s [execution binding](#execution-binding) for
the engine records which rungs it can express. See
[Engines](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#engines)
in ‘Get started’.

## Error catalogue

The error catalogue is the list of codes that both packages give for the
same problem, each with its message, such as E7310 for an audit whose
declaration, model or family its plan does not record. An error of
mixedcheck has the class `mixedcheck_error` and a warning the class
`mixedcheck_warning`. The element `issues` of either holds its issues,
each with a code, a message and, where the code has one, the location of
the problem. A few codes are given by one package only, such as E7307 by
the Python package. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and the [specification of
errors](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md).

## Estimand

An estimand is a quantity that a study sets out to estimate. A
declaration states each estimand as a fixed-effect term of the model of
an outcome, such as the term `cond` for the congruency effect. Its kind
is a total effect, a direct effect or an association, and
[`declare_estimand()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
writes one.

## Execution binding

An execution binding translates the rungs of a [plan](#plan) for one
[engine](#engine), whose language, version and fitting function it
names. For each rung, it gives the model as the engine writes it, or
marks the rung as not available when the engine cannot express it.
Bindings lie outside the [design-plan hash](#design-plan-hash), so a
plan has the same rungs and the same hash whichever engines it is bound
to. See
[Engines](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#engines)
in ‘Get started’ and [Execution
bindings](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html#execution-bindings)
in the guide to crossed designs.

## Exploratory

An analysis is exploratory when it does not test effects stated in
advance. A declaration’s [goal](#goal) is ‘exploratory’ unless it is
declared ‘confirmatory’, and a plan without a [focal
estimand](#focal-estimand) has an exploratory [ladder](#ladder), with no
protected set, stopping rule or terminal state. The [access
log](#access-log) marks the access to the outcome of a run without a
plan as ‘exploratory’. The checks of [tier](#tier) T2 run only in an
audit called with `exploratory = TRUE`, as the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
sets out.

## Family

The family of a model is the kind of distribution that it assumes for
the outcome around its prediction. Besides the Gaussian family, which
treats the outcome as normally distributed, mixedcheck accepts the
binomial, Poisson, negative binomial, beta, gamma, inverse Gaussian and
cumulative families. Without the argument `family`, a plan takes the
family that the declared [measurement](#measurement) of the response
implies, and otherwise the Gaussian family. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Family class

The family class groups the families for the [checks](#check) of the
registry and decides which checks apply. When no family is given, it
follows the plan of the audit or, without a plan, the declared
[measurement](#measurement) of the response. It is ‘gaussian’ for the
Gaussian family, ‘bernoulli’ for a binomial response with one trial in
each row and ‘binomial’ for one with a [trials column](#trials-column).
The Poisson and negative binomial families have the class ‘poisson’, and
the beta, gamma, inverse Gaussian and cumulative families the class
‘other’, as the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
lists.

## Feature

A feature of a declaration is a tag that names a kind of design, such as
‘cluster_randomised’, ‘multisite’ or ‘crossed_experiment’, and selects
checks and the wording of messages without changing the data. Some
features require other parts of the declaration, and
‘cluster_randomised’, ‘stepped_wedge’ and ‘partially_nested’ require a
[minimal declaration](#minimal-declaration). See [Labels reused within
schools](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#labels-reused-within-schools)
in the guide to nested designs and
[`declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).

## Finding

A finding is the result of one [check](#check) for one element of its
[scope](#scope), such as one grouping factor, with its statistics, a
message that states what the check found and a status. The status field
‘finding’ is ‘consistent’ when the check found no departure from the
model, ‘detectable_inconsequential’ when it found one below the
registry’s threshold of consequence and ‘consequential’ when the
departure reaches that threshold. The status also gives the
[availability](#availability) and the [assessability](#assessability) of
the finding and, as [threshold](#threshold) explains, its threshold
proximity and validation. The help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains each status.

## Fixed effects

The fixed effects of a mixed-effects model are the coefficients of the
fixed part of its formula, such as the intercept and the effect of the
condition. They describe a typical group, one whose random effects are
all zero, and each fixed term of the formula gives one or more columns
of the fixed-effects matrix. See [The plan in plain
language](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#the-plan-in-plain-language)
in ‘Get started’.

## Focal estimand

A focal estimand is an [estimand](#estimand) that the study is about, as
every declared estimand is unless the declaration marks it as not focal.
A plan protects the random slopes of a focal estimand by each declared
unit within which it varies, and
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
requires a [minimal declaration](#minimal-declaration) when the
declaration names a focal estimand. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Formula

The formula of a model is a string in the style of lme4 that names the
[response](#response), the fixed terms and the random terms with their
[grouping factors](#grouping-factor), such as
`"log(rt) ~ cond + trial + (1 + cond | subject)"`.
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
turns it into an [intermediate
representation](#intermediate-representation-ir), and a [plan](#plan)
ignores the random slopes that it writes. See [Drafting a declaration
from the
data](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#drafting-a-declaration-from-the-data)
in ‘Get started’.

## Goal

The goal of a declaration is ‘confirmatory’ when the study tests effects
stated in advance and ‘exploratory’, the default, when it does not. A
confirmatory goal requires a [minimal
declaration](#minimal-declaration). See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’.

## Gram matrix

Each covariance parameter of a Gaussian mixed-effects model multiplies a
fixed pattern of covariances between the rows of the data. The Gram
matrix holds the inner products of these patterns once the fixed effects
are taken out. When its rank is full, no pattern is a combination of the
others and the design identifies every parameter, which is how the check
identifiability.gram_rank decides [identifiability](#identifiability).
See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and [Auditing the formula as
written](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html#auditing-the-formula-as-written)
in the guide to crossed designs.

## Grouping factor

A grouping factor is a variable whose [levels](#level) group the rows of
the data, such as the participants of an experiment or the schools of a
trial, and that has random effects in the model. It is a column of the
data, or the combination of columns that an interaction such as
`school:class` forms. See [Labels reused within
schools](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#labels-reused-within-schools)
in the guide to nested designs.

## Hash

A hash is the SHA-256 [digest](#digest) of [canonical
JSON](#canonical-json) or of a file, written as ‘sha256:’ followed by 64
lower-case hexadecimal digits. It identifies a value or a file, since
any change gives another hash. Anyone can compute a hash, so the hash of
a small data set can be reversed by trying every possible value, and
shareable files never hold an unkeyed hash of a person’s data. See
[Checking and keeping the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#checking-and-keeping-the-plan)
in ‘Get started’ and
[`hash_file()`](https://pablobernabeu.github.io/mixedcheck/r/reference/hash_bytes.md).

## Identifiability

A model is identified when its design separates every parameter from the
others, so that different values of the parameters imply different
distributions of the data. The check identifiability.gram_rank tests
this for the covariance parameters before any fit, and for a Gaussian
model its verdict, ‘identified’ or ‘not_identified’, is exact. For other
families, it tests a necessary condition only, with the verdict
‘necessary_condition_met’ or ‘not_identified’, and a plan records the
verdict of its ceiling and of every rung. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Identifier scope

The identifier scope of a declared unit nested in another, its
`id_scope`, says whether a label names the same member wherever it
appears (‘global’) or only within its parent member (‘within_parent’).
Classes labelled ‘a’ and ‘b’ in every school have the scope
‘within_parent’, which
[`draft_design()`](https://pablobernabeu.github.io/mixedcheck/r/reference/draft_design.md)
never infers, since reused labels look like crossed units in the data.
See [Labels reused within
schools](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#labels-reused-within-schools)
in the guide to nested designs.

## Informative groups

The informative groups of a random term are the levels of its grouping
factor in whose rows the columns of the term are linearly independent,
as they are for a slope of condition in a participant who meets both
conditions. Levels in which the columns do not all vary inform the
covariance of the term only in part. With few informative groups, a
singular fit, one that estimates zero variance for some combination of
the random effects, becomes likely. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Intermediate representation (IR)

The intermediate representation, or IR, is the canonical description of
one model that
[`formula_ir()`](https://pablobernabeu.github.io/mixedcheck/r/reference/formula_ir.md)
builds from a formula and, when they are given, the declaration and the
data. Its canonical hash is the IR hash. It holds the
[response](#response), the [coding](#coding) of every predictor, the
columns of the fixed part and the random terms with their grouping
factors, but no row of the data and no label of a grouping factor.
Formulas that differ only in shorthand, such as `y ~ a*b` and
`y ~ a + b + a:b`, give byte-identical IRs, while the same terms in
another order can give another IR. See the [specification of the
IR](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md).

## Internal mode

In internal mode, which an audit takes only when asked explicitly with
`privacy = "internal"`, the [privacy filter](#privacy-filter) is skipped
and the results document holds every value, small counts and labels
included. Its banner says so, its file name ends in ‘.internal.json’ and
it must not leave the analyst’s machine. See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## JSON Pointer

A JSON Pointer, such as `/provenance/inferred`, names one place in a
JSON document by the member names and array positions on the path to it,
with positions counted from 0. An issue about a value, such as a member
of a declaration or a plan, gives the JSON Pointer of that value, and a
[draft declaration](#draft-declaration) lists its inferred entries by
theirs.
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md)
reports each problem of a declaration at its JSON Pointer.

## Key identifier

The key identifier names a [commitment key](#commitment-key) without
revealing it, as the first 16 hexadecimal digits of the SHA-256 digest
of the key’s bytes. Each [keyed commitment](#keyed-commitment) records
it, so that the key in the [sidecar](#sidecar) can be matched with the
commitments made under it.
[`commitment_key_id()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
computes it.

## Keyed commitment

A keyed commitment is the HMAC-SHA-256 [digest](#digest) of data under a
[commitment key](#commitment-key), with which whoever holds the key can
show that a run read a given file, analysis table or column of the
outcome. A reader without the key cannot test guesses about the data
against it, as they could against an unkeyed [hash](#hash). A results
document of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
holds keyed commitments to the [analysis table](#analysis-table), to the
data file when the run read one and, in its access log, to each column
of the outcome that the run had access to. See [Results documents and
their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’ and
[`keyed_commitment()`](https://pablobernabeu.github.io/mixedcheck/r/reference/keyed_commitment.md).

## Label

A label is a value of a categorical variable or of a grouping column as
the data hold it, such as a participant’s code or the class name ‘a’.
Labels are compared after Unicode normalisation to form C (NFC), so
spellings that are canonically equivalent count as one label. In a
shareable document, the [privacy filter](#privacy-filter) replaces each
label of a grouping factor or column that a finding would show with a
[pseudonym](#pseudonym). See [Labels reused within
schools](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#labels-reused-within-schools)
in the guide to nested designs.

## Ladder

The ladder of a [plan](#plan) is its sequence of [rungs](#rung), each
one step simpler than the one before. It first simplifies the
correlations between the random effects of each grouping factor and then
drops unprotected random slopes, higher-order terms first, and last the
unprotected random intercepts of factors left without slopes. A
protected ladder, which a plan with a [focal estimand](#focal-estimand)
has, ends at the protected rung, and an exploratory ladder drops slopes
only. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Level

A level is one distinct value of a categorical predictor or of a
[grouping factor](#grouping-factor), such as the condition ‘congruent’
or one participant. A level of a grouping factor formed from several
columns is one combination of their [labels](#label), such as one class
of one school. See [Auditing the
formula](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#auditing-the-formula)
in the guide to nested designs.

## Link

The link of a [family](#family) is the function that maps the mean of
the outcome to the scale on which the effects of the model add up. Under
the logit link of the binomial family, for instance, that scale is the
log-odds of the event. A plan records its family with the family’s
default link. That link is the identity for the Gaussian family, logit
for the binomial, beta and cumulative, log for the Poisson and negative
binomial, inverse for the gamma and `1/mu^2` for the inverse Gaussian
family. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Measurement

The measurement of a declared variable states the kind of values it
holds, which is ‘continuous’, ‘binary’, ‘binomial’, ‘count’,
‘bounded_score’, ‘ordinal’ or ‘positive_duration’. The measurement of
the response implies the family of a plan that is given none, binomial
for ‘binary’ and ‘binomial’, Poisson for ‘count’ and cumulative for
‘ordinal’, and the Gaussian family otherwise. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and
[`declare_variable()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).

## Minimal declaration

A minimal declaration states what a plan needs to know: the units, what
a row is and its [observation key](#observation-key), at least one
outcome and at least one [focal estimand](#focal-estimand). It also
names an assigned variable, unless the study is declared observational.
A confirmatory [goal](#goal) and the features ‘cluster_randomised’,
‘stepped_wedge’ and ‘partially_nested’ require one, as does
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
for a declaration with a focal estimand, and a draft cannot be one. See
[Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and
[`validate_declaration()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_declaration.md).

## Minimum count

The minimum count is the smallest count of persons that a shareable
document shows, 10 in registry 0.1.0. The [privacy
filter](#privacy-filter) suppresses every count of persons below it, 0
included, and the counts of persons and real-valued statistics of a
finding with fewer [contributors](#contributor). See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## Multisite trial

In a multisite trial, the treatment is assigned within each site, such
as to pupils within schools, so it varies within sites and its effect
can differ between them. When the treatment is a focal estimand, a plan
protects its random slope by site together with the random intercept of
the sites. See [A multisite
trial](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#a-multisite-trial)
in the guide to nested designs.

## Nested design

In a nested design, each member of a unit belongs to one member of the
unit above, as each pupil belongs to one class and each class to one
school. The data cannot always show nesting, since labels such as ‘a’
and ‘b’ may be reused in every school, so the declaration states it,
with the [identifier scope](#identifier-scope) of the labels. See
[Nested designs: cluster-randomised and multisite
trials](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.md).

## Observation key

The observation key is the set of columns whose values together identify
each row of the data, such as the participant and the trial number. The
declaration states it, and the check keys.duplicates reports rows that
share a value of the key. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and
[`declare_observation()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).

## Operating characteristics

The operating characteristics of a [stopping rule](#stopping-rule)
describe how an analysis that uses it behaves over many data sets. They
include how often its test of an effect rejects a true null hypothesis
and how often it detects a true effect. A plan written by a 0.x release
records that those of its rule are known only for simulated conditions.
See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Outcome

An outcome is a variable that the study measures and a model explains,
such as a response time, and the declaration gives it the role
‘outcome’. Only the checks of [tiers](#tier) T1 and T2 read it, and the
[access log](#access-log) records every access to it. See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## Outcome access

The outcome access of an audit is the highest [tier](#tier) of checks
that it runs, T0 unless its argument `outcome_access` asks for T1 or T2.
The outcome access of a plan is the highest tier at which the outcome
had been read when the plan was made, and it is T0 for a plan made
without reading the outcome. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Pathology zoo

The pathology zoo is a set of small simulated data sets installed with
both packages, each with a declaration, a preliminary formula and the
findings that
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
is expected to give. Each fixture plants one problem of a study design,
and a matched negative is a similar design without that problem. The
expected findings come from the design that generated the data, never
from either package.
[`pathology_zoo()`](https://pablobernabeu.github.io/mixedcheck/r/reference/pathology_zoo.md)
lists the fixtures and returns any one of them, ready to be audited.

## Plan

A plan sets out, before the outcome is read, the random-effects
structures that a model may take and how one of them will be chosen. It
records the [family](#family) and its [link](#link), the
[ceiling](#ceiling), the [ladder](#ladder) of rungs and, when the
declaration names a focal estimand, the [protected set](#protected-set),
the [stopping rule](#stopping-rule) and the [terminal
state](#terminal-state).
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
builds it from the data, the formula and the declaration, and plans
written by 0.x releases are not for [preregistration](#preregistration).
See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Preregistration

A preregistration is a time-stamped record of a study’s hypotheses,
design and analysis plan, registered before the data are analysed.
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
states a plan in words for one, but plans written by 0.x releases, this
one included, are marked as not for preregistration. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Privacy filter

The privacy filter turns the findings of a run into those of a shareable
results document by withholding or coarsening the values that could
disclose a person’s data. It suppresses counts of persons below the
[minimum count](#minimum-count), values that rest on too few
[contributors](#contributor) or on a dominant few and values from which
a suppressed one could be worked out. Labels become
[pseudonyms](#pseudonym), and every audit applies the filter unless
internal mode is asked for explicitly. See
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
and the [specification of the privacy
filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md).

## Profile

A profile is a set of rules that a JSON document must meet beyond those
of JSON itself. The hashable profile serves declarations, plans, IRs and
the registry. It allows no null, limits the range and the digits of
numbers and requires strings in NFC, so that every value has one
canonical form in both languages. The data profile serves results
documents and their sidecars, and it allows null only for a missing
value that an [availability](#availability) status explains.
[`read_json_strict()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_json_strict.md)
reads a document under either profile.

## Protected set

The protected set of a plan holds the random effects that no rung
removes, starting with the random intercept of each grouping factor that
a declared unit labels, as a [randomisation unit](#randomisation-unit)
or a [replication unit](#replication-unit). It also holds, for each
[focal estimand](#focal-estimand) and each such factor, the random slope
of the estimand’s variables that vary within the factor. The last rung
of a protected ladder, the protected rung, keeps the protected set, and
no stopping rule goes past it. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and [The
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#the-plan)
in the guide to nested designs.

## Pseudonym

A pseudonym, such as ‘#1’, stands in a shareable results document for a
[label](#label) of a grouping factor or column, and the internal
[sidecar](#sidecar) maps each pseudonym back to its label. Registry
0.1.0 has no statistic that lists labels, so its documents hold no
pseudonyms. See [Results documents and their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’.

## Random effects

Random effects let each level of a grouping factor, such as each
participant, depart from what the fixed effects predict, since
observations in the same group may be more alike than observations in
different groups. The model estimates the variances of these departures
and the correlations between those of one factor, which are fixed at
zero when the random effects are uncorrelated, as the formula syntax
`||` writes them. See [The plan in plain
language](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#the-plan-in-plain-language)
in ‘Get started’.

## Random intercept

A random intercept lets the average outcome differ between the levels of
a grouping factor, as between participants who are faster or slower
overall. The ceiling of a plan holds one for every grouping factor. See
[Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Random slope

A random slope lets the effect of a fixed term differ between the levels
of a grouping factor, as a congruency effect may be larger for some
participants than for others. The ceiling of a plan gives a grouping
factor a slope, correlated with its other random effects, for each fixed
term whose variables all vary within its levels. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Randomisation unit

The randomisation unit is the declared unit whose members were assigned
at random, such as the schools of a cluster-randomised trial. A plan
protects the random intercept of its grouping factor, and the check
assignment.unit_in_random_part reports a model whose random part has no
intercept for it. See [The
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#the-plan)
in the guide to nested designs.

## Registry

The registry of checks describes every [check](#check) that both
packages run, with what it reads, its statistics and thresholds, the
rule that grades its finding, its messages and the remedies that a
report lists. Both packages read the same compiled registry, and every
results document records its hash. Registry 0.1.0 holds 24 checks, and
[`read_registry()`](https://pablobernabeu.github.io/mixedcheck/r/reference/read_registry.md)
reads it.

## Replication unit

In a plan, a replication unit is a declared unit that labels a grouping
factor of the model, such as the participants or the items, and that is
not the unit of a randomised assignment. The plan protects its random
intercept. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Response

The response is the column on the left-hand side of the formula, such as
`rt` in `log(rt) ~ cond`, which the model explains. mixedcheck treats it
as an outcome whatever the declaration says, so no check of
[tier](#tier) T0 reads it. An audit refuses a predictor or grouping
column that is the response, as the help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
lists among its errors.

## Results document

A results document records one run of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md),
with the versions of the specification and the software, the privacy
mode and its settings, the hashes and keyed commitments of the inputs,
the [access log](#access-log) and the [findings](#finding).
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
writes it as its canonical bytes beside its internal
[sidecar](#sidecar), and
[`validate_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_results.md)
validates it and, given the sidecar and the data, recomputes its
commitments. See [Results documents and their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’.

## Results object

A results object holds the [results document](#results-document) of an
audit and its internal [sidecar](#sidecar), as a list of class
`mixedcheck_results` with the elements `document` and `sidecar`.
Printing it shows the banner of its privacy mode and one line for each
finding, and between them, for an internal run that reads the outcome,
the rows of the design sample and of the analysis sample.
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
returns it and
[`write_results()`](https://pablobernabeu.github.io/mixedcheck/r/reference/write_results.md)
writes it.

## Role

The role of a declared unit says what its members are, such as
‘participant’, ‘item’ or ‘cluster’. The role of a declared variable says
what the column is in the study, such as ‘outcome’, ‘assigned’ or
‘baseline_covariate’. The data cannot show roles, so the only role that
a draft declaration gives is the role ‘outcome’ of the response, which
the formula names. See [Drafting a declaration from the
data](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#drafting-a-declaration-from-the-data)
in ‘Get started’.

## Rung

A rung is one model of a plan’s [ladder](#ladder), and all rungs share
the fixed effects and differ only in their random effects. Rung 0 holds
the most, and each later rung makes one change to the rung before it.
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
gives the formula of every rung. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Scope

The scope of a [finding](#finding) is the part of the design that it
concerns, such as the whole model, one grouping factor, a pair of
grouping factors, a fixed term, a random term, an assigned variable or a
column. Printing the results of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
shows the scope of each finding.

## Sensitivity analysis

A sensitivity analysis repeats an analysis under another reasonable
choice, such as a simpler model, to show how far the results depend on
that choice. For a plan with a [focal estimand](#focal-estimand) and two
rungs or more,
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
states that the rung that the [stopping rule](#stopping-rule) selects
will be reported with the protected rung and the adjacent rung as
sensitivity analyses declared in advance. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’.

## Shareable mode

Shareable mode, the default of an audit, passes the findings through the
[privacy filter](#privacy-filter), so that the results document may
leave the analyst’s machine. Its banner states that the filter has
reduced the risk of disclosure but that the report is not anonymous
data. See [Auditing the design against the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#auditing-the-design-against-the-plan)
in ‘Get started’.

## Sidecar

The internal sidecar of a results document is a file kept beside it that
holds what must not leave the analyst’s machine. It holds the
[commitment key](#commitment-key) of the run, the label behind each
[pseudonym](#pseudonym) and the hash of the results file. Its name, like
that of an internal document, ends in ‘.internal.json’, and the name of
a shareable document does not. See [Results documents and their
sidecars](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#results-documents-and-their-sidecars)
in ‘Get started’.

## Stopping rule

The stopping rule of a plan will choose, among the fitted rungs, the one
that the confirmatory analysis reports, never going past the protected
rung. This release records the rule but does not apply it. The default,
‘localised_backoff’, moves to the next rung when a rung does not
converge. When the fit gives no variance to a combination of unprotected
random effects alone, it moves to the next rung that drops them.
‘protected_lrt’ moves on while the likelihood-ratio test of a rung
against the next is not significant at an alpha of 0.2, and
‘no_reduction’ keeps rung 0. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md).

## Suppressed value

A suppressed value is one that the [privacy filter](#privacy-filter)
withholds from a shareable document. In a results document, it is
written as null and marked as not available, with the reason
‘privacy_suppressed’ and the rule that applied. A finding of a check of
tier T1 or T2 whose decision rests on a suppressed count of persons is
suppressed as a whole. See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## Terminal state

The terminal state of a plan says how the analysis ends if even the
protected rung fails. With ‘no_confirmatory_model’, the default, no
confirmatory model is reported, and with ‘cluster_robust_cr2’, for
designs whose grouping factors are nested, the analysis uses
[cluster-robust inference](#cluster-robust-inference) with CR2, which
only the R package offers. See [Building the
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#building-the-plan)
in ‘Get started’ and [The
plan](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html#the-plan)
in the guide to nested designs.

## Threshold

A threshold is a value of a statistic at which the rule of a check
changes its grade, such as the threshold of consequence at which a
departure becomes consequential. The threshold proximity of a finding is
‘near_threshold’ when a real-valued statistic lies within the proximity
band of a threshold, where the R and Python packages may grade the
finding differently, and ‘clear’ otherwise. Every threshold of registry
0.1.0 is ‘descriptive’, taken from the literature or set by convention
and not ‘validated’ by a study of its own, so a rule that uses one
grades a finding ‘detectable_inconsequential’ at most. The help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains these statuses.

## Tier

The tier of a check states how much it reads of the [outcome](#outcome).
Checks of tier T0 read the table or the design sample and never the
outcome. Checks of tier T1 read the outcome alone or by grouping factor,
and checks of tier T2 relate it to the predictors. An audit runs the
checks of T1 and T2 only when its argument `outcome_access` asks for
them with a reason, and those of T2 only when it is also exploratory.
See [Reading the
outcome](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#reading-the-outcome)
in ‘Get started’.

## Trials column

A binomial outcome counts the events among a number of trials in each
row, and the trials column, which the declaration names, holds that
number. It counts as part of the outcome, so only the checks of tiers T1
and T2 read it, and the [access log](#access-log) records every access
to it.
[`declare_variable()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md)
names it for an outcome measured as ‘binomial’.

## Unit

A unit is a kind of entity in a study’s design whose members group the
rows of the data, such as participants, items, classes or schools. A
declaration gives each unit the columns that label its members, its
[role](#role) and, for a unit nested in another, that unit and the
[identifier scope](#identifier-scope) of its labels. See [Declaring the
design](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html#declaring-the-design)
in ‘Get started’ and
[`declare_unit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/declaration.md).
