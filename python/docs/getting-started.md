---
description: Follow one experiment from its layout to a random-effects plan, and audit it against the plan once the responses are in.
---

# Get started

mixedcheck examines the design of a study before a mixed-effects model is
fitted to its data. Given the data, a formula and a declaration of the design,
it writes a plan for the random effects without reading the outcome. The plan
states the most complex random-effects structure that the design supports and
the order in which that structure would be simplified. It also states the terms
that every simplification keeps, the rule that will choose among the structures
and what happens if even the simplest of them fails. Besides writing plans, the
package audits the design with the checks of its registry, and each audit
records in its results document every read of the outcome that it makes.

This guide follows one experiment from its layout, drawn up before any response
is recorded, to a plan, and then audits the experiment against the plan once
the responses are in. The current version writes and checks plans and audits
designs against them. No function of this version fits the models of a plan or
applies its stopping rule, and its plans are not for preregistration, as each
of them states. The
[R version of this guide](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html)
follows the same steps.

## The experiment

Twenty-four participants, 12 younger and 12 older adults, each complete 20
trials of a reaction-time task, 10 congruent and 10 incongruent, in two blocks
whose order is counterbalanced. Participants with an odd number start with the
congruent block and the others with the incongruent one. The response time of
each trial is the outcome. The layout is known before the study runs, so the
data set can be built now, with the outcome column left empty. Its values are
pandas' missing value `pd.NA` in the nullable type Float64, because mixedcheck
reads a NaN in a float column as a number and not as a missing value.

```python exec="1" source="block" result="text" session="getting-started"
import itertools
import json
import os
import tempfile

import numpy as np
import pandas as pd

import mixedcheck as mc

layout = pd.DataFrame(
    [(f"s{s:02d}", trial)
     for s, trial in itertools.product(range(1, 25), range(1, 21))],
    columns=["subject", "trial"],
)
number = layout["subject"].str[1:].astype(int)
layout["cond"] = np.where((number % 2 == 1) == (layout["trial"] <= 10),
                          "congruent", "incongruent")
layout["group"] = np.where(number <= 12, "younger", "older")
layout["rt"] = pd.Series(pd.NA, index=layout.index, dtype="Float64")
print(layout.head(3))
print(pd.crosstab(layout["group"], layout["cond"]))
```

## Drafting a declaration from the data

