"""Tests of describe_plan() (docs/spec/documents.md, Plan, The description
and the plots of a plan). They check the whole text for the two trials of
the guide 'Nested designs', a crossed fixture of the pathology zoo and a plan
of one rung. They also check the sentences that follow the family, the
outcome, the fixed effects, the coding, the counts, the groupings, the
ladder, the rule and the engines. r/tests/testthat/test-plan-describe.R
expects the same strings of the same plans, since both packages write the
same text."""

from __future__ import annotations

import copy
from collections.abc import Callable
from pathlib import Path
from typing import Any

import pandas as pd
import pytest
from plan_helpers import (
    CLUSTER_FORMULA,
    SITE_FORMULA,
    cluster_design,
    cluster_plan,
    cluster_trial,
    crossed_data,
    crossed_declaration,
    site_design,
    site_plan,
    site_trial,
    with_r_binding,
)

from mixedcheck import (
    MixedcheckError,
    _plan,
    canonical_bytes,
    canonical_hash,
    declaration,
    declare_unit,
    declare_variable,
    describe_plan,
    design_plan,
    pathology_zoo,
    validate_plan,
)
from mixedcheck._plan_describe import count_phrase, term_phrase, words, wrap

FORMULA = "y ~ cond + (1 | subject)"


@pytest.fixture(autouse=True)
def fixed_plan(monkeypatch: pytest.MonkeyPatch) -> None:
    """Plans made at the time 0, with a binding for statsmodels 0.15.0
    whether or not statsmodels is installed."""
    monkeypatch.setenv("MIXEDCHECK_TIME", "0")
    monkeypatch.setattr(_plan, "statsmodels_version", lambda: "0.15.0")


def zoo_plan(fixture_id: str, **arguments: Any) -> Any:
    fixture = pathology_zoo(fixture_id)
    return design_plan(fixture["data"], fixture["formula"], fixture["declaration"], **arguments)


def unbound(plan: Any) -> Any:
    """A copy of a plan without its execution bindings, whose engines differ
    between the packages and with the engines installed."""
    edited = copy.deepcopy(plan)
    edited["bindings"] = []
    return edited


def describe(plan: Any) -> str:
    """The description of a plan without its execution bindings, which both
    packages write identically."""
    return describe_plan(unbound(plan))


def blocks(text: str) -> list[str]:
    """The blocks of a description, each with its lines joined by single
    spaces."""
    return [" ".join(block.split()) for block in text.split("\n\n")]


def block(text: str, start: str) -> str:
    """The first block of a description that starts with ``start``."""
    return next(b for b in blocks(text) if b.startswith(start))


def layout() -> pd.DataFrame:
    """Twelve subjects of four rows each, with a condition that varies within
    subjects, a number of days, a number of trials, a weight and no
    outcome."""
    frame = pd.DataFrame(
        [
            {
                "subject": f"s{s:02d}",
                "cond": "a" if (s + t) % 2 else "b",
                "days": float(1 + t),
                "n": 10.0,
                "w": 1.0 + t / 10,
            }
            for s in range(1, 13)
            for t in range(4)
        ]
    )
    frame["y"] = float("nan")
    return frame


def outcome_declaration(**entry: Any) -> Any:
    """A declaration of the layout whose outcome 'y' has the given members."""
    return declaration(
        units=[declare_unit("subject", ["subject"], role="participant")],
        variables={"y": declare_variable("outcome", **entry)},
    )


def between_data() -> pd.DataFrame:
    """Ten subjects of three rows each, five in each condition, so that the
    condition is constant within subjects."""
    frame = pd.DataFrame(
        [
            {"rep": rep, "subject": f"s{s:02d}", "cond": "a" if s % 2 == 1 else "b"}
            for s in range(1, 11)
            for rep in range(1, 4)
        ]
    )
    frame["y"] = float("nan")
    return frame


def pair_data() -> pd.DataFrame:
    """Twenty subjects of one row in each condition, so that a random slope
    of the condition cannot be told apart from the residual."""
    frame = pd.DataFrame([{"cond": c, "subject": f"s{k:02d}"} for k in range(1, 21) for c in "ab"])
    frame["y"] = float("nan")
    return frame


def focal_interaction_plan() -> Any:
    """The crossed layout with the interaction of the condition and the
    frequency of the items as its focal estimand."""
    interaction = copy.deepcopy(crossed_declaration())
    interaction["estimands"][0]["term"] = "cond:freq"
    return design_plan(crossed_data(), "rt ~ cond * freq + (1 | subject) + (1 | item)", interaction)


# The design-plan hashes of the plans described in full, which
# r/tests/testthat/test-plan-describe.R pins as well, so that both packages
# describe the same plans.
CLUSTER_HASH = "sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43"
SITE_HASH = "sha256:4cf3ffb8f758d53af5714de2eee56c8241648f2567be414d035898c24b76d84a"
CROSSED_HASH = "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff"
ONE_RUNG_HASH = "sha256:84e5ea276a269cdcaf7f86d22d3c1704a64ac01b643cd9f934f11556bfa6da9d"


