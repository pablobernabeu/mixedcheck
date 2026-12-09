"""Layouts and declarations for the tests of plans: subjects crossed with
items, and the cluster-randomised and multisite trials of the guide 'Nested
designs', built as python/docs/nested-designs.md builds them. Every outcome is
missing, as before the data are seen. A plan can also be given a binding that
the R package writes, for brms or another engine of R."""

from __future__ import annotations

import copy
import itertools
from typing import Any

import numpy as np
import pandas as pd

from mixedcheck import (
    canonical_hash,
    declaration,
    declare_assignment,
    declare_crossing,
    declare_estimand,
    declare_observation,
    declare_unit,
    declare_variable,
    design_plan,
)

CLUSTER_FORMULA = "post ~ arm + pre + (1 | school/class)"
SITE_FORMULA = "post ~ arm + pre + (1 | school)"


def crossed_data() -> pd.DataFrame:
    """Subjects crossed with items, a focal condition of two levels within
    both, a covariate that varies between items, a factor of three levels
    within subjects and a second row of every cell."""
    rows = []
    items = [f"i{k:02d}" for k in range(1, 9)]
    subjects = [f"s{k:02d}" for k in range(1, 13)]
    for rep, (s, subject), (i, item) in itertools.product(
        (1, 2), enumerate(subjects, 1), enumerate(items, 1)
    ):
        rows.append(
            {
                "item": item,
                "subject": subject,
                "rep": float(rep),
                "cond": "a" if (i + rep) % 2 == 0 else "b",
                "freq": i / 4,
                "block": ["x", "y", "z"][(s + rep + i) % 3],
                "rt": None,
            }
        )
    frame = pd.DataFrame(rows)
    frame["rt"] = frame["rt"].astype(float)
    return frame


def crossed_declaration(estimands: bool = True, focal: str = "cond") -> Any:
    """The declaration of the crossed layout, with the effect of ``focal`` as
    its estimand unless ``estimands`` is false."""
    return declaration(
        units=[
            declare_unit("subject", ["subject"], role="participant"),
            declare_unit("item", ["item"], role="item"),
        ],
        crossings=[declare_crossing(["subject", "item"])],
        observation=declare_observation(key=["subject", "item", "rep"]),
        variables={
            "rt": declare_variable("outcome", measurement="continuous"),
            focal: declare_variable("assigned"),
        },
        estimands=[declare_estimand(focal, focal, kind="total_effect")] if estimands else None,
        features=["crossed_experiment"],
    )


def cluster_trial() -> pd.DataFrame:
    """Twelve schools of two classes of ten pupils, the schools randomised to
    the arms."""
    trial = pd.DataFrame(
        list(itertools.product([f"sch{s:02d}" for s in range(1, 13)], ["a", "b"], range(1, 11))),
        columns=["school", "class", "pupil"],
    )
    row = np.arange(1, len(trial) + 1)
    trial["pupil"] = [f"p{r:03d}" for r in row]
    school_number = trial["school"].str[3:].astype(int)
    trial["arm"] = np.where(school_number % 2 == 1, "tutoring", "control")
    trial["pre"] = 10 + (row * 7) % 23
    trial["post"] = pd.Series(pd.NA, index=trial.index, dtype="Float64")
    return trial


def cluster_design() -> Any:
    return declaration(
        units=[
            declare_unit("school", ["school"], role="cluster"),
            declare_unit(
                "class", ["class"], nested_in="school", id_scope="within_parent", role="cluster"
            ),
            declare_unit(
                "pupil", ["pupil"], nested_in="class", id_scope="global", role="participant"
            ),
        ],
        observation=declare_observation(key=["pupil"], unit="pupil"),
        assignment=[declare_assignment("arm", "school", randomised=True, level="between_unit")],
        variables={
            "post": declare_variable("outcome", measurement="continuous"),
            "arm": declare_variable("assigned"),
            "pre": declare_variable("baseline_covariate", measurement="continuous"),
        },
        estimands=[declare_estimand("itt", "arm", kind="total_effect")],
        features=["cluster_randomised"],
        goal="confirmatory",
    )


def site_trial() -> pd.DataFrame:
    """Eight schools of twenty pupils, the pupils randomised within each
    school."""
    trial = pd.DataFrame(
        list(itertools.product([f"sch{s:02d}" for s in range(1, 9)], range(1, 21))),
        columns=["school", "pupil"],
    )
    row = np.arange(1, len(trial) + 1)
    trial["arm"] = np.where(trial["pupil"] % 2 == 1, "tutoring", "control")
    trial["pupil"] = [f"p{r:03d}" for r in row]
    trial["pre"] = 10 + (row * 7) % 23
    trial["post"] = pd.Series(pd.NA, index=trial.index, dtype="Float64")
    return trial


def site_design() -> Any:
    return declaration(
        units=[
            declare_unit("school", ["school"], role="site"),
            declare_unit(
                "pupil", ["pupil"], nested_in="school", id_scope="global", role="participant"
            ),
        ],
        observation=declare_observation(key=["pupil"], unit="pupil"),
        assignment=[
            declare_assignment(
                "arm", "pupil", randomised=True, level="between_unit", blocks=["school"]
            )
        ],
        variables={
            "post": declare_variable("outcome", measurement="continuous"),
            "arm": declare_variable("assigned"),
            "pre": declare_variable("baseline_covariate", measurement="continuous"),
        },
        estimands=[declare_estimand("itt", "arm", kind="total_effect")],
        features=["multisite"],
        goal="confirmatory",
    )


def cluster_plan() -> Any:
    """The plan of the cluster-randomised trial of the guide."""
    return design_plan(cluster_trial(), CLUSTER_FORMULA, cluster_design())


def site_plan() -> Any:
    """The plan of the multisite trial of the guide."""
    return design_plan(site_trial(), SITE_FORMULA, site_design())


def with_brms_binding(plan: Any) -> Any:
    """A copy of a plan with a binding for brms 2.22.0 after its first
    binding, as docs/spec/documents.md (Execution bindings) has the R package
    write one for a gaussian plan: the function brm with its family, the
    default priors of brms and the sampler NUTS. Its rungs are those of the
    first binding, since the encodings do not matter here."""
    edited = copy.deepcopy(plan)
    binding = copy.deepcopy(edited["bindings"][0]["binding"])
    binding.update(
        engine={"name": "brms", "version": "2.22.0"},
        language="R",
        function="brm",
        family_call='gaussian(link = "identity")',
        priors="engine_defaults",
        optimisers=[{"name": "NUTS", "settings": {}}],
    )
    edited["bindings"].append({"binding": binding, "hash": canonical_hash(binding, "hashable")})
    return edited


def with_r_binding(plan: Any, name: str, version: str, **members: Any) -> Any:
    """A copy of a plan with a binding of the R package for the engine
    ``name`` after its other bindings, holding the members given, such as
    function, family_call, priors and names, and the optimisers of lme4.
    Every rung is available with a placeholder encoding unless ``members``
    gives the rungs."""
    edited = copy.deepcopy(plan)
    binding: dict[str, Any] = {
        "design_plan_hash": edited["design_plan_hash"],
        "language": "R",
        "engine": {"name": name, "version": version},
        "optimisers": [
            {"name": "nloptwrap", "settings": {}},
            {"name": "Nelder_Mead", "settings": {}},
        ],
        "rungs": [
            {"availability": {"value": "available"}, "encoding": "y ~ 1 + (1 | g)"}
            for _ in edited["design"]["rungs"]
        ],
    }
    binding.update(members)
    edited["bindings"].append({"binding": binding, "hash": canonical_hash(binding, "hashable")})
    return edited
