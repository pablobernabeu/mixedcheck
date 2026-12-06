# Get started

mixedcheck examines the design of a study before a mixed-effects model is
fitted to its data. Given the data, a formula and a declaration of the design,
it writes a plan for the random effects without reading the outcome. The plan
states the most complex random-effects structure that the design supports, the
order in which that structure would be simplified, the terms that every
simplification keeps, the rule that will choose among the structures and what
happens if even the simplest of them fails. The package also audits the design
with the checks of its registry, and each audit records in its results document
every read of the outcome that it makes.

This guide follows one experiment from its layout, drawn up before any response
is recorded, to a plan, and then audits the experiment against the plan once
the responses are in. Version 0.1.0 writes and checks plans and audits designs
against them. No function of this version fits the models of a plan or applies
its stopping rule, and its plans are not for preregistration, as each of them
states.

## The experiment

Twenty-four participants, twelve younger and twelve older adults, each complete
20 trials of a reaction-time task, ten congruent and ten incongruent, in two
blocks whose order is counterbalanced. Participants with an odd number start
with the congruent block and the others with the incongruent one. The response
time of each trial is the outcome. The layout is known before the study runs,
so the data set can be built now, with the outcome column left empty. Its
values are pandas' missing value `pd.NA` in the nullable type Float64, because
mixedcheck reads a NaN in a float column as a number and not as a missing
value.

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

## What the data show

The model will relate the logarithm of the response time to the condition, the
trial number and the age group, with participants as a grouping factor. The
formula of a plan gives the response, the fixed terms and the grouping factors.
`draft_design()` reads the grouping columns that the formula names, never the
outcome, and drafts a declaration from what they show.

```python exec="1" source="block" result="text" session="getting-started"
formula = "log(rt) ~ cond + trial + group + (1 | subject)"
draft = mc.draft_design(layout, formula)
print(json.dumps({name: draft[name] for name in ("units", "variables")}, indent=2))
print(draft["provenance"]["inferred"])
```

The draft holds a unit for the grouping column `subject` and names `rt` as the
outcome. With more grouping columns it would also record which of them are
nested in or crossed with one another, and it records an observation key when
grouping columns identify every row, which `subject` alone does not. Every
entry that the draft infers is listed under `provenance/inferred`, and it counts
as absent for every check until the analyst accepts it by removing its pointer
from that list. The roles of the units and of the other columns, how `cond` was
assigned, which effect the study is about and how each variable is measured
cannot be read from the data, so the draft leaves them out.

## Declaring the design

`declaration()` assembles a declaration from its blocks, which the
`declare_*()` helpers write, and validates it. A confirmatory goal requires a
minimal declaration, which states what a plan needs to know. It names the
units, says what a row is and how rows are identified, and declares at least
one outcome, at least one focal estimand and, unless the study is
observational, an assigned variable.

```python exec="1" source="above" session="getting-started"
design = mc.declaration(
    units=[mc.declare_unit("subject", ["subject"], role="participant")],
    observation=mc.declare_observation(
        key=["subject", "trial"],
        time_column="trial", time_kind="trial_index", time_within="subject",
    ),
    assignment=[
        mc.declare_assignment("cond", "subject", randomised=False, level="within_unit")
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
file that converts to the same JSON. `validate_declaration()` reads either kind
of file, YAML with PyYAML, which the extra 'yaml' of the package installs.

```python exec="1" source="block" result="text" session="getting-started"
folder = tempfile.mkdtemp()
print(mc.canonical_hash(design, "hashable"))
declaration_file = os.path.join(folder, "declaration.json")
with open(declaration_file, "wb") as file:
    file.write(mc.canonical_bytes(design, "hashable"))