# The description of the cluster-randomised trial of the guide 'Nested designs'.
CLUSTER_TEXT = (
    "The plan in plain language\n"
    "\n"
    "This description is written from the plan alone, and it says nothing\n"
    "about the study that the plan does not record. The plan sets out a\n"
    "sequence of models, called rungs, that share the fixed effects and\n"
    "differ only in their random effects. Rung 0 has the most random effects,\n"
    "and each later rung is a little simpler. The plan is marked as not for\n"
    "preregistration, as every plan written by a 0.x release of mixedcheck\n"
    "is. The plan records that the outcome had not been read when the plan\n"
    "was made.\n"
    "\n"
    "Fixed effects\n"
    "\n"
    "The model is a linear mixed-effects model of the Gaussian family, which\n"
    "treats the outcome as normally distributed around its prediction. No\n"
    "family was given, so the plan uses the Gaussian family, the default. The\n"
    "outcome is 'post'. The model estimates an intercept and the effects of\n"
    "'arm' and 'pre'. The categorical predictor 'arm', with the levels\n"
    "'control' and 'tutoring', enters the model as one column that compares\n"
    "'tutoring' with its reference level 'control', by treatment (dummy)\n"
    "coding.\n"
    "\n"
    "Groups\n"
    "\n"
    "The observations are grouped by 'school' (12 groups) and the\n"
    "combinations of 'school' and 'class' ('school:class', 24 groups). Each\n"
    "combination of 'school' and 'class' belongs to one group of 'school'.\n"
    "Observations in the same group may be more alike than observations in\n"
    "different groups, and random effects can allow for this. The fixed\n"
    "effects describe a typical group, one whose random effects are all zero.\n"
    "\n"
    "For 'school', 10 degrees of freedom remain between the groups: the\n"
    "number of groups less one for each independent combination of the\n"
    "fixed-effects columns, the intercept included, that does not vary within\n"
    "them. The effect of a predictor that does not vary within these groups,\n"
    "such as 'arm', can be estimated only from the differences between the\n"
    "groups, so these degrees of freedom limit its precision.\n"
    "\n"
    "For the combinations of 'school' and 'class', 22 degrees of freedom\n"
    "remain between the groups: the number of groups less one for each\n"
    "independent combination of the fixed-effects columns, the intercept\n"
    "included, that does not vary within them.\n"
    "\n"
    "Random effects of rung 0\n"
    "\n"
    "The plan starts from the most complex random effects that the design\n"
    "implies: for each grouping, a random intercept and a random slope of\n"
    "each fixed effect whose variables all vary within its groups. A random\n"
    "intercept lets the average level of 'post' differ between the groups,\n"
    "and a random slope lets the effect of a predictor differ between them.\n"
    "Where a grouping has several random effects, the model also estimates\n"
    "the correlations between them, that is, whether groups that differ in\n"
    "one tend to differ in the others. Rung 0 keeps those that the design\n"
    "holds enough information to estimate:\n"
    "\n"
    "- For 'school': a random intercept and a random slope of 'pre', and the\n"
    "  correlation between them.\n"
    "- For the combinations of 'school' and 'class': a random intercept and a\n"
    "  random slope of 'pre', and the correlation between them.\n"
    "\n"
    "There is no random slope of 'arm' for 'school' or for the combinations\n"
    "of 'school' and 'class', because the plan treats 'arm' as constant\n"
    "within these groups, so the data cannot show whether its effect differs\n"
    "between them.\n"
    "\n"
    "Simpler models\n"
    "\n"
    "Each later rung is a simpler model that makes one change to the rung\n"
    "before it, in an order that the plan fixes before any model is fitted:\n"
    "\n"
    "- Rung 1: the model no longer estimates the correlations between the\n"
    "  random effects for 'school', and treats them as unrelated.\n"
    "- Rung 2: the model no longer estimates the correlations between the\n"
    "  random effects for the combinations of 'school' and 'class', and\n"
    "  treats them as unrelated.\n"
    "- Rung 3: the random slope of 'pre' for 'school' is removed.\n"
    "- Rung 4: the random slope of 'pre' for the combinations of 'school' and\n"
    "  'class' is removed.\n"
    "\n"
    "Rung 4, the simplest model that the plan allows, is the protected rung.\n"
    "No rung removes these random effects:\n"
    "\n"
    "- The random intercept for 'school', because the declaration names these\n"
    "  groups as the units of a randomised assignment.\n"
    "- The random intercept for the combinations of 'school' and 'class',\n"
    "  because the declaration names these groups as one of the study's\n"
    "  units.\n"
    "\n"
    "A rule fixed in advance, 'localised_backoff' (version 1), chooses the\n"
    "rung for the confirmatory analysis. It starts at rung 0 and moves to the\n"
    "next rung when a fit does not converge. When a fit finds no variation\n"
    "between the groups in random effects that the plan does not protect, it\n"
    "moves to the next rung that removes them, and otherwise it keeps the\n"
    "rung. It never moves past the protected rung. How well the rule works is\n"
    "known only from simulations until its validation study has run. If even\n"
    "the protected rung cannot be estimated, no confirmatory model is\n"
    "reported.\n"
    "\n"
    "Engines\n"
    "\n"
    "The plan records no engine, so it does not say which software can\n"
    "express each rung.\n"
    "\n"
    "This description belongs to the plan with the design-plan hash\n"
    "sha256:2da5ae3822d1c013f5ba9d027f8deb56039c57774b7c8ba6e05e67343814fd43,\n"
    "whose formal text, written by preregistration_text(), gives the formula\n"
    "of every rung.\n"
)


# The description of the multisite trial of the guide 'Nested designs'.
SITE_TEXT = (
    "The plan in plain language\n"
    "\n"
    "This description is written from the plan alone, and it says nothing\n"
    "about the study that the plan does not record. The plan sets out a\n"
    "sequence of models, called rungs, that share the fixed effects and\n"
    "differ only in their random effects. Rung 0 has the most random effects,\n"
    "and each later rung is a little simpler. The plan is marked as not for\n"
    "preregistration, as every plan written by a 0.x release of mixedcheck\n"
    "is. The plan records that the outcome had not been read when the plan\n"
    "was made.\n"
    "\n"
    "Fixed effects\n"
    "\n"
    "The model is a linear mixed-effects model of the Gaussian family, which\n"
    "treats the outcome as normally distributed around its prediction. No\n"
    "family was given, so the plan uses the Gaussian family, the default. The\n"
    "outcome is 'post'. The model estimates an intercept and the effects of\n"
    "'arm' and 'pre'. The categorical predictor 'arm', with the levels\n"
    "'control' and 'tutoring', enters the model as one column that compares\n"
    "'tutoring' with its reference level 'control', by treatment (dummy)\n"
    "coding.\n"
    "\n"
    "Groups\n"
    "\n"
    "The observations are grouped by 'school' (8 groups). Observations in the\n"
    "same group may be more alike than observations in different groups, and\n"
    "random effects can allow for this. The fixed effects describe a typical\n"
    "group, one whose random effects are all zero.\n"
    "\n"
    "For 'school', 7 degrees of freedom remain between the groups: the number\n"
    "of groups less one for each independent combination of the fixed-effects\n"
    "columns, the intercept included, that does not vary within them.\n"
    "\n"
    "Random effects of rung 0\n"
    "\n"
    "The plan starts from the most complex random effects that the design\n"
    "implies: for each grouping, a random intercept and a random slope of\n"
    "each fixed effect whose variables all vary within its groups. A random\n"
    "intercept lets the average level of 'post' differ between the groups,\n"
    "and a random slope lets the effect of a predictor differ between them.\n"
    "Where a grouping has several random effects, the model also estimates\n"
    "the correlations between them, that is, whether groups that differ in\n"
    "one tend to differ in the others. Rung 0 keeps those that the design\n"
    "holds enough information to estimate:\n"
    "\n"
    "- For 'school': a random intercept and random slopes of 'arm' and 'pre',\n"
    "  and the correlations between them.\n"
    "\n"
    "Simpler models\n"
    "\n"
    "Each later rung is a simpler model that makes one change to the rung\n"
    "before it, in an order that the plan fixes before any model is fitted:\n"
    "\n"
    "- Rung 1: the model no longer estimates the correlations between the\n"
    "  random effects for 'school', and treats them as unrelated.\n"
    "- Rung 2: the random slope of 'pre' for 'school' is removed.\n"
    "\n"
    "Rung 2, the simplest model that the plan allows, is the protected rung.\n"
    "A focal estimand is a quantity that the study sets out to estimate. No\n"
    "rung removes these random effects:\n"
    "\n"
    "- The random intercept for 'school', because the declaration names these\n"
    "  groups as one of the study's units.\n"
    "- The random slope of 'arm' for 'school', because the declaration names\n"
    "  a focal estimand for 'arm', and 'arm' varies within these groups.\n"
    "\n"
    "A rule fixed in advance, 'localised_backoff' (version 1), chooses the\n"
    "rung for the confirmatory analysis. It starts at rung 0 and moves to the\n"
    "next rung when a fit does not converge. When a fit finds no variation\n"
    "between the groups in random effects that the plan does not protect, it\n"
    "moves to the next rung that removes them, and otherwise it keeps the\n"
    "rung. It never moves past the protected rung. How well the rule works is\n"
    "known only from simulations until its validation study has run. If even\n"
    "the protected rung cannot be estimated, no confirmatory model is\n"
    "reported.\n"
    "\n"
    "Engines\n"
    "\n"
    "The plan records no engine, so it does not say which software can\n"
    "express each rung.\n"
    "\n"
    "This description belongs to the plan with the design-plan hash\n"
    "sha256:4cf3ffb8f758d53af5714de2eee56c8241648f2567be414d035898c24b76d84a,\n"
    "whose formal text, written by preregistration_text(), gives the formula\n"
    "of every rung.\n"
)


