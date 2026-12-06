# Crossed designs: subjects and items

In a crossed design, every participant responds to many items and every item
is seen by many participants, so neither factor is nested in the other. The
conclusions of such a study should extend to other participants and to other
items, so both are grouping factors of the model, each with random effects of
its own. This guide plans and audits a priming experiment with counterbalanced
lists, a common design of this kind. The guide
[Get started](getting-started.md) introduces the functions used here.

```python exec="1" source="above" session="crossed-designs"
import itertools
import json

import numpy as np
import pandas as pd

import mixedcheck as mc

key = "".join(f"{byte:02x}" for byte in range(32))


def only(results, keep):
    """Keeps the findings of a results object for which keep() is true."""
    document = dict(results.document)
    document["findings"] = [f for f in document["findings"] if keep(f)]
    return mc.Results(document, results.sidecar)
```

The audits below take the fixed commitment key `key`, so that the guide gives
the same commitments each time it runs. Anyone who knows a key can test guesses
about the data against the commitments made under it, and this key is public,
so a real analysis leaves the key to `audit()`, or takes one from
`new_commitment_key()`, and keeps it private. The helper `only()` keeps the
findings of interest.

## The experiment

Twenty-four participants each respond to 16 target words. Each target follows
a prime that is related or unrelated to it, and two counterbalancing lists
decide which. In list A the odd-numbered items are related and in list B the
even-numbered ones. The lists are allocated to participants at random, and in
the layout below list A fell to the participants with an odd number. So each
participant sees every item once, half of them related, and each item is seen
related by half the participants and unrelated by the others. The frequency of
each target word, `freq`, is a property of the item, and the outcome is the
response time, which is still empty.

```python exec="1" source="block" result="text" session="crossed-designs"
priming = pd.DataFrame(
    list(itertools.product([f"s{s:02d}" for s in range(1, 25)],
                           [f"i{i:02d}" for i in range(1, 17)])),
    columns=["subject", "item"],
)
subject_number = priming["subject"].str[1:].astype(int)
item_number = priming["item"].str[1:].astype(int)
priming["list"] = np.where(subject_number % 2 == 1, "A", "B")
priming["cond"] = np.where((item_number % 2 == 1) == (priming["list"] == "A"),
                           "related", "unrelated")
frequency = [2.1, 3.4, 1.8, 4.0, 2.7, 3.1, 1.5, 3.8,
             2.2, 2.9, 4.3, 1.9, 3.6, 2.4, 3.0, 2.6]
priming["freq"] = [frequency[i - 1] for i in item_number]
priming["rt"] = pd.Series(pd.NA, index=priming.index, dtype="Float64")
print(priming.head(3))
print(pd.crosstab(priming["cond"], priming["list"]))
```

## What the data show

The model will relate the logarithm of the response time to the condition and
the word frequency, with participants and items as crossed grouping factors.
The formula below also writes a random intercept for each combination of a
participant and an item.

```python exec="1" source="block" result="text" session="crossed-designs"
formula = "log(rt) ~ cond + freq + (1 | subject) + (1 | item) + (1 | subject:item)"
draft = mc.draft_design(priming, formula)
print(json.dumps({name: draft[name] for name in ("units", "crossings", "observation")},
                 indent=2))
```

The draft finds that participants and items are crossed, since each participant
meets several items and each item several participants. It also finds that the
participant and the item together identify every row, and it proposes them as
the observation key.

## Declaring the design

```python exec="1" source="above" session="crossed-designs"
design = mc.declaration(
    units=[
        mc.declare_unit("subject", ["subject"], role="participant"),
        mc.declare_unit("item", ["item"], role="item"),
    ],
    crossings=[mc.declare_crossing(["subject", "item"], list_column="list")],
    observation=mc.declare_observation(key=["subject", "item"]),
    assignment=[
        mc.declare_assignment("cond", "subject", randomised=True, level="within_unit")
    ],
    variables={
        "rt": mc.declare_variable("outcome", measurement="positive_duration"),
        "cond": mc.declare_variable("assigned"),
        "freq": mc.declare_variable("baseline_covariate", measurement="continuous"),
    },
    estimands=[mc.declare_estimand("priming", "cond", kind="total_effect")],
    features=["crossed_experiment", "counterbalanced", "trial_level"],
    goal="confirmatory",
)
```

