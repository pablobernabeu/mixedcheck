# Nested designs: cluster-randomised and multisite trials

In a nested design, each unit belongs to one unit of the level above, as each
pupil belongs to one class and each class to one school. This guide plans and
audits two nested designs that differ in the level at which the treatment
varies. In a cluster-randomised trial, whole schools are assigned to an arm, so
the treatment is constant within each school. In a multisite trial, pupils are
assigned within each school, so the treatment varies within schools and its
effect can differ between them. The guide [Get started](getting-started.md)
introduces the functions used here.

```python exec="1" source="above" session="nested-designs"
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

## A cluster-randomised trial

Twelve schools take part in a trial of a tutoring programme, and six of them
are randomised to tutoring and the others to the control arm. In the layout
below, the allocation fell on the schools with an odd number. Each school has
two classes, which its own records label 'a' and 'b', with ten pupils in each.
Every pupil sits a test before the programme, `pre`, and after it, `post`,
which is the outcome and is still empty. The pre-test scores are constructed by
integer arithmetic, so that the R and Python versions of this guide hold the
same data.

```python exec="1" source="block" result="text" session="nested-designs"
cluster_trial = pd.DataFrame(
    list(itertools.product([f"sch{s:02d}" for s in range(1, 13)], ["a", "b"],
                           range(1, 11))),
    columns=["school", "class", "pupil"],
)
row = np.arange(1, len(cluster_trial) + 1)
cluster_trial["pupil"] = [f"p{r:03d}" for r in row]
school_number = cluster_trial["school"].str[3:].astype(int)
cluster_trial["arm"] = np.where(school_number % 2 == 1, "tutoring", "control")
cluster_trial["pre"] = 10 + (row * 7) % 23
cluster_trial["post"] = pd.Series(pd.NA, index=cluster_trial.index, dtype="Float64")
print(cluster_trial.head(3))
```

### Labels reused within schools

The formula `post ~ arm + pre + (1 | school/class)` gives a random intercept
for the schools and one for the classes within schools. `draft_design()`
drafts the units from the grouping columns.

```python exec="1" source="block" result="text" session="nested-designs"
cluster_formula = "post ~ arm + pre + (1 | school/class)"
draft = mc.draft_design(cluster_trial, cluster_formula)
print(json.dumps({name: draft[name] for name in ("units", "crossings")}, indent=2))
```

The draft records the schools and the classes as crossed, because the labels
'a' and 'b' occur in every school, as the labels of crossed units would. That a
label names a class only within its school is a fact about the study, which the
data cannot show, so the draft never infers it. Nor does the formula settle it,
since its grouping `school/class` stands for the factors `school` and
`school:class`, which a model of crossed units can hold as well. The
declaration states it, with the classes nested in the schools and the scope of
their labels 'within_parent'. The pupils are nested in the classes, and their
labels are unique across the study.

```python exec="1" source="above" session="nested-designs"
cluster_design = mc.declaration(
    units=[
        mc.declare_unit("school", ["school"], role="cluster"),
        mc.declare_unit("class", ["class"], nested_in="school",
                        id_scope="within_parent", role="cluster"),
        mc.declare_unit("pupil", ["pupil"], nested_in="class",
                        id_scope="global", role="participant"),
    ],
    observation=mc.declare_observation(key=["pupil"], unit="pupil"),
    assignment=[
        mc.declare_assignment("arm", "school", randomised=True, level="between_unit")
    ],
    variables={
        "post": mc.declare_variable("outcome", measurement="continuous"),
        "arm": mc.declare_variable("assigned"),
        "pre": mc.declare_variable("baseline_covariate", measurement="continuous"),
    },
    estimands=[mc.declare_estimand("itt", "arm", kind="total_effect")],
    features=["cluster_randomised"],
    goal="confirmatory",
)
```

A row is a pupil, and the arm was randomised between schools. The feature
'cluster_randomised' records the kind of design, and it requires a minimal
declaration whatever the goal.

### The plan

```python exec="1" source="block" result="text" session="nested-designs"
cluster_plan = mc.design_plan(cluster_trial, cluster_formula, cluster_design)
print(mc.preregistration_text(cluster_plan))
```

The arm is constant within schools and within classes, so the ceiling holds no
slope of the arm. The pre-test varies within both, so each factor has a
correlated slope of `pre`. The 12 schools leave 10 degrees of freedom between
them once the intercept and the arm, the fixed effects that are constant within
schools, are taken out, and those 10 degrees of freedom are what the comparison
of the arms rests on. The ladder decorrelates the terms of the schools and then
those of the classes, and it drops the slope of `pre` by school and then by
class. What is left is the protected set. The random intercept of the schools is
protected because the schools are the randomisation unit, and without it the
arms would be compared as if the pupils had been randomised one by one. The
random intercept of the classes is protected because the classes are a declared
unit of replication.

When statsmodels is installed, the plan carries a binding for its MixedLM
model, which records for each rung whether MixedLM can express it. MixedLM
cannot express a rung with correlated terms for one grouping factor beside the
terms of another factor above it, so rungs 0 and 1 of this ladder are not
available there. The R package binds its plans to lme4, which can express every
rung of this ladder. The dict below is empty when no engine is installed.

```python exec="1" source="block" result="text" session="nested-designs"
availability = {
    entry["binding"]["engine"]["name"]: [
        rung["availability"]["value"] for rung in entry["binding"]["rungs"]
    ]
    for entry in cluster_plan["bindings"]
}
print(availability)
```

If even the protected rung fails, this plan ends in 'no_confirmatory_model'. A
plan made in R for a design whose grouping factors are nested can declare
instead the terminal state 'cluster_robust_cr2', CR2 cluster-robust inference
clustered on the grouping factor that holds all the others, here the schools.
The Python package does not run this terminal state, and its `design_plan()`
refuses it with the code E7307. Every other plan has the same design section,
and so the same design-plan hash, in both packages.

```python exec="1" source="block" result="text" session="nested-designs"
try:
    mc.design_plan(cluster_trial, cluster_formula, cluster_design,
                   terminal="cluster_robust_cr2")