# The description of the crossed fixture Z05N of the pathology zoo.
CROSSED_TEXT = (
    "The plan in plain language\n"
    "\n"
    "This description is written from the plan alone, and it says nothing\n"
    "about the study that the plan does not record. The plan sets out a\n"
    "sequence of models, called rungs, that share the fixed effects and\n"
    "differ only in their random effects. Rung 0 has the most random effects,\n"
    "and each later rung is a little simpler. The plan is marked as not for\n"
    "preregistration, as every plan written by a 0.x release of mixedcheck\n"
    "is. The plan records that the outcome had not been read when the plan\n"
    "was made.\n"
    "\n"
    "Fixed effects\n"
    "\n"
    "The model is a linear mixed-effects model of the Gaussian family, which\n"
    "treats the outcome as normally distributed around its prediction. No\n"
    "family was given, so the plan uses the Gaussian family, the default. The\n"
    "outcome is 'y'. The model estimates an intercept and the effect of\n"
    "'cond'. The categorical predictor 'cond', with the levels 'a' and 'b',\n"
    "enters the model as one column that compares 'b' with its reference\n"
    "level 'a', by treatment (dummy) coding.\n"
    "\n"
    "Groups\n"
    "\n"
    "The observations are grouped by 'subject' (16 groups) and 'item' (12\n"
    "groups). Observations in the same group may be more alike than\n"
    "observations in different groups, and random effects can allow for this.\n"
    "The fixed effects describe a typical group, one whose random effects are\n"
    "all zero.\n"
    "\n"
    "For 'subject', 15 degrees of freedom remain between the groups: the\n"
    "number of groups less one for each independent combination of the\n"
    "fixed-effects columns, the intercept included, that does not vary within\n"
    "them.\n"
    "\n"
    "For 'item', 11 degrees of freedom remain between the groups: the number\n"
    "of groups less one for each independent combination of the fixed-effects\n"
    "columns, the intercept included, that does not vary within them.\n"
    "\n"
    "Random effects of rung 0\n"
    "\n"
    "The plan starts from the most complex random effects that the design\n"
    "implies: for each grouping, a random intercept and a random slope of\n"
    "each fixed effect whose variables all vary within its groups. A random\n"
    "intercept lets the average level of 'y' differ between the groups, and a\n"
    "random slope lets the effect of a predictor differ between them. Where a\n"
    "grouping has several random effects, the model also estimates the\n"
    "correlations between them, that is, whether groups that differ in one\n"
    "tend to differ in the others. Rung 0 keeps those that the design holds\n"
    "enough information to estimate:\n"
    "\n"
    "- For 'subject': a random intercept and a random slope of 'cond', and\n"
    "  the correlation between them.\n"
    "- For 'item': a random intercept and a random slope of 'cond', and the\n"
    "  correlation between them.\n"
    "\n"
    "Simpler models\n"
    "\n"
    "Each later rung is a simpler model that makes one change to the rung\n"
    "before it, in an order that the plan fixes before any model is fitted:\n"
    "\n"
    "- Rung 1: the model no longer estimates the correlations between the\n"
    "  random effects for 'subject', and treats them as unrelated.\n"
    "- Rung 2: the model no longer estimates the correlations between the\n"
    "  random effects for 'item', and treats them as unrelated.\n"
    "- Rung 3: the random slope of 'cond' for 'subject' is removed.\n"
    "- Rung 4: the random slope of 'cond' for 'item' is removed.\n"
    "\n"
    "The declaration names no focal estimand for this model, so no random\n"
    "effect is protected and no rule chooses between the rungs. The rungs are\n"
    "simpler models to compare, and every rung keeps the random intercept of\n"
    "each grouping of rung 0.\n"
    "\n"
    "Engines\n"
    "\n"
    "The plan records no engine, so it does not say which software can\n"
    "express each rung.\n"
    "\n"
    "This description belongs to the plan with the design-plan hash\n"
    "sha256:894f4e460a28cdb7f2e0e4f649e456f2524fcf645c72f3567caef3ff8f7a29ff,\n"
    "whose formal text, written by preregistration_text(), gives the formula\n"
    "of every rung.\n"
)


# The description of a plan of one rung without a declaration, whose
# condition is constant within subjects.
ONE_RUNG_TEXT = (
    "The plan in plain language\n"
    "\n"
    "This description is written from the plan alone, and it says nothing\n"
    "about the study that the plan does not record. The plan sets out one\n"
    "model, called rung 0. The plan is marked as not for preregistration, as\n"
    "every plan written by a 0.x release of mixedcheck is. The plan records\n"
    "that the outcome had not been read when the plan was made.\n"
    "\n"
    "Fixed effects\n"
    "\n"
    "The model is a linear mixed-effects model of the Gaussian family, which\n"
    "treats the outcome as normally distributed around its prediction. No\n"
    "family was given, so the plan uses the Gaussian family, the default. The\n"
    "outcome is 'y'. The model estimates an intercept and the effect of\n"
    "'cond'. The categorical predictor 'cond', with the levels 'a' and 'b',\n"
    "enters the model as one column that compares 'b' with its reference\n"
    "level 'a', by treatment (dummy) coding.\n"
    "\n"
    "Groups\n"
    "\n"
    "The observations are grouped by 'subject' (10 groups). Observations in\n"
    "the same group may be more alike than observations in different groups,\n"
    "and random effects can allow for this. The fixed effects describe a\n"
    "typical group, one whose random effects are all zero.\n"
    "\n"
    "Random effects of rung 0\n"
    "\n"
    "The plan starts from the most complex random effects that the design\n"
    "implies: for each grouping, a random intercept and a random slope of\n"
    "each fixed effect whose variables all vary within its groups. A random\n"
    "intercept lets the average level of 'y' differ between the groups, and a\n"
    "random slope lets the effect of a predictor differ between them. Rung 0\n"
    "keeps those that the design holds enough information to estimate:\n"
    "\n"
    "- For 'subject': a random intercept.\n"
    "\n"
    "There is no random slope of 'cond' for 'subject', because the plan\n"
    "treats 'cond' as constant within these groups, so the data cannot show\n"
    "whether its effect differs between them.\n"
    "\n"
    "Simpler models\n"
    "\n"
    "The plan has no simpler model than rung 0.\n"
    "\n"
    "The plan was built without a declaration, so no random effect is\n"
    "protected.\n"
    "\n"
    "Engines\n"
    "\n"
    "The plan records no engine, so it does not say which software can\n"
    "express each rung.\n"
    "\n"
    "This description belongs to the plan with the design-plan hash\n"
    "sha256:84e5ea276a269cdcaf7f86d22d3c1704a64ac01b643cd9f934f11556bfa6da9d,\n"
    "whose formal text, written by preregistration_text(), gives the formula\n"
    "of every rung.\n"
)


def test_text_of_the_cluster_randomised_trial() -> None:
    plan = cluster_plan()
    assert plan["design_plan_hash"] == CLUSTER_HASH
    assert describe(plan) == CLUSTER_TEXT