print(mc.canonical_hash(mc.validate_declaration(declaration_file), "hashable"))
```

## Building the plan

`design_plan()` takes the data, the formula and the declaration, and
`preregistration_text()` states the plan in words.

```python exec="1" source="block" result="text" session="getting-started"
plan = mc.design_plan(layout, formula, design)
print(mc.preregistration_text(plan))
```

The formula gives the fixed part and the grouping factors. Random slopes
written in it, here none, are ignored, because the ceiling of each grouping
factor is derived from the design. It holds the random intercept of the factor
and a correlated slope for every fixed term whose variables all vary within the
factor. `cond` and `trial` vary within participants and `group` does not, so
the ceiling is `(1 + cond + trial | subject)`. Its identifiability verdict is
that of the check identifiability.gram_rank, which decides from the rank of a
Gram matrix whether the design separates the covariance parameters of a
Gaussian model, and gives only a necessary condition for other families. The
counts of the ceiling are those that a shareable audit writes, since a plan is
a document to share, and here the privacy filter withholds the number of
informative groups. The 24 participants leave 22 degrees of freedom between
them once the intercept and `group`, the fixed effects that are constant within
participants, are taken out.

Rung 0 is the ceiling restricted to the terms that the design identifies, here
the whole ceiling. The ladder then simplifies correlations before it removes
variances. Rung 1 makes the three terms of the participant block uncorrelated,
and rung 2 drops the slope of `trial`. The ladder stops there, because what is
left is protected. The random intercept of the declared unit `subject` is kept
because participants are the replication unit, and the slope of the focal
effect `cond`, which varies within participants, because without that slope
the test of the effect would ignore how the effect differs between
participants. The last rung is the protected rung. A design whose ceiling holds
terms that it cannot identify loses them in rung 0, and the guide
[Crossed designs: subjects and items](crossed-designs.md) shows such a case.

The plan names the stopping rule that will choose among the rungs,
'localised_backoff' unless the argument `rule` asks for 'protected_lrt' or
'no_reduction'. It also names the terminal state in which the analysis ends if
the protected rung fails, here 'no_confirmatory_model', and the sensitivity
analyses that will be reported beside the selected rung. Its text states its
limits too. Plans written by 0.x releases are not for preregistration, and the
operating characteristics of the rule are known only for simulated conditions.
A plan made after the outcome has been read is built with
`outcome_access="T1"` or `"T2"`, and its text then says that it was planned
after outcome inspection.

The plan itself is a dict in the form of its JSON document.

```python exec="1" source="block" result="text" session="getting-started"
print(sorted(plan))
print(plan["design_plan_hash"])
```

The member `design` holds what the design-plan hash covers, which is the
declaration hash, the IR of every rung, the canonical representation of its
model that `formula_ir()` gives, the protected set, the stopping rule with its
version and the terminal state. The ceiling, the verdicts and the execution
bindings lie outside it. A binding translates the rungs for a fitting engine,
in Python for the MixedLM model of statsmodels when statsmodels is installed,
and records whether the engine can express each rung. The dict below maps each
engine to those verdicts, and it is empty when no engine is installed.

```python exec="1" source="block" result="text" session="getting-started"
availability = {
    entry["binding"]["engine"]["name"]: [
        rung["availability"]["value"] for rung in entry["binding"]["rungs"]
    ]
    for entry in plan["bindings"]
}
print(availability)
```

## Checking and keeping the plan

`validate_plan()` checks a plan held in memory or in a file and returns it when
it is valid. Among its rules, it recomputes the hashes that the plan records,
so a plan whose design was edited after its hash was recorded fails.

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
it was made, the language that made it and its execution bindings.

## Auditing the design against the plan

`audit()` runs the checks of the registry on the design of a model. The checks
of tier T0, the default, read the design and never the outcome. Given a plan,
the run must belong to it. Its declaration hash must equal the plan's, and its
formula must give the IR of a rung, as the formula that `preregistration_text()`
writes for that rung does. The formula of rung 0 can thus leave its intercepts
implicit, as in `log(rt) ~ cond + trial + group + (cond + trial | subject)`,
but it cannot list its terms in another order, which gives another IR.

Each audit commits to its data under a commitment key, as the last sections of
this guide explain. Without the argument `key`, `audit()` creates a key of its
own, and the audits below take a fixed key, so that this guide gives the same
commitments each time it runs. Anyone who knows a key can test guesses about
the data against the commitments made under it, and this key is public, so a
real analysis leaves the key to `audit()`, or takes one from
`new_commitment_key()`, and keeps it private. The first audit takes rung 0.

```python exec="1" source="block" result="text" session="getting-started"
key = "".join(f"{byte:02x}" for byte in range(32))
rung_0 = "log(rt) ~ 1 + cond + trial + group + (1 + cond + trial | subject)"
results = mc.audit(layout, rung_0, design, plan=plan, key=key)
print(results)
```

Each line gives a check, the part of the design it looked at, its finding and a
message. The design identifies all seven covariance parameters of rung 0, the
six of the participant block and the residual variance. The declared key
identifies every row, and `cond` and `trial` vary within participants while
`group` varies between them. The output is shareable, the default, so the
privacy filter has withheld values that could disclose information about a
person, such as the number of trials of each participant. A formula that gives
the IR of no rung is refused.

```python exec="1" source="block" result="text" session="getting-started"
try:
    mc.audit(layout, "log(rt) ~ cond + trial + group + (1 + cond | subject)", design,
             plan=plan, key=key)
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