The crossing names the column that holds the counterbalancing list. The
condition was assigned within participants, through the random allocation of
the lists, and word frequency is a covariate of the items that the assignment
cannot affect. A row is one trial of a participant on an item, which is not a
member of a declared unit, so the observation names a key and no unit. The
features record a crossed experiment, counterbalanced lists and one row for
each trial.

## Auditing the formula as written

An audit of the formula as written, before any plan is made, shows a problem
with it.

```python exec="1" source="block" result="text" session="crossed-designs"
as_written = mc.audit(priming, formula, design, key=key)
print(only(as_written,
           lambda f: f["status"].get("finding", {}).get("value") != "consistent"))
```

Each participant sees each item once, so every combination of a participant and
an item has one row. The random intercept of `subject:item` then duplicates the
residual, and the two variances cannot be told apart. The problem shows in three
checks, which look at the rank of the Gram matrix of the covariance parameters,
at the confounding of the term with the residual and at the sizes of the levels
of `subject:item`.

## The plan

```python exec="1" source="block" result="text" session="crossed-designs"
plan = mc.design_plan(priming, formula, design)
print(mc.preregistration_text(plan))
```

The ceiling gives the participants a correlated slope of the condition and of
word frequency, which both vary within participants, and the items a slope of
the condition alone, since the frequency of a word does not vary within the
word. With the intercept of `subject:item`, the ceiling is not identified, and
rung 0 leaves that term out and keeps the rest. The participants leave 23
degrees of freedom between them once the intercept is taken out, and the items
leave 14 once the intercept and word frequency, which is constant within items,
are taken out.

The ladder decorrelates the terms of the participants and then those of the
items, and it drops the slope of word frequency by participant. The protected
set holds the random intercepts of both factors and the slopes of the condition
by each of them. The slopes are protected because the priming effect is focal
and varies within both participants and items, and a test of the effect
without them would ignore how the effect varies over participants or over items,
so its conclusions would not extend beyond the participants and the words of
the study. The random intercept of the participants is protected as that of the
randomisation unit, since the lists were allocated to participants at random,
and the random intercept of the items as that of a unit of replication.

An audit of rung 0 against the plan finds every check consistent. Its checks of
identifiability show that the design identifies all ten covariance parameters,
six for the participants, three for the items and the residual variance.

```python exec="1" source="block" result="text" session="crossed-designs"
rung_0 = "log(rt) ~ 1 + cond + freq + (1 + cond + freq | subject) + (1 + cond | item)"
results = mc.audit(priming, rung_0, design, plan=plan, key=key)
print(only(results, lambda f: f["check"].startswith("identifiability.")))
```

## Execution bindings

A binding records, for each rung, whether a fitting engine can express it. In
Python the binding is for the MixedLM model of statsmodels, when statsmodels is
installed. MixedLM cannot express rungs 0 and 1, since they hold correlated
random effects of one factor beside the random effects of the factor crossed
with it, and it expresses rungs 2 and 3 as uncorrelated variance components.
The dict below maps each engine to its verdicts, and it is empty when no engine
is installed.

```python exec="1" source="block" result="text" session="crossed-designs"
availability = {
    entry["binding"]["engine"]["name"]: [
        rung["availability"]["value"] for rung in entry["binding"]["rungs"]
    ]
    for entry in plan["bindings"]
}
print(availability)
```

The R package binds its plans to lme4, which can express every rung of this
ladder. A plan has the same rungs and the same design-plan hash in both
packages. Only the bindings, the language and the time at which the plan was
made differ, and all three lie outside that hash.

Every rung that the stopping rule may select keeps the slopes of the priming
effect by participant and by item, and the plan fixes them before any response
time is recorded. 'Get started' shows how the outcome is then read under the
plan, and how the results document records each read.