def test_text_of_the_multisite_trial() -> None:
    plan = site_plan()
    assert plan["design_plan_hash"] == SITE_HASH
    assert describe(plan) == SITE_TEXT


def test_text_of_a_crossed_fixture() -> None:
    plan = zoo_plan("Z05N")
    assert plan["design_plan_hash"] == CROSSED_HASH
    assert describe(plan) == CROSSED_TEXT


def test_text_of_a_plan_of_one_rung() -> None:
    plan = design_plan(between_data(), FORMULA)
    assert plan["design_plan_hash"] == ONE_RUNG_HASH
    assert describe(plan) == ONE_RUNG_TEXT


def test_lines_and_blocks() -> None:
    for text in (CLUSTER_TEXT, describe(zoo_plan("Z07N")), describe(zoo_plan("Z14N"))):
        assert text.endswith(".\n")
        assert "\n\n\n" not in text
        for line in text.split("\n")[:-1]:
            assert len(line) <= 72
            assert line == line.strip() or line.startswith("  ")
    # A word longer than a line stands on a line of its own, an item of a
    # list continues after two spaces, and a line counts code points.
    assert wrap("a " + "b" * 80 + " c") == ["a", "b" * 80, "c"]
    lines = wrap(" ".join(["word"] * 30), "- ", "  ")
    assert lines[0].startswith("- word") and all(line.startswith("  word") for line in lines[1:])
    assert max(len(line) for line in lines) <= 72
    assert wrap("ü" * 69 + " ab") == ["ü" * 69 + " ab"]


def test_reads_what_validate_plan_accepts(tmp_path: Path) -> None:
    plan = unbound(site_plan())
    path = tmp_path / "plan.json"
    path.write_bytes(canonical_bytes(plan, "hashable"))
    assert describe_plan(str(path)) == SITE_TEXT
    edited = copy.deepcopy(plan)
    edited["design"]["rule"]["parameters"] = {"alpha": "0.05"}
    with pytest.raises(MixedcheckError) as raised:
        describe_plan(edited)
    assert raised.value.issues[0]["code"] == "E1321"


def test_phrases() -> None:
    # The terms that '||' splits from one term carry a level for each
    # variable, also in an interaction, so that they read apart.
    assert term_phrase([{"variable": "cond", "level": "b"}]) == "'cond' at level 'b'"
    assert term_phrase([{"variable": "cond", "level": 2}, {"variable": "freq"}]) == (
        "the interaction of 'cond' at level '2' and 'freq'"
    )
    assert term_phrase(
        [{"variable": "cond", "level": "b"}, {"variable": "task", "level": True}]
    ) == ("the interaction of 'cond' at level 'b' and 'task' at level 'true'")
    counts = [count_phrase(value) for value in (1, 12, {"below": 5}, {"suppressed": "dominance"})]
    assert counts == ["1 group", "12 groups", "fewer than 5 groups", "a withheld number of groups"]
    assert [words(n) for n in (1, 3, 9, 10, 12)] == ["one", "three", "nine", "10", "12"]


# The sentences of each family that open the paragraph on the fixed effects.
FAMILY_SENTENCES = {
    "gaussian": (
        "The model is a linear mixed-effects model of the Gaussian family, which treats the"
        " outcome as normally distributed around its prediction."
    ),
    "binomial": (
        "The model is a generalised linear mixed-effects model of the binomial family, which"
        " suits an outcome of events out of a number of trials or of two categories. With the"
        " logit link, its effects act on the log-odds of the event, the logarithm of the odds"
        " that it occurs, so a positive effect makes the event more likely."
    ),
    "poisson": (
        "The model is a generalised linear mixed-effects model of the Poisson family, which"
        " suits a count. With the log link, its effects act on the logarithm of the expected"
        " count, so a positive effect raises the expected count."
    ),
    "negative_binomial": (
        "The model is a generalised linear mixed-effects model of the negative binomial"
        " family, which suits a count. With the log link, its effects act on the logarithm of"
        " the expected count, so a positive effect raises the expected count."
    ),
    "beta": (
        "The model is a generalised linear mixed-effects model of the beta family, which suits"
        " a proportion between 0 and 1. With the logit link, its effects act on the log-odds of"
        " the expected proportion, so a positive effect raises the expected proportion."
    ),
    "gamma": (
        "The model is a generalised linear mixed-effects model of the gamma family, which"
        " suits a positive continuous outcome. With the inverse link, its effects act on the"
        " reciprocal of the expected outcome, so a positive effect lowers the expected"
        " outcome."
    ),
    "inverse_gaussian": (
        "The model is a generalised linear mixed-effects model of the inverse Gaussian family,"
        " which suits a positive continuous outcome. With the 1/mu^2 link, its effects act on"
        " the reciprocal of the square of the expected outcome, so a positive effect lowers"
        " the expected outcome."
    ),
    "cumulative": (
        "The model is a cumulative link mixed-effects model for an ordered outcome. With the"
        " logit link, its effects act on the log-odds of the outcome lying above each"
        " threshold between two adjacent categories, so a positive effect makes higher"
        " categories more likely."
    ),
}

# What a random intercept lets differ between the groups, for each family.
LEVELS = {
    "gaussian": "the average level of 'y'",
    "binomial": "the log-odds of the event",
    "poisson": "the logarithm of the expected count",
    "negative_binomial": "the logarithm of the expected count",
    "beta": "the log-odds of the expected proportion",
    "gamma": "the reciprocal of the expected outcome",
    "inverse_gaussian": "the reciprocal of the square of the expected outcome",
    "cumulative": "the log-odds of the outcome lying above each threshold",
}

COND = (
    "The categorical predictor 'cond', with the levels 'a' and 'b', enters the model as one"
    " column that compares 'b' with its reference level 'a', by treatment (dummy) coding."
)
INTERCEPT_AND_COND = "The model estimates an intercept and the effect of 'cond'."
BY_DEFAULT = "No family was given, so the plan uses the Gaussian family, the default."
FROM_DECLARATION = (
    "No family was given, so the plan takes it from the measurement that the declaration gives 'y'."
)
SUBJECT_GROUPS = (
    "The observations are grouped by 'subject' (12 groups). Observations in the same group"
    " may be more alike than observations in different groups, and random effects can allow"
    " for this."
)
TYPICAL_GROUP = "The fixed effects describe a typical group, one whose random effects are all zero."
NOT_GAUSSIAN = (
    "For this family, the effects in a typical group can differ from the average effects over"
    " all groups."
)
RUNG_0 = (
    "The plan starts from the most complex random effects that the design implies: for each"
    " grouping, a random intercept and a random slope of each fixed effect whose variables"
    " all vary within its groups."
)
CORRELATIONS = (
    "Where a grouping has several random effects, the model also estimates the correlations"
    " between them, that is, whether groups that differ in one tend to differ in the others."
)
IDENTIFIED = "Rung 0 keeps those that the design holds enough information to estimate:"
NOT_RULED_OUT = (
    "For this family, the check of the design can show that it holds too little information"
    " to estimate a random effect, but not that it holds enough, so rung 0 keeps those that"
    " the check does not rule out:"
)