The model will relate the logarithm of the response time to the condition, the
trial number and the age group, with participants as a grouping factor. The
formula of a plan gives the response, the fixed terms and the grouping factors.
It is written as for lme4, with the differences that the
[specification of the formula grammar](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md#differences-from-r-and-lme4)
lists. A formula may use no function other than `offset()` and `log()`, and
`log()` only around the response or the column of an offset. A transformed
predictor, such as `scale(x)`, is therefore added to the data as a column of
its own. [`draft_design()`][mixedcheck.draft_design] reads the grouping columns
that the formula names, never the outcome, and drafts a declaration from what
they show.

```python exec="1" source="block" result="text" session="getting-started"
formula = "log(rt) ~ cond + trial + group + (1 | subject)"
draft = mc.draft_design(layout, formula)
print(json.dumps({name: draft[name] for name in ("units", "variables")}, indent=2))
print(draft["provenance"]["inferred"])
```

The draft holds a unit for the grouping column `subject` and names `rt` as the
outcome. With more grouping columns, it would also record which of them are
nested in or crossed with one another. It records an observation key when
grouping columns identify every row, which `subject` alone does not. Every
entry that the draft infers is listed under `provenance/inferred`, and it counts
as absent for every check until the analyst accepts it by removing its pointer
from that list. To accept every entry at once, the analyst deletes the member
`inferred`, since an empty list is refused with the code E1413. The roles of the
units and of the other columns, how `cond` was assigned, which effect the study
is about and how each variable is measured cannot be read from the data, so the
draft leaves them out.

## Declaring the design

[`declaration()`][mixedcheck.declaration] assembles a declaration from its
blocks, which the `declare_*()` helpers write, and validates it. A confirmatory
goal requires a minimal declaration, which states what a plan needs to know. It
names the units, says what a row is and how rows are identified, and declares at
least one outcome, at least one focal estimand and, unless the study is
observational, an assigned variable. A focal estimand is a quantity that the
study sets out to estimate.

```python exec="1" source="above" session="getting-started"
design = mc.declaration(
    units=[mc.declare_unit("subject", ["subject"], role="participant")],
    observation=mc.declare_observation(
        key=["subject", "trial"],
        time_column="trial", time_kind="trial_index", time_within="subject",
    ),
    assignment=[
        mc.declare_assignment(
            "cond", "subject", randomised=False, level="within_unit"
        )
    ],
    variables={
        "rt": mc.declare_variable("outcome", measurement="positive_duration"),
        "cond": mc.declare_variable("assigned"),
        "trial": mc.declare_variable("time"),
        "group": mc.declare_variable("baseline_covariate"),
    },
    estimands=[mc.declare_estimand("congruency", "cond", kind="total_effect")],
    features=["trial_level"],
    goal="confirmatory",
)
```

The unit `subject` holds the participants. A row is identified by the
participant and the trial number, which also places it in time within the
participant. `cond` was assigned within each participant by counterbalancing
the order of the blocks, without randomisation. The estimand is the congruency
effect, the term `cond`, and as it is not declared otherwise, it is focal. A
declaration that leaves out a block that a minimal declaration needs is refused
with a `MixedcheckError`, whose issues carry the code of the shared error
catalogue and a message that locates the problem.

```python exec="1" source="block" result="text" session="getting-started"
try:
    mc.declaration(
        units=design["units"], observation=design["observation"],
        assignment=design["assignment"], variables=design["variables"],
        goal="confirmatory",
    )
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

A declaration is identified by its hash, the SHA-256 of its canonical JSON
bytes. A JSON file that holds those bytes has the same hash, and so has a YAML
file that converts to the same JSON.
[`validate_declaration()`][mixedcheck.validate_declaration] reads either kind of
file, YAML with PyYAML, which the extra 'yaml' of the package installs.

```python exec="1" source="block" result="text" session="getting-started"
folder = tempfile.mkdtemp()
print(mc.canonical_hash(design, "hashable"))
declaration_file = os.path.join(folder, "declaration.json")
with open(declaration_file, "wb") as file:
    file.write(mc.canonical_bytes(design, "hashable"))
print(mc.canonical_hash(mc.validate_declaration(declaration_file), "hashable"))
```

## Building the plan

[`design_plan()`][mixedcheck.design_plan] takes the data, the formula and the
declaration, and [`preregistration_text()`][mixedcheck.preregistration_text]
states the plan in words.

```python exec="1" source="block" result="text" session="getting-started"
plan = mc.design_plan(layout, formula, design)
print(mc.preregistration_text(plan))
```

The line that begins 'Family:' names the family of the model and its link. No
family was given here, and the measurement declared for `rt` implies none, so
the plan takes the Gaussian family by default. The argument `family` of
`design_plan()` sets another family. A declared measurement of 'binary' or
'binomial' implies the binomial family, 'count' the Poisson family and
'ordinal' the cumulative family. Every family has one link, listed in the
reference of `design_plan()`. Each line that begins 'Coding of' states how a
categorical predictor enters every formula of the plan. `cond` becomes one
numeric column that contrasts 'incongruent' with the reference level
'congruent', and `group` one that contrasts 'younger' with 'older'.

The formula gives the fixed part and the grouping factors. Random slopes
written in it, here none, are ignored, because the plan derives from the design
the ceiling of each grouping factor, the most complex random-effects structure
that the plan considers. The ceiling holds the random intercept of the factor
and a correlated slope for every fixed term whose variables all vary within the
factor. `cond` and `trial` vary within participants and `group` does not, so
the ceiling is `(1 + cond + trial | subject)`. Its identifiability verdict is
that of the check identifiability.gram_rank, which decides from the rank of a
Gram matrix whether the design separates the covariance parameters of a
Gaussian model, and gives only a necessary condition for other families.

The counts of the ceiling are those that a shareable audit writes, since a plan
is a document to share. Here the privacy filter withholds the number of
informative groups, the participants within whom the columns of the random term
have full rank. Every participant is informative, so the number is not small.
Subtracted from the 24 participants, however, it would give the number of
uninformative ones, 0, a count of people below the minimum count of 10. The
plan marks such a count, withheld to protect another, as '(secondary)'. The 24
participants leave 22 degrees of freedom between them once the intercept and
`group`, the fixed effects that are constant within participants, are taken
out.

Rung 0 is the ceiling restricted to the terms that the design identifies, here
the whole ceiling. The ladder then simplifies correlations before it removes
variances. Rung 1 makes the three terms of the participant block uncorrelated,
and rung 2 drops the slope of `trial`. The ladder stops there, because what is
left is protected. The random intercept of the declared unit `subject` is kept
because participants are the replication unit. The slope of the focal effect
`cond`, which varies within participants, is kept because without it the test of
the effect would ignore how the effect differs between participants. The last
rung is the protected rung. A design whose ceiling holds terms that it cannot
identify loses them in rung 0, and the guide
[Crossed designs: subjects and items](crossed-designs.md) shows such a case.

The plan names the stopping rule that will choose among the rungs,
'localised_backoff' unless the argument `rule` asks for 'protected_lrt' or
'no_reduction'. It also names the terminal state in which the analysis ends if
the protected rung fails, here 'no_confirmatory_model', and the sensitivity
analyses that will be reported beside the selected rung. Its text states its
limits too. Plans written by 0.x releases are not for preregistration, and the
operating characteristics of the rule are known only for simulated conditions.
The text also records the tier at which the outcome had been read when the plan
was made, here T0, the default, which marks a plan made without reading the
outcome. A plan made after the outcome has been read is built with
`outcome_access="T1"`, when the outcome was read alone or by grouping factor, or
`"T2"`, when it was related to the predictors. Its text then says that it was
planned after outcome inspection.

The plan itself is a dict in the form of its JSON document.

```python exec="1" source="block" result="text" session="getting-started"
print(sorted(plan))
print(plan["design_plan_hash"])
```

The member `design` holds what the design-plan hash covers. It records the
declaration hash, the family of the model with its link and where the family
came from, and whether the ladder is protected or exploratory. It also records
the intermediate representation (IR) of every rung, the protected set, the
stopping rule with its version and the terminal state. Two plans that differ
only in their family, or in where it came from, therefore have different
design-plan hashes. The IR of a rung is the canonical description of its
model that [`formula_ir()`][mixedcheck.formula_ir] gives. The ceiling, the
verdicts and the execution bindings lie outside the hash.

## The plan in plain language

[`describe_plan()`][mixedcheck.describe_plan] states the plan in plain words for
readers with little or moderate statistical training. It reads the plan alone,
never the data, and says nothing about the study that the plan does not record.

The description is meant for readers of the study, such as co-authors and
reviewers, who want to know what the analysis will do. It accompanies the text
of `preregistration_text()`, which gives the formula of every rung, and does
not replace it.

```python exec="1" source="block" result="text" session="getting-started"
print(mc.describe_plan(plan))
```

The text defines the terms that it needs, such as rung, focal estimand and
engine. It states the family of the model in plain words. For every family but
the Gaussian, it also names the scale on which the effects act, such as the
log-odds of the event for the binomial family. Its last paragraph names the
plan by its design-plan hash.

```python exec="1" session="getting-started"
# Not shown on the page. The figures of plot_plan() are written into the page
# as SVG images with their alt text, and each figure is closed once written.
import base64
import html
import io

import matplotlib

matplotlib.use("Agg")
# A fixed salt keeps the ids inside the SVG the same from build to build.
matplotlib.rcParams["svg.hashsalt"] = "mixedcheck"
import matplotlib.pyplot as plt


def show(figure, alt):
    """Returns a figure as an HTML image, an SVG with its alt text."""
    buffer = io.BytesIO()
    figure.savefig(
        buffer, format="svg", bbox_inches="tight", pad_inches=0.2, metadata={"Date": None}
    )
    plt.close(figure)
    data = base64.b64encode(buffer.getvalue()).decode("ascii")
    return f'<img src="data:image/svg+xml;base64,{data}" alt="{html.escape(alt)}">'
```

[`plot_plan()`][mixedcheck.plot_plan], which needs matplotlib from the extra
'plot', returns a figure of the random effects of rung 0, with a column for each
grouping factor and a row for the intercept and each fixed term. A cell reads
'in rung 0' when rung 0 holds that random effect, and 'excluded' when the
ceiling holds it and rung 0 leaves it out. It reads 'constant' when the plan
treats a term of one variable as constant within the groups, and 'not all vary'
when not every variable of an interaction varies within them. A thick frame
marks the random effects that the plan protects.

```python exec="1" source="block" html="1" session="getting-started"
figure = mc.plot_plan(plan)
print(show(figure, "Random effects of rung 0 for 'subject'. Rung 0 holds the intercept and the slope of 'cond', framed as protected, and the slope of 'trial'. The term 'group' is constant within 'subject'."))  # markdown-exec: hide
```

With `which="ladder"`, `plot_plan()` draws a column for each rung and a row for
each random effect of any rung. A cell reads 'correlated' when the rung holds
the random effect and its correlations with the others of its grouping factor,
and 'uncorrelated' when the rung holds it without them. A cell is blank when
the rung does not hold the random effect. Below these rows, a row for each
execution binding reads 'yes' under each rung that its engine can express and
'no' under the others.

```python exec="1" source="block" html="1" session="getting-started"
figure = mc.plot_plan(plan, which="ladder")
print(show(figure, "Random effects of rungs 0 to 2 for 'subject'. Rung 0 holds the intercept and the slopes of 'cond' and 'trial' as correlated, and rung 1 holds them as uncorrelated. Rung 2 leaves out the slope of 'trial', whose cell is blank. The intercept and the slope of 'cond' are framed as protected in every rung. A row for each engine reads 'yes' under every rung."))  # markdown-exec: hide
```

## Engines

The rungs of a plan, its design-plan hash and the audits of its design are the
same whichever engine fits the models. What depends on the engine is the
execution binding, which translates the rungs for one engine and lies outside
the hash. The Python package writes a binding for the MixedLM model of
statsmodels when statsmodels is installed, and records whether MixedLM can
express each rung. MixedLM fits the Gaussian family alone, so for any other
family the binding names no function and marks every rung as not available. The
dict below maps each engine to those verdicts, and it is empty when no engine is
installed.

```python exec="1" source="block" result="text" session="getting-started"
availability = {
    entry["binding"]["engine"]["name"]: [
        rung["availability"]["value"] for rung in entry["binding"]["rungs"]
    ]
    for entry in plan["bindings"]
}
print(availability)
```

The encoding of a rung that MixedLM can express is the canonical JSON text of
an object that names the response, the columns of the fixed and random parts
and the grouping, printed below for rung 0.

```python exec="1" source="block" result="text" session="getting-started"
for entry in plan["bindings"]:
    encoding = entry["binding"]["rungs"][0]["encoding"]
    print(json.dumps(json.loads(encoding), indent=2))
```

The names in an encoding are the column names of the IR, which
[`design_matrices()`][mixedcheck.design_matrices] lists in `x_columns` for the
fixed part and in `z_columns` for the random terms. MixedLM thus takes as `exog`
the columns of the fixed-effects matrix named in `fixed` and as `exog_re` those
named in `re`. As `groups`, it takes the groups that the columns listed in
`groups` define, here `subject` alone. Its `endog` is the response, the
logarithm of `rt`, as `response_transform` says. Each entry of `vc` names the
column and the grouping variables of a variance component within those groups.
When `groups` is empty, as in rungs 1 and 2 of this plan, all rows form one
group.

The R package writes a binding for lme4 when lme4 is installed. It names the
function of lme4 that fits the family of the plan, `lmer()`, `glmer()` or
`glmer.nb()`, with the family argument that `glmer()` takes, and it writes each
rung as an lme4 formula. lme4 fits neither the beta nor the cumulative family,
so for these the binding names no function and marks every rung as not
available.

When brms is installed, the R package also writes a binding for brms. It names
`brm()` with the brms family that matches the family and link of the plan, and
it states that the default priors of brms apply, since the plan records no
priors. brms accepts only syntactic names, so the binding gives a new name to
each column whose name brms would reject, as `cond[incongruent]` becomes
`cond.incongruent.`, and lists the new names in its member `names`.

A binding for brms does not extend the checks of mixedcheck to Bayesian fits.
The diagnostics of a fitted Bayesian model, among them R-hat, the effective
sample size, divergent transitions and posterior predictive checks, are a field
of their own. Packages such as bayesplot, posterior and loo serve it in R, and
ArviZ in Python.

## Checking and keeping the plan

[`validate_plan()`][mixedcheck.validate_plan] checks a plan held in memory or
in a file and returns it when it is valid. Among its rules, it recomputes the
hashes that the plan records, so a plan whose design was edited after its hash
was recorded fails.

```python exec="1" source="block" result="text" session="getting-started"
import copy

mc.validate_plan(plan)
edited = copy.deepcopy(plan)
edited["design"]["rule"]["id"] = "no_reduction"
try:
    mc.validate_plan(edited)
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

A plan is kept as its canonical bytes, which `validate_plan()` reads back.

```python exec="1" source="block" result="text" session="getting-started"
plan_file = os.path.join(folder, "plan.json")
with open(plan_file, "wb") as file:
    file.write(mc.canonical_bytes(plan, "hashable"))
print(mc.validate_plan(plan_file)["design_plan_hash"])
print(mc.hash_file(plan_file))
```

The two hashes identify different things. The design-plan hash covers the
design alone, so the R and Python packages give the same hash for the same
design. The hash of the file covers the whole plan, including the time at which
it was made, the language that made it and its execution bindings. Setting the
environment variable `MIXEDCHECK_TIME` to a whole number of seconds since
1970-01-01T00:00:00Z fixes that time, as it does for an audit.

## Auditing the design against the plan

[`audit()`][mixedcheck.audit] runs the checks of the registry on the design of a
model. The checks of tier T0, the default, read the design and never the
outcome. Given a plan, the run must belong to it. Its declaration hash must
equal the plan's, and its formula must give the IR of a rung, as the formula
that `preregistration_text()` writes for that rung does. The run takes the
family of the plan, and a call that names another is refused. The formula of rung 0
can thus leave its intercepts implicit, as in
`log(rt) ~ cond + trial + group + (cond + trial | subject)`, but it cannot list
its terms in another order, which gives another IR.

Each audit commits to its data under a commitment key, as the last sections of
this guide explain. Without the argument `key`, `audit()` creates a key of its
own. The audits below take a fixed key, so that this guide gives the same
commitments each time it runs. Anyone who knows a key can test guesses about
the data against the commitments made under it. This key is public, so a real
analysis keeps its key private and either lets `audit()` create it or takes the
member `key` of the dict that
[`new_commitment_key()`][mixedcheck.new_commitment_key] returns. The first
audit takes rung 0.

```python exec="1" source="block" result="text" session="getting-started"
key = "".join(f"{byte:02x}" for byte in range(32))
rung_0 = "log(rt) ~ 1 + cond + trial + group + (1 + cond + trial | subject)"
results = mc.audit(layout, rung_0, design, plan=plan, key=key)
print(results)
```

Each line gives a check, the part of the design it looked at, its finding and a
message. A finding is 'consistent' when the check found no departure,
'detectable inconsequential' when it found one below the threshold of
consequence of its registry entry and 'consequential' when the departure
reaches that threshold. The numerical thresholds of registry 0.1.0 are taken
from the literature or from lme4, or set by convention. None has been
validated yet, so each is 'descriptive', and a rule that uses one never makes
a finding consequential. A consequential finding of this release states an
exact fact of the design or of the data, such as a unit of randomisation that
has no random intercept in the model, or two rows with the same observation
key.

A line that reads 'not available' gives the reason in place of a finding. The
reason 'declaration_missing' comes with the pointer of a field that counts as
absent from the declaration. A finding that the privacy filter withheld reads
'privacy_suppressed', and an audit in internal mode writes it in full. The
status of a finding has other fields besides, such as whether the check can
detect what it looks for in this design. They are in
`results.document["findings"]`, and the entry for
[`audit()`][mixedcheck.audit] in the API reference explains each of them.
[The checks of an audit](checks.md) lists every check of the registry, with its
summary, remedies and references.

The design identifies all seven covariance parameters of rung 0, the six of the
participant block and the residual variance. The declared key identifies every
row, and `cond` and `trial` vary within participants while `group` varies
between them. The output is shareable, the default, so the privacy filter has
withheld values that could disclose information about a person, such as the
number of trials of each participant. A formula that gives the IR of no rung is
refused.

```python exec="1" source="block" result="text" session="getting-started"
try:
    mc.audit(
        layout,
        "log(rt) ~ cond + trial + group + (1 + cond | subject)",
        design,
        plan=plan,
        key=key,
    )
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

## Data read by each function

The functions that this guide calls on the data differ in what they read from
it. Each of them first converts every column of the data, the outcome included.
In a DataFrame, a column whose values are not numbers, strings or booleans, such
as a column of dates, is refused whether or not the formula names it.
`design_plan()`, `audit()` and
[`validate_results()`][mixedcheck.validate_results] also take a declaration.
When the declaration has a table block, which `design` does not, they apply its
missing values, types and categories to the columns. A value outside the
declared categories of its column, in the outcome as anywhere else, stops them
with the code E5012, or E5007 when the data are a comma-separated values (CSV)
file.

Converting a column and checking it against the table block only accept or
refuse its values, or warn of how a file writes them. Such a warning quotes no
value apart from a code for a missing one. In the table below, a function reads
a column when its values enter what the function returns, such as a finding or a
commitment, or the commitments that it recomputes. The outcome columns are the
response, its trials column and the columns declared as outcomes or as derived
from one.

| Function | Columns it reads | Reads the outcome | Record in a results document |
|---|---|---|---|
| `draft_design()` | the grouping columns | no | none |
| `design_plan()` | the columns that the checks of tier T0 read | no | none, though the plan states the tier passed as `outcome_access` |
| `audit()` at T0 | the columns that the checks of tier T0 read, and every column but the outcome columns for the commitment to the analysis table | no, apart from the commitment to the bytes of a CSV file | an entry for T0 in the access log, with the mode 'outcome_blind' |
| `audit()` at T1 or T2 | as at T0, and the response and its trials column | yes | the entry for T0 and, for each tier from T1 to the one reached, an entry for each of these columns with the reason and a keyed commitment to the column |
| `validate_results()` with a sidecar and data | the columns that the commitments of the document cover | when a commitment covers it | none |

The checks of tier T0 read the predictors, the grouping columns, any offset,
weights or sample columns and the other columns that the declaration names, but
never an outcome column. `design_plan()` and `audit()` refuse a formula,
declaration or other argument that would make them read one. `draft_design()`
drafts from the grouping columns. It also builds the IR of the formula and stops
when a predictor cannot be coded, such as a categorical column with one level,
but the draft holds no value of a predictor. No value of the outcome enters a
draft, a plan or a finding of tier T0. A run of `audit()` on a CSV file also
commits to the bytes of the whole file. That commitment changes with the outcome
even at T0, although no check reads the outcome.

The other functions that this guide calls take no data. They work on
declarations, plans, results documents and commitment keys, and
[`hash_file()`][mixedcheck.hash_file] reads the bytes of whatever file it is
given. Among the functions that this guide does not call, `formula_ir()`,
[`design_samples()`][mixedcheck.design_samples] and `design_matrices()` also
take the data. `formula_ir()` reads the predictors, as the levels of a
categorical predictor enter the IR that it returns. `design_samples()` and
`design_matrices()` keep no record of reading the outcome. Yet the analysis
sample that both give depends on which values of the response are missing, and
`design_matrices()` also returns the values of the response and of its trials
column. While the outcome must stay unread, an analyst calls them on data whose
response column, and trials column if any, holds only missing values, as that of
`layout` does. Finally, nothing in the package records what is done with the
data outside it, such as printing their first rows, as the next section does.

## Reading the outcome

Once the study has run, the response times are in the data. Here they are
constructed from the layout by integer arithmetic, so that the R and Python
versions of this guide work on the same numbers. They combine a participant
effect, a congruency effect that varies between participants, a practice effect
and a remainder that changes from trial to trial.

```python exec="1" source="block" result="text" session="getting-started"
participant = 4 * ((number * 37) % 41 - 20)
congruency = 40 + 3 * ((number * 13) % 11 - 5)
remainder = 2 * ((number * 7 + layout["trial"] * (29 + 3 * number)) % 61 - 30)
experiment = layout.assign(
    rt=560 + participant - 2 * layout["trial"]
    + congruency * (layout["cond"] == "incongruent") + remainder
)
print(experiment.head(3))
```

A read of the outcome takes its tier, here T1 for a check that reads the
outcome by grouping factor, and a reason, which the access log records as
given. `audit()` takes the data as a DataFrame, as here, or as the path of a
CSV file, which it reads by the strict rules of the shared specification.

```python exec="1" source="block" result="text" session="getting-started"
results = mc.audit(
    experiment, rung_0, design, plan=plan, key=key, outcome_access="T1",
    reason="Check that response times vary within every participant.",
)
print(json.dumps(results.document["access_log"], indent=2))
```

The access log names the plan and records two entries, one for the checks of
tier T0, which read no outcome, and one for the read of the outcome at T1. That
entry is 'planned', because the run belongs to the plan, and it carries a keyed
commitment to the outcome column. Without a plan, the same read would be
recorded as 'exploratory'.

The check of tier T1 counts the participants within whom the response time does
not vary. Its finding rests on that count of people. In a shareable document,
the privacy filter suppresses such a count below its minimum count, 0 included.
A finding of a check that reads the outcome is then suppressed as a whole,
since its status alone would give the count away. Internal mode, which takes
`privacy="internal"`, writes every value, and its documents must not leave the
analyst's machine.

```python exec="1" source="block" result="text" session="getting-started"
print(results.document["privacy"]["min_count"])


def outcome_findings(results):
    document = dict(results.document)
    document["findings"] = [f for f in document["findings"] if f["tier"] == "T1"]
    return mc.Results(document, results.sidecar)


print(outcome_findings(results))
internal = mc.audit(
    experiment, rung_0, design, plan=plan, key=key, outcome_access="T1",
    reason="Check that response times vary within every participant.",
    privacy="internal",
)
print(outcome_findings(internal))
```

## Results documents and their sidecars

A results document commits to the data that it describes with keyed
commitments, HMAC-SHA-256 digests of the data under the commitment key. It does
not use an unkeyed hash, which for a small data set can be reversed by trying
every possible value. Every document of `audit()` commits to the analysis
table, which holds every column of the data other than the response, its trials
column and the columns declared as outcomes or as derived from one. A document
of a run that read its data from a CSV file also commits to the bytes of the
file, as [`keyed_commitment()`][mixedcheck.keyed_commitment] computes it. The
commitments name the key by its identifier, and the key itself is kept in the
internal sidecar of the document, never in a shareable file.
`new_commitment_key()` creates a key from the operating system's secure source
of random bytes, and gives the code E1316 when it finds no such source.

```python exec="1" source="block" result="text" session="getting-started"
print(mc.commitment_key_id(key))
print(results.document["inputs"]["data"]["analysis_table"]["digest"])
print(sorted(mc.new_commitment_key()))
```

[`write_results()`][mixedcheck.write_results] writes the document as its
canonical bytes and returns the hash of the file it wrote. It also writes the
internal sidecar, which holds the commitment key, the pseudonyms of a shareable
document and that hash. The file names must show which files may be shared, so
the name of the sidecar, and of an internal document, ends in '.internal.json',
and the name of a shareable document does not.

```python exec="1" source="block" result="text" session="getting-started"
document_file = os.path.join(folder, "audit.json")
sidecar_file = os.path.join(folder, "audit.sidecar.internal.json")
file_hash = mc.write_results(results, document_file, sidecar_file)
print(file_hash == mc.hash_file(document_file))
```

[`validate_results()`][mixedcheck.validate_results] validates the document and,
with the sidecar and the data of the run, recomputes every commitment. Data
whose outcome differs from that of the run, here by one millisecond in one
response time, no longer match the commitment to the outcome column. The
commitment to the analysis table, which leaves out the outcome, still matches,
so the documents of the runs at T0 and T1 on the same data can be matched.

```python exec="1" source="block" result="text" session="getting-started"
checked = mc.validate_results(document_file, sidecar_file, data=experiment,
                              declaration=design)
print(checked["privacy"]["mode"])
changed = experiment.copy()
changed.loc[0, "rt"] += 1
try:
    mc.validate_results(
        document_file, sidecar_file, data=changed, declaration=design
    )
except mc.MixedcheckError as error:
    print([issue["message"] for issue in error.issues])
```

## Reading a results document

Of the two files that `write_results()` wrote, the shareable results document is
the one that may leave the analyst's machine. Its reader, such as the reviewer
of a Registered Report, receives it without the sidecar and without the data.
`validate_results()` reads and validates such a file on its own and returns it.

```python exec="1" source="block" result="text" session="getting-started"
received = mc.validate_results(document_file)
print(sorted(received))
```

The nine members of the document hold the following.

| Member | Content |
|---|---|
| `results_version` | the version of the document format, here 0.1.0 |
| `created` | the time at which `audit()` made the document, in Coordinated Universal Time |
| `stream` | 'B', which marks an audit of a design |
| `versions` | the versions of the package, its registry, its schemas and its canonicaliser |
| `software` | the language and its version, and the module that normalises Unicode text, unicodedata, with the version of its Unicode data |
| `privacy` | the privacy mode, here 'shareable', the parameters of the privacy filter and the unit whose members it counts, here `subject` |
| `inputs` | the hash of the registry, the hash and vocabulary version of the declaration, whether the declaration is a draft and whether it was validated as minimal, the formula with its family class and the hash of its IR, and the keyed commitment to the analysis table |
| `access_log` | the plan that the run belongs to, an entry for the checks of tier T0 and one for each read of the outcome, and whether the outcome had been seen before the run, when that was stated |
| `findings` | the findings, each with its check and the version of the check, its tier, the part of the design that the check looked at, its status and, when the finding is available, its message, statistics and support |

The access log names the plan by its design-plan hash, and `inputs` names the
declaration by its hash. A reader who has the files of the plan and the
declaration can compare their hashes with these.

```python exec="1" source="block" result="text" session="getting-started"
print(json.dumps(received["access_log"], indent=2))
print(
    received["access_log"]["plan"]["design_plan_hash"]
    == mc.validate_plan(plan_file)["design_plan_hash"]
)
print(
    received["inputs"]["declaration"]["hash"]
    == mc.canonical_hash(mc.validate_declaration(declaration_file), "hashable")
)
```

The member `plan` holds the design-plan hash and the tier at which the outcome
had been read when the plan was made, here T0, the tier of a plan made without
reading the outcome. The first entry records the checks of tier T0, and the
second the read of `rt` at T1, with its reason and its commitment to the column.
The log has no member `outcome_seen`, because neither the declaration nor the
call of `audit()` stated whether the outcome had been seen before the run.

Without the sidecar and the data, `validate_results()` runs the five stages of
the
[results specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#results-document)
on the document alone. It reads the file by the strict rules of the
specification, checks its version and checks its structure against the results
schema. It then applies the rules on findings and on the access log. Every
available finding needs an entry of its tier in the access log, and an entry
marked 'planned' needs the plan. The times of the entries must not go backwards.
In a shareable document, the invariants of the privacy filter must hold too,
among them that no count of people below the minimum count is written. When the
document names the registry of this release by its hash, each finding is then
compared with the registry entry of its check. A document made with another
registry gets the warning W7090 instead, and its findings are not compared.

A document whose access log has lost its plan, while its entry at T1 is still
marked 'planned', fails.

```python exec="1" source="block" result="text" session="getting-started"
edited = copy.deepcopy(received)
del edited["access_log"]["plan"]
try:
    mc.validate_results(edited)
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

Validation thus confirms that the document is well formed and agrees with itself
and with the registry, but it says nothing about what lies outside the document.
Without the data and the key, which the sidecar keeps, it cannot recompute the
commitments as the previous section did. Nor can it tell, without the sidecar,
whether the file received is the one that `write_results()` wrote. An edited
document that still meets every rule passes, and changing the reason of the read
at T1 is such an edit.

```python exec="1" source="block" result="text" session="getting-started"
edited = copy.deepcopy(received)
edited["access_log"]["entries"][1]["reason"] = "Another reason."
print(mc.canonical_hash(mc.validate_results(edited)) == file_hash)
```

The edited document passes, yet the hash of its canonical bytes, and so of the
file that would hold it, differs from the hash that `write_results()` returned.
The sidecar records that hash, and `validate_results()` reports the difference
with the code E1321 when it is given the sidecar. A reader without the sidecar
can compare the hash that `hash_file()` gives for the file received with a hash
that the analyst reports.

The times of the document come from the clock of the analyst's machine, or from
`MIXEDCHECK_TIME` when it is set, so they cannot prove when a read took place.
The access log records only the accesses of the run that made the document.
Earlier reads enter it only through the tier that the plan records and through
`outcome_seen`, statements of the analyst that the package cannot verify. Reads
outside the package, such as printing the first rows of `experiment`, do not
enter it at all.

```python exec="1" session="getting-started"
import shutil

shutil.rmtree(folder, ignore_errors=True)
```

## Further reading

The same functions plan and audit designs with more than one grouping factor.
[Nested designs: cluster-randomised and multisite trials](nested-designs.md)
works through pupils in classes and schools, and
[Crossed designs: subjects and items](crossed-designs.md) through
participants who respond to items. The [reference](api.md) gives the arguments
of each function, what it returns and the codes of its errors. The
[glossary](glossary.md) defines the terms that the guides and the reference
use.