## Reading the outcome

Once the study has run, the response times are in the data. Here they are
constructed from the layout by integer arithmetic, with a participant effect, a
congruency effect that varies between participants, a practice effect and a
remainder that changes from trial to trial, so that the R and Python versions
of this guide work on the same numbers.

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
not vary. Its finding rests on that count, which counts people, and in a
shareable document the privacy filter suppresses a count of people below its
minimum count, 0 included. A finding of a check that reads the outcome is then
suppressed as a whole, since its status alone would give the count away.
Internal mode, which takes `privacy="internal"`, writes every value, and its
documents must not leave the analyst's machine.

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
commitments, HMAC-SHA-256 digests of the data under the commitment key, since
an unkeyed hash of a small data set can be reversed by trying every possible
value. Every document of `audit()` commits to the analysis table, which holds
every column of the data other than the outcome, and a document of a run that
read its data from a CSV file also commits to the bytes of the file, as
`keyed_commitment()` computes it. The commitments name the key by its
identifier, and the key itself is kept in the internal sidecar of the document,
never in a shareable file. `new_commitment_key()` creates a key from the
operating system's secure source of random bytes.

```python exec="1" source="block" result="text" session="getting-started"
print(mc.commitment_key_id(key))
print(results.document["inputs"]["data"]["analysis_table"]["digest"])
print(sorted(mc.new_commitment_key()))
```

`write_results()` writes the document as its canonical bytes and returns the
hash of the file it wrote. It also writes the internal sidecar, which holds the
commitment key, the pseudonyms of a shareable document and that hash. The file
names must show which files may be shared, so the name of the sidecar, and of
an internal document, ends in '.internal.json', and the name of a shareable
document does not.

```python exec="1" source="block" result="text" session="getting-started"
document_file = os.path.join(folder, "audit.json")
sidecar_file = os.path.join(folder, "audit.sidecar.internal.json")
file_hash = mc.write_results(results, document_file, sidecar_file)
print(file_hash == mc.hash_file(document_file))
```

`validate_results()` validates the document, and with the sidecar and the data
of the run it recomputes every commitment. Data whose outcome differs from that
of the run, here by one millisecond in one response time, no longer match the
commitment to the outcome column. The commitment to the analysis table, which
leaves out the outcome, still matches, so the documents of the runs at T0 and
T1 on the same data can be matched.

```python exec="1" source="block" result="text" session="getting-started"
checked = mc.validate_results(document_file, sidecar_file, data=experiment,
                              declaration=design)
print(checked["privacy"]["mode"])
changed = experiment.copy()
changed.loc[0, "rt"] += 1
try:
    mc.validate_results(document_file, sidecar_file, data=changed, declaration=design)
except mc.MixedcheckError as error:
    print([issue["message"] for issue in error.issues])
```

```python exec="1" session="getting-started"
import shutil

shutil.rmtree(folder, ignore_errors=True)
```

## Next steps

The same functions plan and audit designs with more than one grouping factor.
[Nested designs: cluster-randomised and multisite trials](nested-designs.md)
works through pupils in classes and schools, and
[Crossed designs: subjects and items](crossed-designs.md) through
participants who respond to items. The [reference](api.md) gives the arguments
of each function, what it returns and the codes of its errors.