# For each case, the family, how the plan is built and the sentences that
# follow those of the family.
FAMILY_CASES: dict[str, tuple[str, Callable[[], Any], str]] = {
    "gaussian_by_default": (
        "gaussian",
        lambda: design_plan(layout(), FORMULA),
        BY_DEFAULT + " The outcome is 'y'. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "binomial_with_an_event_level": (
        "binomial",
        lambda: design_plan(
            layout(),
            FORMULA,
            outcome_declaration(measurement="binary", event_level=1),
            family="binomial",
        ),
        "The outcome is 'y', with '1' counted as the event. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "binomial_with_trials": (
        "binomial",
        lambda: design_plan(
            layout(), FORMULA, outcome_declaration(measurement="binomial", trials="n")
        ),
        FROM_DECLARATION
        + " The outcome is 'y', a number of events out of the trials in 'n'. "
        + INTERCEPT_AND_COND
        + " "
        + COND,
    ),
    "poisson_from_the_declaration": (
        "poisson",
        lambda: design_plan(
            layout(),
            FORMULA,
            outcome_declaration(measurement="count", exposure_column="days", exposure_scale="raw"),
        ),
        FROM_DECLARATION
        + " The outcome is 'y'. "
        + INTERCEPT_AND_COND
        + " "
        + COND
        + " It also adds the natural logarithm of 'days' to the logarithm of the expected count"
        " as an offset, with a coefficient fixed at 1.",
    ),
    "negative_binomial": (
        "negative_binomial",
        lambda: design_plan(layout(), FORMULA, family="negative_binomial"),
        "The outcome is 'y'. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "beta": (
        "beta",
        lambda: design_plan(layout(), FORMULA, family="beta"),
        "The outcome is 'y'. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "gamma": (
        "gamma",
        lambda: design_plan(layout(), FORMULA, family="gamma"),
        "The outcome is 'y'. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "inverse_gaussian": (
        "inverse_gaussian",
        lambda: design_plan(layout(), FORMULA, family="inverse_gaussian"),
        "The outcome is 'y'. " + INTERCEPT_AND_COND + " " + COND,
    ),
    "cumulative": (
        "cumulative",
        lambda: design_plan(layout(), FORMULA, family="cumulative"),
        "The outcome is 'y'. The model estimates a threshold between each pair of adjacent"
        " categories of the outcome and the effect of 'cond'. " + COND,
    ),
}


@pytest.mark.parametrize("case", sorted(FAMILY_CASES))
def test_sentences_of_each_family(case: str) -> None:
    family, build, sentences = FAMILY_CASES[case]
    plan = build()
    assert plan["design"]["family"]["name"] == family
    text = describe(plan)
    assert block(text, "The model is") == FAMILY_SENTENCES[family] + " " + sentences
    typical = TYPICAL_GROUP if family == "gaussian" else TYPICAL_GROUP + " " + NOT_GAUSSIAN
    assert block(text, "The observations") == SUBJECT_GROUPS + " " + typical
    keeps = IDENTIFIED if family == "gaussian" else NOT_RULED_OUT
    assert block(text, "The plan starts") == (
        RUNG_0
        + " A random intercept lets "
        + LEVELS[family]
        + " differ between the groups, and a random slope lets the effect of a predictor differ"
        " between them. " + CORRELATIONS + " " + keeps
    )


def test_degrees_of_freedom_of_a_cumulative_model() -> None:
    def paragraph(family: str) -> str:
        return block(describe(design_plan(layout(), FORMULA, family=family)), "For 'subject'")

    assert paragraph("gaussian") == (
        "For 'subject', 11 degrees of freedom remain between the groups: the number of groups"
        " less one for each independent combination of the fixed-effects columns, the intercept"
        " included, that does not vary within them."
    )
    assert paragraph("cumulative") == (
        "For 'subject', 11 degrees of freedom remain between the groups: the number of groups"
        " less one for each independent combination of the fixed-effects columns, the thresholds"
        " counted as one, that does not vary within them."
    )


def test_outcome_and_fixed_effects() -> None:
    def fixed(formula: str, **arguments: Any) -> str:
        return block(describe(design_plan(layout(), formula, **arguments)), "The model is")

    opening = FAMILY_SENTENCES["gaussian"] + " " + BY_DEFAULT + " "
    assert fixed("~ cond + (1 | subject)") == (
        opening + "The formula names no outcome. " + INTERCEPT_AND_COND + " " + COND
    )
    assert fixed("log(n) ~ cond + (1 | subject)") == (
        opening + "The outcome is the natural logarithm of 'n'. " + INTERCEPT_AND_COND + " " + COND
    )
    assert fixed("y ~ 1 + (1 | subject)") == (
        opening + "The outcome is 'y'. The model estimates an intercept and no other fixed effect."
    )
    assert fixed("y ~ 0 + (1 | subject)") == (
        opening + "The outcome is 'y'. The model has no fixed effects."
    )
    assert fixed("y ~ 1 + (1 | subject)", family="cumulative") == (
        FAMILY_SENTENCES["cumulative"] + " The outcome is 'y'. The model estimates a threshold"
        " between each pair of adjacent categories of the outcome and no other fixed effect."
    )
    assert fixed("y ~ cond + offset(days) + offset(log(n)) + (1 | subject)") == (
        opening
        + "The outcome is 'y'. "
        + INTERCEPT_AND_COND
        + " "
        + COND
        + " It also adds 'days' and the natural logarithm of 'n' to its prediction as offsets,"
        " each with a coefficient fixed at 1."
    )
    # A logged offset comes after the others, whatever the order of the formula.
    assert fixed("y ~ cond + offset(log(n)) + offset(days) + (1 | subject)") == (
        opening
        + "The outcome is 'y'. "
        + INTERCEPT_AND_COND
        + " "
        + COND
        + " It also adds 'days' and the natural logarithm of 'n' to its prediction as offsets,"
        " each with a coefficient fixed at 1."
    )
    assert fixed(FORMULA, weights="w") == (
        opening
        + "The outcome is 'y'. "
        + INTERCEPT_AND_COND
        + " "
        + COND
        + " Each observation is weighted by 'w'."
    )
    assert block(describe(zoo_plan("Z14N")), "The model is").startswith(
        opening + "The outcome is 'y'. The model estimates an intercept and the effects of 'A',"
        " 'B' and the interaction of 'A' and 'B'. The categorical predictor 'A'"
    )
    # The sentence on a random intercept names the outcome as the formula
    # writes it.
    for formula, outcome in (
        ("~ cond + (1 | subject)", "the outcome"),
        ("log(n) ~ cond + (1 | subject)", "the natural logarithm of 'n'"),
    ):
        text = describe(design_plan(layout(), formula))
        assert "A random intercept lets the average level of " + outcome + " differ" in block(
            text, "The plan starts"
        )
    # Without fixed effects, no typical group is described.
    text = describe(design_plan(layout(), "y ~ 0 + (1 | subject)"))
    assert block(text, "The observations") == SUBJECT_GROUPS