except mc.MixedcheckError as error:
    print(error.issues[0]["code"])
    print(error.issues[0]["message"])
```

### Auditing the formula

An audit of rung 0 reads the design alone. Its checks of the assignment find
that the arm is constant within every school, that the schools leave 10 degrees
of freedom for the effect of the arm and that the random part holds an
intercept for the schools, the unit of randomisation.

```python exec="1" source="block" result="text" session="nested-designs"
cluster_rung_0 = "post ~ 1 + arm + pre + (1 + pre | school) + (1 + pre | school:class)"
results = mc.audit(cluster_trial, cluster_rung_0, cluster_design,
                   plan=cluster_plan, key=key)
print(only(results, lambda f: f["check"].startswith("assignment.")))
```

A formula that gives the classes a factor of their own, `(1 | class)`, pools
the classes labelled 'a' in all twelve schools into one level, and those
labelled 'b' into another. Such a formula is not a rung of the plan, so it is
audited without the plan, and the audit finds the error.

```python exec="1" source="block" result="text" session="nested-designs"
pooled = mc.audit(cluster_trial, "post ~ arm + pre + (1 | school) + (1 | class)",
                  cluster_design, key=key)
print(only(pooled,
           lambda f: f["status"].get("finding", {}).get("value") != "consistent"))
```

## A multisite trial

In a multisite trial, the arms are assigned within each site. Eight schools take
part, and within each school half of the 20 pupils are randomised to tutoring,
in the layout below those with an odd number within their school.

```python exec="1" source="block" result="text" session="nested-designs"
site_trial = pd.DataFrame(
    list(itertools.product([f"sch{s:02d}" for s in range(1, 9)], range(1, 21))),
    columns=["school", "pupil"],
)
row = np.arange(1, len(site_trial) + 1)
site_trial["arm"] = np.where(site_trial["pupil"] % 2 == 1, "tutoring", "control")
site_trial["pupil"] = [f"p{r:03d}" for r in row]
site_trial["pre"] = 10 + (row * 7) % 23
site_trial["post"] = pd.Series(pd.NA, index=site_trial.index, dtype="Float64")
print(site_trial.head(3))
```

The schools are the sites, and the pupils are nested in them. The arm was
randomised between pupils, in blocks formed by the schools.

```python exec="1" source="block" result="text" session="nested-designs"
site_design = mc.declaration(
    units=[
        mc.declare_unit("school", ["school"], role="site"),
        mc.declare_unit("pupil", ["pupil"], nested_in="school",
                        id_scope="global", role="participant"),
    ],
    observation=mc.declare_observation(key=["pupil"], unit="pupil"),
    assignment=[
        mc.declare_assignment("arm", "pupil", randomised=True, level="between_unit",
                              blocks=["school"])
    ],
    variables={
        "post": mc.declare_variable("outcome", measurement="continuous"),
        "arm": mc.declare_variable("assigned"),
        "pre": mc.declare_variable("baseline_covariate", measurement="continuous"),
    },
    estimands=[mc.declare_estimand("itt", "arm", kind="total_effect")],
    features=["multisite"],
    goal="confirmatory",
)
site_plan = mc.design_plan(site_trial, "post ~ arm + pre + (1 | school)", site_design)
print(mc.preregistration_text(site_plan))
```

Here the arm varies within schools, so the ceiling holds a slope of the arm by
school, and since the arm is the focal effect, its slope is protected together
with the random intercept of the schools. The effect of tutoring can differ
between schools, and a model without that slope would count the 160 pupils as
independent evidence about an effect that was replicated in eight schools. The
ladder decorrelates the three terms and drops the slope of `pre`, and it keeps
the slope of the arm. The identifiability checks of an audit of rung 0 show what
the eight schools support. They leave 7 degrees of freedom between them, and in
every school all three columns of the random term vary.

```python exec="1" source="block" result="text" session="nested-designs"
site_rung_0 = "post ~ 1 + arm + pre + (1 + arm + pre | school)"
site_results = mc.audit(site_trial, site_rung_0, site_design, plan=site_plan, key=key)
print(only(site_results, lambda f: f["check"].startswith("identifiability.")))
```

With the plan written before the outcome is collected, the random-effects
structures of either analysis, and the rule that will choose among them, are
fixed in advance. 'Get started' shows how the outcome is then read under the
plan, and how the results document records each read.