def test_coding_of_categorical_predictors() -> None:
    def fixed(plan: Any) -> str:
        return block(describe(plan), "The model is")

    sum_coding = {"cond": {"contrast": "sum"}}
    assert fixed(design_plan(layout(), FORMULA, coding=sum_coding)).endswith(
        INTERCEPT_AND_COND + " The categorical predictor 'cond', with the levels 'a' and 'b',"
        " enters the model as one column that compares 'b' with the average of its two levels,"
        " by sum (effect) coding, the reference level 'a' taking -1."
    )
    assert fixed(zoo_plan("Z07N", coding=sum_coding)).endswith(
        "The model estimates an intercept and the effects of 'cond'. The categorical predictor"
        " 'cond', with the levels 'A', 'B' and 'C', enters the model as two columns that"
        " compare each of its levels other than 'A' with the average of all its levels, by sum"
        " (effect) coding, the reference level taking -1 in every column."
    )
    simple = design_plan(layout(), FORMULA, coding={"cond": {"contrast": "simple"}})
    assert fixed(simple).endswith(
        "enters the model as one column that compares 'b' with its reference level 'a', by"
        " simple coding."
    )
    assert fixed(zoo_plan("Z07N")).endswith(
        "enters the model as two columns that compare each of its other levels with its"
        " reference level 'A', by treatment (dummy) coding."
    )
    # The predictors follow the order of the fixed terms.
    assert fixed(zoo_plan("Z08N")).endswith(
        "The model estimates an intercept and the effects of 'arm' and 'school'. The"
        " categorical predictor 'arm', with the levels 'control' and 'tutoring', enters the"
        " model as one column that compares 'tutoring' with its reference level 'control', by"
        " treatment (dummy) coding. The categorical predictor 'school', with the levels 'S1',"
        " 'S2', 'S3' and 'S4', enters the model as three columns that compare each of its other"
        " levels with its reference level 'S1', by treatment (dummy) coding."
    )


def test_a_model_without_an_intercept() -> None:
    formula = "y ~ 0 + days + cond:days + (1 | subject)"
    text = describe(design_plan(layout(), formula))
    assert block(text, "The model is").endswith(
        "The outcome is 'y'. The model has no intercept and estimates the effects of 'days' and"
        " the interaction of 'days' and 'cond'. The categorical predictor 'cond', with the levels"
        " 'a' and 'b', enters the model as one column of treatment (dummy) coding with the"
        " reference level 'a'."
    )
    assert block(text, "For 'subject'") == (
        "For 'subject', 12 degrees of freedom remain between the groups: the number of groups"
        " less one for each independent combination of the fixed-effects columns that does not"
        " vary within them."
    )
    summed = design_plan(layout(), formula, coding={"cond": {"contrast": "sum"}})
    assert block(describe(summed), "The model is").endswith(
        "enters the model as one column of sum (effect) coding with the reference level 'a'."
    )


T1_OPENING = (
    "This description is written from the plan alone, and it says nothing about the study"
    " that the plan does not record. The plan sets out a sequence of models, called rungs,"
    " that share the fixed effects and differ only in their random effects. Rung 0 has the"
    " most random effects, and each later rung is a little simpler. The plan is marked as"
    " not for preregistration, as every plan written by a 0.x release of mixedcheck is."
    " The plan records that the outcome had been read on its own or by group (tier T1)"
    " when the plan was made, so its choices may reflect the outcome."
)

T2_OPENING = (
    "This description is written from the plan alone, and it says nothing about the study"
    " that the plan does not record. The plan sets out a sequence of models, called rungs,"
    " that share the fixed effects and differ only in their random effects. Rung 0 has the"
    " most random effects, and each later rung is a little simpler. The plan is marked as"
    " not for preregistration, as every plan written by a 0.x release of mixedcheck is."
    " The plan records that the outcome had been related to the predictors (tier T2) when"
    " the plan was made, so its choices may reflect the outcome."
)

COUNTS_BLOCKS = [
    (
        "The observations are grouped by 'subject' (fewer than 10 groups) and 'item' (a"
        " withheld number of groups). The privacy filter withholds the numbers of groups"
        " marked as withheld. Observations in the same group may be more alike than"
        " observations in different groups, and random effects can allow for this. The fixed"
        " effects describe a typical group, one whose random effects are all zero."
    ),
    (
        "For 'item', 1 degree of freedom remains between the groups: the number of groups"
        " less one for each independent combination of the fixed-effects columns, the intercept"
        " included, that does not vary within them."
    ),
]

NESTED_GROUPS = (
    "The observations are grouped by 'subject' (12 groups), the combinations of 'subject'"
    " and 'item' ('subject:item', 96 groups) and the combinations of 'subject', 'item' and"
    " 'rep' ('subject:item:rep', 192 groups). Each combination of 'subject' and 'item'"
    " belongs to one group of 'subject'. Each combination of 'subject', 'item' and 'rep'"
    " belongs to one group of 'subject' and one combination of 'subject' and 'item'."
    " Observations in the same group may be more alike than observations in different"
    " groups, and random effects can allow for this. The fixed effects describe a typical"
    " group, one whose random effects are all zero."
)

CROSSED_GROUPS = (
    "The observations are grouped by 'subject' (12 groups), 'item' (12 groups) and the"
    " combinations of 'subject' and 'item' ('subject:item', 144 groups). Each combination"
    " of 'subject' and 'item' belongs to one group of 'subject' and one group of 'item'."
    " Observations in the same group may be more alike than observations in different"
    " groups, and random effects can allow for this. The fixed effects describe a typical"
    " group, one whose random effects are all zero."
)

SUBJECT_REP_GROUPS = (
    "The observations are grouped by 'subject' (12 groups) and the combinations of"
    " 'subject' and 'rep' ('subject:rep', 24 groups). Each combination of 'subject' and"
    " 'rep' belongs to one group of 'subject'. Observations in the same group may be more"
    " alike than observations in different groups, and random effects can allow for this."
    " The fixed effects describe a typical group, one whose random effects are all zero."
)

COMBINATION_GROUPS = (
    "The observations are grouped by the combinations of 'subject' and 'item'"
    " ('subject:item', 96 groups). Observations in the same group may be more alike than"
    " observations in different groups, and random effects can allow for this. The fixed"
    " effects describe a typical group, one whose random effects are all zero."
)

NESTED_LEFT_OUT = (
    "Rung 0 leaves out the random slope of 'cond' for the combinations of 'subject' and"
    " 'item' and any random effect for the combinations of 'subject', 'item' and 'rep',"
    " because the design cannot tell them apart from the other parts of the model: the"
    " fixed effects, the random effects kept before and the residual variation."
)

CROSSED_LEFT_OUT = (
    "Rung 0 leaves out any random effect for the combinations of 'subject' and 'item',"
    " because the design cannot tell it apart from the other parts of the model: the"
    " fixed effects, the random effects kept before and the residual variation."
)

SLOPE_LEFT_OUT = (
    "Rung 0 leaves out the random slope of 'cond' for 'subject', because the design cannot"
    " tell it apart from the other parts of the model: the fixed effects, the random effects"
    " kept before and the residual variation."
)

CLASS_CONSTANT = (
    "There are no random slopes of 'arm' and 'school' for 'class', because the plan"
    " treats them as constant within these groups, so the data cannot show whether their"
    " effects differ between them."
)

INTERACTION_CONSTANT = (
    "There is no random slope of 'A' for 'subject', because the plan treats 'A' as"
    " constant within these groups, so the data cannot show whether its effect differs"
    " between them. There is no random slope of the interaction of 'A' and 'B' for"
    " 'subject', because the plan gives a random slope only to a term whose variables all"
    " vary within the groups."
)

ITEM_CONSTANT = (
    "There is no random slope of 'freq' for 'item', because the plan treats 'freq' as"
    " constant within these groups, so the data cannot show whether its effect differs"
    " between them. There is no random slope of the interaction of 'cond' and 'freq' for"
    " 'item', because the plan gives a random slope only to a term whose variables all"
    " vary within the groups."
)

COMPLEX_STEPS = (
    "- Rung 1: the random slope of 'cond' for 'subject' takes a simpler form, a random"
    " intercept for each level of 'cond' within each group. The effect of 'cond' can still"
    " differ between the groups, but a group that lies above the average at one level of"
    " 'cond' can no longer tend to lie below it at another. - Rung 2: the random slope of"
    " 'cond' for 'item' takes a simpler form, a random intercept for each level of 'cond'"
    " within each group. The effect of 'cond' can still differ between the groups, but a"
    " group that lies above the average at one level of 'cond' can no longer tend to lie"
    " below it at another. - Rung 3: the random intercepts for the levels of 'cond' within"
    " the groups of 'subject' are removed. - Rung 4: the random intercepts for the levels"
    " of 'cond' within the groups of 'item' are removed."
)

LEVEL_STEPS = (
    "- Rung 1: the random slope of 'block' for 'subject' takes a simpler form, a random"
    " intercept for each level of 'block' within each group. The effect of 'block' can"
    " still differ between the groups, but a group that lies above the average at one"
    " level of 'block' can no longer tend to lie below it at another. - Rung 2: the model"
    " no longer estimates the correlations between the random effects for 'subject', and"
    " treats them as unrelated. - Rung 3: the random slope of the interaction of 'block'"
    " at level 'y' and 'freq' for 'subject' and the random slope of the interaction of"
    " 'block' at level 'z' and 'freq' for 'subject' are removed. - Rung 4: the random"
    " slope of 'freq' for 'subject' is removed. - Rung 5: the random intercepts for the"
    " levels of 'block' within the groups of 'subject' are removed."
)

COMPLEX_PROTECTED = [
    (
        "- Rung 1: the random slope of 'block' for 'subject' takes a simpler form, a random"
        " intercept for each level of 'block' within each group. The effect of 'block' can"
        " still differ between the groups, but a group that lies above the average at one"
        " level of 'block' can no longer tend to lie below it at another. - Rung 2: the random"
        " slope of 'block' for 'item' takes a simpler form, a random intercept for each level"
        " of 'block' within each group. The effect of 'block' can still differ between the"
        " groups, but a group that lies above the average at one level of 'block' can no"
        " longer tend to lie below it at another."
    ),
    (
        "Rung 2, the simplest model that the plan allows, is the protected rung. A focal"
        " estimand is a quantity that the study sets out to estimate. No rung removes these"
        " random effects:"
    ),
    (
        "- The random intercept for 'subject', because the declaration names these groups as"
        " one of the study's units. - The random intercept for 'item', because the declaration"
        " names these groups as one of the study's units. - The random slope of 'block' for"
        " 'subject', which rung 1 and the later rungs hold as random intercepts for the levels"
        " of 'block' within each group, because the declaration names a focal estimand for"
        " 'block', and 'block' varies within these groups. - The random slope of 'block' for"
        " 'item', which rung 2 and the later rungs hold as random intercepts for the levels of"
        " 'block' within each group, because the declaration names a focal estimand for"
        " 'block', and 'block' varies within these groups."
    ),
]

FOCAL_PROTECTED = [
    (
        "Rung 4, the simplest model that the plan allows, is the protected rung. A focal"
        " estimand is a quantity that the study sets out to estimate. No rung removes these"
        " random effects:"
    ),
    (
        "- The random intercept for 'subject', because the declaration names these groups as"
        " one of the study's units. - The random intercept for 'item', because the declaration"
        " names these groups as one of the study's units. - The random slope of the"
        " interaction of 'cond' and 'freq' for 'subject', because the declaration names a"
        " focal estimand for this interaction, and all of its variables vary within these"
        " groups. - The random slope of 'cond' for 'item', because the declaration names as a"
        " focal estimand an interaction of 'cond' with one or more variables that do not vary"
        " within these groups."
    ),
]

ONE_RUNG_PROTECTED = [
    "Simpler models",
    "The plan has no simpler model than rung 0.",
    (
        "Rung 0, the simplest model that the plan allows, is the protected rung. No rung"
        " removes this random effect:"
    ),
    (
        "- The random intercept for 'class', because the declaration names these groups as"
        " the units of a randomised assignment."
    ),
    (
        "The confirmatory analysis uses rung 0. If it cannot be estimated, no confirmatory"
        " model is reported."
    ),
]

LRT_RULE = (
    "A rule fixed in advance, 'protected_lrt' (version 1 with alpha 0.2), chooses the"
    " rung for the confirmatory analysis. It starts at rung 0 and moves to the next rung"
    " for as long as the likelihood-ratio test of a rung against the next is not"
    " significant at the level alpha. It never moves past the protected rung. How well the"
    " rule works is known only from simulations until its validation study has run. If"
    " even the protected rung cannot be estimated, no confirmatory model is reported."
)

NO_REDUCTION_RULE = (
    "A rule fixed in advance, 'no_reduction' (version 1), chooses the rung for the"
    " confirmatory analysis. It keeps rung 0. How well the rule works is known only from"
    " simulations until its validation study has run. If even the protected rung cannot be"
    " estimated, no confirmatory model is reported."
)

DECLARED_EXPLORATORY = (
    "The declaration names no focal estimand for this model, so no random effect is protected"
    " and no rule chooses between the rungs. The rungs are simpler models to compare, and every"
    " rung keeps the random intercept of each grouping of rung 0."
)

UNDECLARED_EXPLORATORY = (
    "The plan was built without a declaration, so no random effect is protected and no"
    " rule chooses between the rungs. The rungs are simpler models to compare, and every"
    " rung keeps the random intercept of each grouping of rung 0."
)


def test_counts_of_groups() -> None:
    # The counts of the ceiling lie outside the design-plan hash. A df
    # budget below the minimum count gives no paragraph on the degrees of
    # freedom.
    plan = zoo_plan("Z05N")
    plan["ceiling"]["factors"][0]["levels"] = {"below": 10}
    plan["ceiling"]["factors"][0]["df_budget"] = {"below": 10}
    plan["ceiling"]["factors"][1]["levels"] = {"suppressed": "dominance"}
    plan["ceiling"]["factors"][1]["df_budget"] = 1
    text = describe(plan)
    assert block(text, "The observations") == COUNTS_BLOCKS[0]
    assert [b for b in blocks(text) if b.startswith("For ")] == [COUNTS_BLOCKS[1]]


def test_access_to_the_outcome() -> None:
    for tier, opening in (("T1", T1_OPENING), ("T2", T2_OPENING)):
        plan = design_plan(layout(), FORMULA, outcome_access=tier)
        assert blocks(describe(plan))[1] == opening


def test_groupings() -> None:
    def groups(formula: str) -> str:
        return block(describe(design_plan(crossed_data(), formula)), "The observations")

    # The text states only what follows from the grouping variables, never
    # that one grouping is nested in another or crossed with it.
    assert groups("rt ~ cond + (1 | subject:item)") == COMBINATION_GROUPS
    assert groups("rt ~ cond + (1 | subject) + (1 | subject:rep)") == SUBJECT_REP_GROUPS
    assert groups("rt ~ cond + (1 | subject/item/rep)") == NESTED_GROUPS
    assert block(describe(zoo_plan("Z07")), "The observations") == CROSSED_GROUPS


def test_random_effects_of_rung_0() -> None:
    nested = describe(design_plan(crossed_data(), "rt ~ cond + (1 | subject/item/rep)"))
    assert block(nested, "Rung 0 leaves out") == NESTED_LEFT_OUT
    # A factor whose intercept rung 0 lacks has no sentence on constant terms.
    crossed = describe(zoo_plan("Z07"))
    assert block(crossed, "Rung 0 leaves out") == CROSSED_LEFT_OUT
    assert not [b for b in blocks(crossed) if b.startswith("There ")]
    pairs = describe(design_plan(pair_data(), FORMULA))
    assert block(pairs, "Rung 0 leaves out") == SLOPE_LEFT_OUT
    assert block(describe(zoo_plan("Z08N")), "There are no") == CLASS_CONSTANT
    assert block(describe(zoo_plan("Z14N")), "There is no") == INTERACTION_CONSTANT
    assert block(describe(focal_interaction_plan()), "There is no") == ITEM_CONSTANT
    # A grouping with two random effects has one correlation, and one with
    # more has several.
    text = describe(design_plan(crossed_data(), "rt ~ cond + (1 | subject) + (1 | subject:rep)"))
    assert block(text, "- For") == (
        "- For 'subject': a random intercept and a random slope of 'cond', and the correlation"
        " between them. - For the combinations of 'subject' and 'rep': a random intercept and a"
        " random slope of 'cond', and the correlation between them."
    )


def test_steps_of_the_ladder() -> None:
    assert block(describe(zoo_plan("Z07N")), "- Rung 1") == COMPLEX_STEPS
    # The terms that decorrelate splits by level name their levels.
    by_level = describe(design_plan(crossed_data(), "rt ~ block * freq + (1 | subject)"))
    assert block(by_level, "- Rung 1") == LEVEL_STEPS
    assert block(by_level, "The plan was built") == UNDECLARED_EXPLORATORY
    assert block(describe(zoo_plan("Z07")), "The declaration names") == DECLARED_EXPLORATORY


def test_protected_slope_held_as_random_intercepts() -> None:
    # complex_intercepts replaces each protected slope of 'block' by the
    # random intercepts of its levels, which no later rung removes.
    plan = design_plan(
        crossed_data(),
        "rt ~ block + (1 | subject) + (1 | item)",
        crossed_declaration(focal="block"),
    )
    found = blocks(describe(plan))
    start = found.index("Simpler models") + 2
    assert found[start : start + 3] == COMPLEX_PROTECTED


def test_reasons_for_protected_slopes() -> None:
    found = blocks(describe(focal_interaction_plan()))
    start = found.index(FOCAL_PROTECTED[0])
    assert found[start : start + 2] == FOCAL_PROTECTED


def test_a_protected_plan_of_one_rung() -> None:
    found = blocks(describe(zoo_plan("Z08N")))
    start = found.index("Simpler models")
    assert found[start : start + 5] == ONE_RUNG_PROTECTED


def test_rules() -> None:
    # localised_backoff is the rule of the full texts above.
    for rule, sentences in (("protected_lrt", LRT_RULE), ("no_reduction", NO_REDUCTION_RULE)):
        plan = design_plan(site_trial(), SITE_FORMULA, site_design(), rule=rule)
        assert block(describe(plan), "A rule fixed in advance") == sentences


def test_the_terminal_state_cluster_robust_cr2() -> None:
    # Only the R package accepts cluster_robust_cr2 in a plan (E7307), so the
    # Python package neither builds a plan with it nor describes one from R.
    # r/tests/testthat/test-plan-describe.R checks the sentences on it.
    with pytest.raises(MixedcheckError) as raised:
        design_plan(
            cluster_trial(), CLUSTER_FORMULA, cluster_design(), terminal="cluster_robust_cr2"
        )
    assert raised.value.issues[0]["code"] == "E7307"
    plan = unbound(cluster_plan())
    plan["language"] = "R"
    plan["design"]["terminal"]["state"] = "cluster_robust_cr2"
    plan["design_plan_hash"] = canonical_hash(plan["design"], "hashable")
    with pytest.raises(MixedcheckError) as raised:
        describe_plan(plan)
    assert [(issue["code"], issue["pointer"]) for issue in raised.value.issues] == [
        ("E7307", "/design/terminal/state")
    ]


ENGINES_OPENING = (
    "An engine is the software that fits the models, and it can express a rung when it can"
    " fit that model as the plan writes it."
)
ENGINES_CLOSING = "Whether the data can estimate a model is known only when it is fitted."
AVAILABLE = {"availability": {"value": "available"}, "encoding": "y ~ 1 + (1 | g)"}
UNAVAILABLE = {
    "availability": {"value": "not_available", "reason": "not_expressible", "detail": "lme4"}
}


def test_engines_and_the_rungs_they_express() -> None:
    plan = unbound(site_plan())
    plan = with_r_binding(plan, "lme4", "2.1-0", function="lmer")
    plan = with_r_binding(
        plan, "lme4", "2.1-0", function="lmer", rungs=[AVAILABLE, UNAVAILABLE, AVAILABLE]
    )
    plan = with_r_binding(plan, "lme4", "2.1-0", function="lmer", rungs=[UNAVAILABLE] * 3)
    plan = with_r_binding(
        plan,
        "brms",
        "2.22.0",
        function="brm",
        family_call='gaussian(link = "identity")',
        priors="engine_defaults",
        optimisers=[{"name": "NUTS", "settings": {}}],
    )
    assert validate_plan(plan) is plan
    assert block(describe_plan(plan), "An engine") == (
        ENGINES_OPENING
        + " lme4 2.1-0 (R) can express every rung. lme4 2.1-0 (R) can express rungs 0 and 2,"
        " but not rung 1. lme4 2.1-0 (R) cannot express any rung. brms 2.22.0 (R) can express"
        " every rung. brms fits models by Bayesian estimation, which needs prior distributions"
        " for the parameters. The plan records none, so brms would use its default priors. "
        + ENGINES_CLOSING
    )


def test_a_binding_without_a_function() -> None:
    # This package writes a binding for statsmodels, which has no function
    # for the binomial family, and the R package one for lme4, which has
    # none for the beta family.
    binomial = design_plan(
        layout(),
        FORMULA,
        outcome_declaration(measurement="binary", event_level=1),
        family="binomial",
    )
    binding = binomial["bindings"][0]["binding"]
    assert binding["engine"]["name"] == "statsmodels" and "function" not in binding
    assert block(describe_plan(binomial), "An engine") == (
        ENGINES_OPENING
        + " statsmodels 0.15.0 (Python) has no function for the binomial family, so it cannot"
        " express any rung. " + ENGINES_CLOSING
    )
    beta = unbound(design_plan(layout(), FORMULA, family="beta"))
    beta = with_r_binding(beta, "lme4", "2.1-0", rungs=[UNAVAILABLE] * len(beta["design"]["rungs"]))
    assert block(describe_plan(beta), "An engine") == (
        ENGINES_OPENING
        + " lme4 2.1-0 (R) has no function for the beta family, so it cannot express any rung. "
        + ENGINES_CLOSING
    )
