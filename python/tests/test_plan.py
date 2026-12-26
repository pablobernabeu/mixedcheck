"""design_plan(), validate_plan(), preregistration_text() and audit() bound to
a plan (docs/spec/documents.md, Plan, version 0.1, and Access log)."""

from __future__ import annotations

import copy
from typing import Any

import pandas as pd
import pytest
from audit_helpers import AUDIT_KEY
from plan_helpers import (
    crossed_data,
    crossed_declaration,
    site_plan,
    with_brms_binding,
    with_r_binding,
)

import mixedcheck
from mixedcheck import (
    MixedcheckError,
    _plan,
    audit,
    canonical_hash,
    declaration,
    declare_assignment,
    declare_estimand,
    declare_observation,
    declare_unit,
    declare_variable,
    design_plan,
    pathology_zoo,
    preregistration_text,
    validate_plan,
    validate_results,
)


@pytest.fixture(autouse=True)
def time_zero(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("MIXEDCHECK_TIME", "0")


def issue(*args: Any, **kwargs: Any) -> dict[str, Any]:
    with pytest.raises(MixedcheckError) as raised:
        design_plan(*args, **kwargs)
    return raised.value.issues[0]


FORMULA = "rt ~ cond + freq + (1 | subject) + (1 | item)"


def names(ir: dict[str, Any]) -> list[str]:
    return [t["name"] for t in ir["random"]]


def test_protected_plan() -> None:
    plan = design_plan(crossed_data(), FORMULA, crossed_declaration())
    assert validate_plan(plan) is plan
    assert plan["created"] == "1970-01-01T00:00:00Z"
    assert plan["design"]["ladder"] == "protected"
    assert plan["rule_evidence"] == "simulated_conditions_only"
    assert plan["for_preregistration"] is False
    assert plan["design_plan_hash"] == canonical_hash(plan["design"], "hashable")
    assert plan["design"]["declaration_hash"] == canonical_hash(crossed_declaration(), "hashable")
    assert names(plan["ceiling"]["ir"]) == ["1 + cond + freq | subject", "1 + cond | item"]
    steps = [r["step"]["kind"] for r in plan["design"]["rungs"][1:]]
    assert steps == ["decorrelate", "decorrelate", "drop_terms"]
    assert names(plan["design"]["rungs"][-1]["ir"]) == [
        "1 | subject",
        "0 + cond | subject",
        "1 | item",
        "0 + cond | item",
    ]
    reasons = [c["reason"] for c in plan["design"]["protected"]]
    assert reasons == ["replication_unit", "replication_unit", "focal_slope", "focal_slope"]
    assert len(plan["verdicts"]) == len(plan["design"]["rungs"])


def test_rungs_and_exploratory_ladder() -> None:
    plan = design_plan(crossed_data(), FORMULA, crossed_declaration())
    for rung in plan["design"]["rungs"]:
        assert rung["ir"]["predictors"]["cond"]["frozen"] is True
        assert "sample_columns" not in rung["ir"]
    dropped = design_plan(
        crossed_data(), "rt ~ cond + (1 | subject) + (1 | item)", crossed_declaration(False)
    )
    assert dropped["design"]["ladder"] == "exploratory"
    assert "protected" not in dropped["design"]
    assert "rule_evidence" not in dropped
    assert names(dropped["design"]["rungs"][-1]["ir"]) == ["1 | subject", "1 | item"]


def test_outcome_never_read() -> None:
    data = crossed_data()
    blind = design_plan(data, FORMULA, crossed_declaration())
    data["rt"] = [k * 1.5 for k in range(len(data))]
    seen = design_plan(data, FORMULA, crossed_declaration())
    assert seen["design_plan_hash"] == blind["design_plan_hash"]
    assert seen["ceiling"] == blind["ceiling"]


def test_complex_intercepts() -> None:
    plan = design_plan(crossed_data(), "rt ~ block + (1 | subject)")
    assert plan["design"]["rungs"][1]["step"]["kind"] == "complex_intercepts"
    assert names(plan["design"]["rungs"][1]["ir"]) == ["1 | subject", "1 | subject:block"]


def test_rung_zero_leaves_out_what_is_not_identified() -> None:
    data = pd.DataFrame(
        [{"cond": c, "subject": f"s{k:02d}", "y": None} for k in range(1, 21) for c in "ab"]
    )
    data["y"] = data["y"].astype(float)
    plan = design_plan(data, "y ~ cond + (1 | subject)")
    assert plan["ceiling"]["excluded"] == [{"factor": "subject", "term": "0 + cond | subject"}]
    assert names(plan["design"]["rungs"][0]["ir"]) == ["1 | subject"]


def test_counts_follow_privacy_filter() -> None:
    fixture = pathology_zoo("Z05N")
    plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    subject = plan["ceiling"]["factors"][0]
    assert subject["levels"] == 16
    assert subject["terms"][0]["informative_groups"] == {"suppressed": "secondary"}


def test_refusals() -> None:
    data = crossed_data()
    assert issue(data, "rt ~ cond")["code"] == "E7315"
    bad = copy.deepcopy(crossed_declaration())
    bad["estimands"][0]["term"] = "freq"
    assert issue(data, "rt ~ cond + (1 | subject)", bad)["code"] == "E7314"
    draft = copy.deepcopy(crossed_declaration())
    draft["provenance"] = {"inferred": ["/units/0"]}
    assert issue(data, "rt ~ cond + (1 | subject)", draft)["code"] == "E2032"
    found = issue(data, FORMULA, crossed_declaration(), terminal="cluster_robust_cr2")
    assert found["code"] == "E7307"
    with pytest.raises(ValueError, match="'rule'"):
        design_plan(data, "rt ~ cond + (1 | subject)", rule="aic")
    fixture = pathology_zoo("Z08")
    assert issue(fixture["data"], fixture["formula"], fixture["declaration"])["code"] == "E7316"
    fixture = pathology_zoo("Z21")
    found = issue(fixture["data"], fixture["formula"], fixture["declaration"])
    assert found["code"] == "E7311"
    assert "'1' of 'school'" in found["message"]


def test_rules_and_outcome_access() -> None:
    fixture = pathology_zoo("Z30N")
    plan = design_plan(
        fixture["data"],
        fixture["formula"],
        fixture["declaration"],
        rule="protected_lrt",
        outcome_access="T1",
    )
    assert plan["design"]["rule"] == {
        "id": "protected_lrt",
        "parameters": {"alpha": "0.2"},
        "version": 1,
    }
    assert plan["outcome_access"] == "T1"


def test_family_of_a_plan() -> None:
    plan = design_plan(crossed_data(), FORMULA, crossed_declaration())
    default = {"name": "gaussian", "link": "identity", "source": "default"}
    assert plan["design"]["family"] == default
    # The declared measurement of the response implies the family.
    fixture = pathology_zoo("Z24N")
    declared = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    assert declared["design"]["family"] == {
        "name": "binomial",
        "link": "logit",
        "source": "declaration",
    }
    ordinal = copy.deepcopy(crossed_declaration())
    ordinal["variables"]["rt"]["measurement"] = "ordinal"
    found = design_plan(crossed_data(), FORMULA, ordinal)["design"]["family"]
    assert found == {"name": "cumulative", "link": "logit", "source": "declaration"}
    # The argument comes first, and a family given as the default one still
    # changes the design-plan hash, since its source differs.
    given = design_plan(crossed_data(), FORMULA, crossed_declaration(), family="gaussian")
    assert given["design"]["family"]["source"] == "argument"
    assert given["design_plan_hash"] != plan["design_plan_hash"]
    poisson = design_plan(
        fixture["data"], fixture["formula"], fixture["declaration"], family="poisson"
    )
    assert poisson["design"]["family"] == {"name": "poisson", "link": "log", "source": "argument"}
    for name, link in [
        ("negative_binomial", "log"),
        ("beta", "logit"),
        ("gamma", "inverse"),
        ("inverse_gaussian", "1/mu^2"),
    ]:
        found = design_plan(crossed_data(), FORMULA, family=name)["design"]["family"]
        assert found == {"name": name, "link": link, "source": "argument"}


def test_statsmodels_binding(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(_plan, "statsmodels_version", lambda: "0.15.0")
    fixture = pathology_zoo("Z30")
    plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    entry = plan["bindings"][0]
    assert entry["hash"] == canonical_hash(entry["binding"], "hashable")
    assert entry["binding"]["engine"] == {"name": "statsmodels", "version": "0.15.0"}
    assert entry["binding"]["function"] == "MixedLM"
    first = entry["binding"]["rungs"][0]
    assert first["encoding"] == (
        '{"engine":"statsmodels.MixedLM","fixed":["(Intercept)","arm[treatment]"],'
        '"groups":["site"],"offsets":[],"re":["(Intercept)","arm[treatment]"],'
        '"response":"y","use_sparse":false,"vc":[]}'
    )
    # Crossed correlated slopes cannot be expressed.
    crossed = design_plan(crossed_data(), FORMULA, crossed_declaration())
    rungs = crossed["bindings"][0]["binding"]["rungs"]
    assert rungs[0]["availability"] == {
        "value": "not_available",
        "reason": "not_expressible",
        "detail": "statsmodels",
    }
    assert rungs[-1]["availability"] == {"value": "available"}
    # The encoding names the transform of a response written with log().
    logged = design_plan(crossed_data(), "log(rt) ~ cond + freq + (1 | subject) + (1 | item)")
    last = logged["bindings"][0]["binding"]["rungs"][-1]
    assert '"response":"rt","response_transform":"log",' in last["encoding"]
    assert '"response_transform"' not in rungs[-1]["encoding"]
    # MixedLM fits the Gaussian family alone.
    for family in ("binomial", "poisson"):
        other = design_plan(
            fixture["data"], fixture["formula"], fixture["declaration"], family=family
        )
        binding = other["bindings"][0]["binding"]
        assert "function" not in binding
        assert [r["availability"] for r in binding["rungs"]] == [
            {"value": "not_available", "reason": "not_expressible", "detail": "statsmodels"}
        ] * len(other["design"]["rungs"])
    # Nor can it take a response with trials or an event level, even when the
    # family is given as gaussian.
    data = pd.DataFrame(
        [
            {"subject": f"s{s:02d}", "cond": "a" if (s + t) % 2 else "b", "n": 10.0}
            for s in range(1, 13)
            for t in range(4)
        ]
    )
    data["y"] = float("nan")
    for entry in (
        {"measurement": "binomial", "trials": "n"},
        {"measurement": "binary", "event_level": 1},
    ):
        declared = declaration(
            units=[declare_unit("subject", ["subject"], role="participant")],
            variables={"y": declare_variable("outcome", **entry)},
        )
        gaussian = design_plan(data, "y ~ cond + (1 | subject)", declared, family="gaussian")
        binding = gaussian["bindings"][0]["binding"]
        assert binding["function"] == "MixedLM"
        assert [r["availability"] for r in binding["rungs"]] == [
            {"value": "not_available", "reason": "not_expressible", "detail": "statsmodels"}
        ] * len(gaussian["design"]["rungs"])
    monkeypatch.setattr(_plan, "statsmodels_version", lambda: None)
    assert (
        design_plan(fixture["data"], fixture["formula"], fixture["declaration"])["bindings"] == []
    )


def codes(plan: Any) -> list[str]:
    try:
        validate_plan(plan)
    except MixedcheckError as err:
        return [i["code"] + " " + i.get("pointer", "") for i in err.issues]
    return []


def test_validator_rules() -> None:
    fixture = pathology_zoo("Z30")
    plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    edited = copy.deepcopy(plan)
    edited["design"]["rule"]["parameters"] = {"alpha": "0.05"}
    assert codes(edited) == ["E1321 /design_plan_hash"]
    edited = copy.deepcopy(plan)
    edited["verdicts"] = edited["verdicts"][:1]
    assert codes(edited) == ["E7303 /verdicts"]
    edited = copy.deepcopy(plan)
    edited["verdicts"][0]["value"] = "not_identified"
    assert codes(edited) == ["E7304 /verdicts/0"]
    edited = copy.deepcopy(plan)
    edited["ceiling"]["factors"].append(edited["ceiling"]["factors"][0])
    # A repeated factor also gives E7318, since the ceiling must list the
    # factors of its IR once each.
    assert codes(edited) == ["E7318 /ceiling/factors", "E7308 /ceiling/factors/1/factor"]
    edited = copy.deepcopy(plan)
    edited["ceiling"]["ir"]["fixed"]["terms"][1]["name"] = "arms"
    assert codes(edited) == ["E6101 /ceiling/ir/fixed/terms/1/name"]
    edited = copy.deepcopy(plan)
    edited["plan_version"] = "0.2.0"
    assert codes(edited) == ["E1441 /plan_version"]


def test_preregistration_text() -> None:
    fixture = pathology_zoo("Z30")
    plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    text = preregistration_text(plan)
    assert plan["design_plan_hash"] in text
    assert (
        "Rung 1, decorrelating '1 + arm | site': y ~ 1 + arm + (1 | site) + (0 + arm | site)"
        " (identified)." in text
    )
    assert "is not for preregistration" in text
    assert text.endswith("\n")
    lines = text.splitlines()
    declared = lines.index("Declaration hash: " + plan["design"]["declaration_hash"])
    assert lines[declared + 1 : declared + 3] == [
        "Family: gaussian, with the link identity, the default when no family is given.",
        "Coding of 'arm': treatment contrasts against the reference level 'control', one"
        " numeric column for each other level in every formula below.",
    ]
    fixture = pathology_zoo("Z24N")
    declared_family = preregistration_text(
        design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    )
    assert (
        "Family: binomial, with the link logit, which the declared measurement of the response"
        " implies.\n" in declared_family
    )
    # A factor of three levels with the caller's contrast, and a family given
    # as an argument.
    fixture = pathology_zoo("Z07N")
    plan = design_plan(
        fixture["data"],
        fixture["formula"],
        fixture["declaration"],
        family="poisson",
        coding={"cond": {"contrast": "sum"}},
    )
    lines = preregistration_text(plan).splitlines()
    assert "Family: poisson, with the link log." in lines
    assert (
        "Coding of 'cond': sum contrasts against the reference level 'A', one numeric column for"
        " each other level in every formula below." in lines
    )


def test_preregistration_text_states_the_weights() -> None:
    # No formula of the text writes the weights, so a line of their own follows
    # the family, before the coding of each predictor.
    data = crossed_data()
    data["w"] = 1 + data["freq"] / 10
    plan = design_plan(data, FORMULA, crossed_declaration(), weights="w")
    lines = preregistration_text(plan).splitlines()
    family = lines.index(
        "Family: gaussian, with the link identity, the default when no family is given."
    )
    assert lines[family + 1 : family + 3] == [
        "Weights: each observation is weighted by 'w', which no formula below writes.",
        "Coding of 'cond': treatment contrasts against the reference level 'a', one numeric"
        " column for each other level in every formula below.",
    ]
    assert sum(line.startswith("Weights:") for line in lines) == 1
    # A plan without weights has no such line, and its rungs have the same
    # formulas.
    unweighted = preregistration_text(design_plan(data, FORMULA, crossed_declaration()))
    assert "Weights:" not in unweighted
    rungs = [line for line in lines if line.startswith("Rung ")]
    assert rungs == [line for line in unweighted.splitlines() if line.startswith("Rung ")]


def test_preregistration_text_of_bindings(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(_plan, "statsmodels_version", lambda: "0.15.0")
    plan = with_brms_binding(site_plan())
    lines = preregistration_text(plan).splitlines()
    hashes = [entry["hash"] for entry in plan["bindings"]]
    assert lines[-3:] == [
        "",
        "statsmodels 0.15.0 (Python), MixedLM: " + hashes[0],
        'brms 2.22.0 (R), brm with the family gaussian(link = "identity"), with the default'
        " priors of brms: " + hashes[1],
    ]
    fixture = pathology_zoo("Z30")
    other = design_plan(
        fixture["data"], fixture["formula"], fixture["declaration"], family="poisson"
    )
    assert preregistration_text(other).splitlines()[-1] == (
        "statsmodels 0.15.0 (Python): " + other["bindings"][0]["hash"]
    )
    # The bindings that the R package writes for a Poisson plan, which a plan
    # from R carries and this package validates and states in the same words.
    poisson_call = 'poisson(link = "log")'
    plan = with_r_binding(other, "lme4", "2.1-0", function="glmer", family_call=poisson_call)
    plan = with_r_binding(
        plan,
        "brms",
        "2.22.0",
        function="brm",
        family_call=poisson_call,
        priors="engine_defaults",
        optimisers=[{"name": "NUTS", "settings": {}}],
    )
    assert validate_plan(plan) is plan
    hashes = [entry["hash"] for entry in plan["bindings"]]
    assert preregistration_text(plan).splitlines()[-3:] == [
        "statsmodels 0.15.0 (Python): " + hashes[0],
        "lme4 2.1-0 (R), glmer with the family " + poisson_call + ": " + hashes[1],
        "brms 2.22.0 (R), brm with the family "
        + poisson_call
        + ", with the default priors of brms: "
        + hashes[2],
    ]
    # Each member of a binding is stated when it is present: a function
    # without a family argument, as glmer.nb has, and default priors without
    # a function.
    plan = with_r_binding(other, "lme4", "2.1-0", function="glmer.nb")
    plan = with_r_binding(plan, "brms", "2.22.0", priors="engine_defaults")
    hashes = [entry["hash"] for entry in plan["bindings"]]
    assert preregistration_text(plan).splitlines()[-2:] == [
        "lme4 2.1-0 (R), glmer.nb: " + hashes[1],
        "brms 2.22.0 (R), with the default priors of brms: " + hashes[2],
    ]


def test_audit_bound_to_plan() -> None:
    fixture = pathology_zoo("Z30")
    plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
    results = audit(
        fixture["data"],
        "y ~ arm + (1 + arm || site)",
        fixture["declaration"],
        plan=plan,
        outcome_access="T1",
        reason="planned",
        key=AUDIT_KEY,
    )
    log = results.document["access_log"]
    assert log["plan"] == {"design_plan_hash": plan["design_plan_hash"], "outcome_access": "T0"}
    assert log["entries"][1]["mode"] == "planned"
    validate_results(results)
    with pytest.raises(MixedcheckError) as raised:
        audit(
            fixture["data"],
            "y ~ arm + (1 | site)",
            fixture["declaration"],
            plan=plan,
            key=AUDIT_KEY,
        )
    assert raised.value.issues[0]["message"] == (
        "The run does not belong to the plan: its IR hash differs from the one the plan records."
    )
    with pytest.raises(MixedcheckError) as raised:
        audit(fixture["data"], fixture["formula"], plan=plan, key=AUDIT_KEY)
    assert raised.value.issues[0]["code"] == "E7310"


def test_exports() -> None:
    for name in (
        "design_plan",
        "validate_plan",
        "preregistration_text",
        "describe_plan",
        "plot_plan",
        "draft_design",
    ):
        assert name in mixedcheck.__all__


def school_data() -> pd.DataFrame:
    """Pupils in classes with labels unique across schools, classes
    randomised."""
    rows = []
    for school in range(1, 7):
        for c in range(1, 5):
            label = f"c{(school - 1) * 4 + c:02d}"
            for pupil in range(1, 7):
                rows.append(
                    {
                        "pupil": f"{label}-p{pupil}",
                        "class": label,
                        "school": f"s{school}",
                        "arm": "control" if int(label[1:]) % 2 == 0 else "tutoring",
                        "y": float("nan"),
                    }
                )
    return pd.DataFrame(rows)


def school_declaration() -> Any:
    return declaration(
        units=[
            declare_unit("school", ["school"], role="cluster"),
            declare_unit("class", ["class"], nested_in="school", id_scope="global", role="cluster"),
            declare_unit(
                "pupil", ["pupil"], nested_in="class", id_scope="global", role="participant"
            ),
        ],
        observation=declare_observation(key=["pupil"], unit="pupil"),
        assignment=[
            declare_assignment(
                "arm", "class", randomised=True, level="between_unit", blocks=["school"]
            )
        ],
        variables={
            "y": declare_variable("outcome", measurement="continuous"),
            "arm": declare_variable("assigned"),
        },
        estimands=[declare_estimand("itt", "arm", kind="total_effect")],
        features=["cluster_randomised"],
    )


def test_unit_written_with_slash() -> None:
    plan = design_plan(school_data(), "y ~ arm + (1 | school/class)", school_declaration())
    protected = [c["factor"] + " " + c["reason"] for c in plan["design"]["protected"]]
    # The arm varies within schools, so its slope by school is protected too.
    assert protected == [
        "school replication_unit",
        "school:class randomisation_unit",
        "school focal_slope",
    ]
    assert names(plan["design"]["rungs"][-1]["ir"]) == [
        "1 | school",
        "0 + arm | school",
        "1 | school:class",
    ]


def test_focal_slopes_only_by_declared_units() -> None:
    plan = design_plan(
        crossed_data(), "rt ~ cond + (1 | subject:item) + (1 | subject)", crossed_declaration()
    )
    assert "subject:item" not in [c["factor"] for c in plan["design"]["protected"]]


def test_caller_coding_keeps_frozen_factors() -> None:
    from mixedcheck._plan_text import ir_formula

    coding = {"cond": {"contrast": "simple"}}
    plan = design_plan(crossed_data(), FORMULA, crossed_declaration(), coding=coding)
    formula = ir_formula(plan["design"]["rungs"][1]["ir"])
    results = audit(
        crossed_data(), formula, crossed_declaration(), plan=plan, coding=coding, key=AUDIT_KEY
    )
    assert results.document["access_log"]["plan"]["design_plan_hash"] == plan["design_plan_hash"]


def test_nothing_identified() -> None:
    data = pd.DataFrame(
        [
            {"subject": f"s{s:02d}", "item": f"i{i}", "cond": "a" if (s * 4 + i) % 2 else "b"}
            for s in range(1, 9)
            for i in range(1, 5)
        ]
    )
    data["y"] = float("nan")
    assert issue(data, "y ~ cond + (1 | item:subject)")["code"] == "E7317"


def test_caller_centring_replaces_plan_centring() -> None:
    data = crossed_data()
    plan = design_plan(data, "rt ~ freq + (1 | subject)", coding={"freq": {"centring": "mean"}})
    with pytest.raises(MixedcheckError) as raised:
        audit(
            data,
            "rt ~ freq + (1 | subject)",
            plan=plan,
            coding={"freq": {"centring": "none"}},
            key=AUDIT_KEY,
        )
    assert raised.value.issues[0]["code"] == "E7310"


def test_a_fixed_part_whose_contrasts_would_leave_columns_out() -> None:
    data = crossed_data()
    for fixed, missing, variable, term in (
        ("0 + cond", "the intercept", "cond", "cond"),
        ("block/cond", "the term 'cond'", "block", "block:cond"),
        ("block:cond", "the term 'cond'", "block", "block:cond"),
        ("cond + cond:freq", "the term 'freq'", "cond", "cond:freq"),
    ):
        found = issue(data, f"rt ~ {fixed} + (1 | subject)")
        assert found["code"] == "E7320", fixed
        assert f"without {missing} in the fixed part" in found["message"], fixed
        assert f"the contrasts of '{variable}' in the term '{term}'" in found["message"], fixed
    # Predictors that the caller froze have their contrasts already, as in the
    # model without the main effect of cond against which it is tested.
    frozen = {"contrast": "simple", "frozen": True}
    plan = design_plan(
        data,
        "rt ~ block + block:cond + (1 | subject)",
        coding={"block": frozen, "cond": frozen},
    )
    assert [c["name"] for c in plan["design"]["rungs"][0]["ir"]["fixed"]["columns"]] == [
        "(Intercept)",
        "block[y]",
        "block[z]",
        "block[y]:cond[b]",
        "block[z]:cond[b]",
    ]
    # These formulas keep every dimension under contrasts.
    for fixed in ("block * cond", "cond * freq", "freq + freq:cond", "0 + freq + freq:cond"):
        design_plan(data, f"rt ~ {fixed} + (1 | subject)")


def test_only_the_focal_estimands_of_the_outcome_protect_slopes() -> None:
    data = crossed_data()
    data["acc"] = float("nan")

    def two_outcomes(*estimands: Any) -> Any:
        return declaration(
            units=[
                declare_unit("subject", ["subject"], role="participant"),
                declare_unit("item", ["item"], role="item"),
            ],
            observation=declare_observation(key=["subject", "item", "rep"]),
            variables={
                "rt": declare_variable("outcome", measurement="continuous"),
                "acc": declare_variable("outcome", measurement="binary"),
                "cond": declare_variable("assigned"),
            },
            estimands=list(estimands),
        )

    rt = declare_estimand("speed", "cond", kind="total_effect", outcome="rt")
    acc = declare_estimand("accuracy", "block", kind="total_effect", outcome="acc")
    formula = "rt ~ cond + block + (1 | subject)"
    both = design_plan(data, formula, two_outcomes(rt, acc))
    alone = design_plan(data, formula, two_outcomes(rt))
    assert both["design"]["protected"] == alone["design"]["protected"]
    assert len(both["design"]["rungs"]) == len(alone["design"]["rungs"])
    # An estimand of the other outcome need not be a term of the formula.
    design_plan(data, "rt ~ cond + (1 | subject)", two_outcomes(rt, acc))
    # Without an estimand of the outcome, the ladder is exploratory, and a
    # warning says so.
    with pytest.warns(UserWarning, match="No focal estimand .* concerns the outcome 'rt'"):
        plan = design_plan(data, formula, two_outcomes(acc))
    assert plan["design"]["ladder"] == "exploratory"
    assert "protected" not in plan["design"]
    assert "Without a focal estimand for this model, " in preregistration_text(plan)


def test_a_variable_that_only_a_random_slope_holds_does_not_enter_the_plan() -> None:
    data = crossed_data()
    data["order"] = pd.Series(range(len(data)), dtype="Int64").mask(data["subject"] == "s01")
    plain = design_plan(data, "rt ~ freq + (1 | subject)")["design_plan_hash"]
    for slope in ("cond", "order", "freq:block"):
        plan = design_plan(data, f"rt ~ freq + (1 + {slope} | subject)")
        assert plan["design_plan_hash"] == plain, slope
    coded = design_plan(
        data, "rt ~ freq + (1 + cond | subject)", coding={"cond": {"contrast": "sum"}}
    )
    assert coded["design_plan_hash"] == plain
    # The formula is still checked as written.
    assert issue(data, "rt ~ freq + (1 + ordr | subject)")["code"] == "E6051"


def test_log_accepts_an_outcome_without_values_whatever_its_type() -> None:
    data = crossed_data()
    formula = "log(rt) ~ cond + (1 | subject)"
    numeric = design_plan(data, formula)["design_plan_hash"]
    data["rt"] = None
    assert design_plan(data, formula)["design_plan_hash"] == numeric
    data["rt"] = pd.Series([None] * len(data), dtype="string")
    assert design_plan(data, formula)["design_plan_hash"] == numeric
    # A predictor or an offset without values stays an error, as does text.
    data["none"] = None
    assert issue(data, "rt ~ cond + offset(log(none)) + (1 | subject)")["code"] == "E6052"
    data.loc[0, "rt"] = "fast"
    assert issue(data, formula)["code"] == "E6052"


def test_a_protected_slope_refused_for_levels_without_rows_names_them() -> None:
    declared = crossed_declaration()
    types = {"item": "string", "subject": "string", "rep": "number", "cond": "string"}
    types.update({"freq": "number", "block": "string", "rt": "number"})
    fields: list[dict[str, Any]] = [{"name": n, "type": t} for n, t in types.items()]
    fields[3]["categories"] = ["a", "b", "filler"]
    declared["table"] = {"fields": fields}
    for contrast in ("treatment", "sum", "simple"):
        coding = {"cond": {"contrast": contrast}}
        found = issue(crossed_data(), "rt ~ cond + (1 | subject)", declared, coding=coding)
        assert found["code"] == "E7311"
        assert "because the category 'filler' of 'cond' has no rows: drop it." in found["message"]
    # A combination without rows, under a declaration of the interaction.
    data = crossed_data()
    data = data[~((data["cond"] == "b") & (data["block"] == "y"))]
    declared = crossed_declaration()
    declared["estimands"][0]["term"] = "cond:block"
    for contrast in ("treatment", "sum"):
        coding = {"cond": {"contrast": contrast}}
        found = issue(data, "rt ~ cond * block + (1 | subject)", declared, coding=coding)
        assert found["code"] == "E7311"
        assert (
            "because no row combines 'b' of 'cond' with 'y' of 'block': recode the combinations"
            " of levels that have rows as one factor."
        ) in found["message"]
    # Rows that the table has, but the design sample has not.
    data = crossed_data()
    data["freq"] = data["freq"].astype("Float64").mask(data["cond"] == "b")
    found = issue(data, "rt ~ block + cond + freq + (1 | subject)", crossed_declaration())
    assert found["code"] == "E7322"
    assert "0 in every row of the design sample" in found["message"]
    data = crossed_data()
    data.loc[data["rep"] == 1, "cond"] = "c"
    data["freq"] = data["freq"].astype("Float64").mask(data["cond"] == "c")
    found = issue(data, "rt ~ cond + freq + (1 | subject)", crossed_declaration())
    assert found["code"] == "E7311"
    assert (
        "because every row of the category 'c' of 'cond' lacks a value of 'freq'."
        in found["message"]
    )
    data = crossed_data()
    data["freq"] = (
        data["freq"].astype("Float64").mask((data["cond"] == "b") & (data["block"] == "y"))
    )
    found = issue(data, "rt ~ freq + cond * block + (1 | subject)", declared)
    assert found["code"] == "E7311"
    assert (
        "because every row that combines 'b' of 'cond' with 'y' of 'block' lacks a value of"
        " 'freq'." in found["message"]
    )


def test_a_declared_level_decides_for_a_unit_written_with_a_slash() -> None:
    classes = [f"s{s}c{c}" for s in range(1, 7) for c in range(1, 5)]
    data = pd.DataFrame(
        [{"school": c[:2], "class": c, "pupil": p} for c in classes for p in range(8)]
    )
    data["arm"] = ["new" if classes.index(c) % 2 else "usual" for c in data["class"]]
    # Miscoded rows, more than the parameter agreement allows.
    data.loc[[0, 1, 80, 81], "arm"] = "new"
    data.loc[[8, 9], "arm"] = "usual"
    data["score"] = float("nan")
    declared = declaration(
        units=[
            declare_unit("school", ["school"]),
            declare_unit("class", ["class"], nested_in="school", id_scope="global"),
        ],
        variables={
            "score": declare_variable("outcome", measurement="continuous"),
            "arm": declare_variable("assigned"),
        },
        assignment=[declare_assignment("arm", "class", randomised=True, level="between_unit")],
    )
    for random in ("(1 | school) + (1 | class)", "(1 | school/class)"):
        with pytest.warns(UserWarning, match="'between_unit', but it varies within the members"):
            plan = design_plan(data, f"score ~ arm + {random}", declared)
        assert [len(t["columns"]) for t in plan["ceiling"]["ir"]["random"]] == [2, 1], random


def test_the_mixedlm_encoding_leaves_out_columns_that_depend_on_others() -> None:
    data = crossed_data()
    data["freq2"] = 2 * data["freq"]
    with pytest.warns(UserWarning, match="Columns left out: 'freq2'"):
        plan = design_plan(data, "rt ~ freq + freq2 + (1 | subject)")
    rung = plan["design"]["rungs"][0]["ir"]
    assert [c["name"] for c in rung["fixed"]["columns"]] == ["(Intercept)", "freq", "freq2"]
    encoding = _plan.statsmodels_encoding(rung, ["freq2"])
    assert encoding is not None and '"fixed":["(Intercept)","freq"]' in encoding
    for binding in plan["bindings"]:
        for bound in binding["binding"]["rungs"]:
            assert '"freq2"' not in bound.get("encoding", "")


def text_lines(plan: Any, start: str) -> list[str]:
    """The lines of the preregistration text of a plan that begin with a text."""
    return [line for line in preregistration_text(plan).split("\n") if line.startswith(start)]


def words(plan: Any) -> str:
    """The description of a plan, unwrapped."""
    return mixedcheck.describe_plan(plan).replace("\n", " ")


def test_the_texts_name_the_centring_and_the_sample_columns() -> None:
    data = crossed_data()
    vocab = [float(sorted(set(data["subject"])).index(s) + 1) for s in data["subject"]]
    data["vocab"] = pd.Series([None, None, *vocab[2:]], dtype=object)
    formula = "rt ~ freq + (1 + freq | subject)"
    plain = design_plan(data, formula)
    assert text_lines(plain, "Centring") + text_lines(plain, "Sample") == []
    centred = design_plan(
        data,
        formula,
        sample_columns=["vocab"],
        coding={"freq": {"centring": "mean"}},
    )
    assert text_lines(centred, "Centring") == [
        "Centring of 'freq': at its mean over the design sample, rounded to 6 significant"
        " digits, in every formula below."
    ]
    assert text_lines(centred, "Sample") == [
        "Sample: every rung leaves out the rows with a missing value in 'vocab', which rung 0"
        " does not read."
    ]
    text = words(centred)
    assert (
        "The numeric predictor 'freq' is centred at its mean over the design sample, rounded to 6"
        " significant digits, so that 0 stands for that value."
    ) in text
    assert (
        "Every model of the plan leaves out the observations with a missing value in 'vocab',"
        " which rung 0 does not use."
    ) in text
    fixed = design_plan(data, formula, coding={"freq": {"centring": "value", "value": "2.5"}})
    assert text_lines(fixed, "Centring") == ["Centring of 'freq': at 2.5, in every formula below."]


def test_the_preregistration_text_names_the_trials_and_the_event_level() -> None:
    data = crossed_data()
    data["hits"] = 1.0
    data["tries"] = 10.0
    data["ans"] = ["yes" if i % 2 == 0 else "no" for i in range(len(data))]

    def response(formula: str, **members: Any) -> list[str]:
        name = formula.split(" ")[0]
        declared = declaration(
            units=[declare_unit("subject", ["subject"])],
            variables={name: declare_variable("outcome", **members)},
        )
        return text_lines(design_plan(data, formula, declared), "Response")

    assert response("hits ~ cond + (1 | subject)", measurement="binomial", trials="tries") == [
        "Response: 'hits' counts the events out of the trials in 'tries', which no formula below"
        " writes."
    ]
    for level in ("yes", "no"):
        assert response("ans ~ cond + (1 | subject)", measurement="binary", event_level=level) == [
            f"Response: '{level}' is the modelled event of 'ans', which no formula below writes."
        ]
    assert response("tries ~ cond + (1 | subject)", measurement="continuous") == []


def test_a_ladder_of_one_rung_has_no_other_to_select_or_report() -> None:
    rows = [
        (f"p{i:02d}", "old" if i % 2 == 0 else "young", trial)
        for i in range(1, 21)
        for trial in range(1, 10)
    ]
    data = pd.DataFrame(rows, columns=["id", "grp", "trial"])
    data["rt"] = None
    declared = declaration(
        units=[declare_unit("id", ["id"], role="participant")],
        observation=declare_observation(key=["id", "trial"]),
        features=["observational"],
        variables={"rt": declare_variable("outcome", measurement="continuous")},
        estimands=[declare_estimand("age", "grp", kind="association")],
    )
    plan = design_plan(data, "rt ~ grp + (1 | id)", declared)
    assert len(plan["design"]["rungs"]) == 1
    text = preregistration_text(plan)
    assert (
        "The ladder has one rung, so the confirmatory model is rung 0 and the stopping rule"
        " localised_backoff, version 1, has no other to select."
    ) in text
    assert "sensitivity analyses" not in text


def test_a_step_to_complex_intercepts_names_the_factor() -> None:
    rows = [
        (f"w{who:02d}", accent, float((rep * 7 + who * 3) % 11))
        for who in range(1, 19)
        for accent in "abcd"
        for rep in range(1, 7)
    ]
    data = pd.DataFrame(rows, columns=["who", "accent", "dur"])
    data["rt"] = None
    line = text_lines(design_plan(data, "rt ~ accent + dur + (1 | who)"), "Rung 1")[0]
    assert (
        "replacing the slope of 'accent' in '1 + accent + dur | who' by complex random intercepts,"
        " which restrict the correlations between the levels of 'accent' to be non-negative"
    ) in line


def test_a_slope_lost_beside_another_random_term_names_its_factor() -> None:
    rows = [(f"s{s:02d}", cond, rep) for s in range(1, 17) for cond in "abc" for rep in range(1, 7)]
    data = pd.DataFrame(rows, columns=["subject", "cond", "rep"])
    data["rt"] = None

    def declared(estimands: Any = None) -> Any:
        return declaration(
            units=[declare_unit("subject", ["subject"], role="participant")],
            observation=declare_observation(key=["subject", "cond", "rep"]),
            variables={
                "rt": declare_variable("outcome", measurement="continuous"),
                "cond": declare_variable("assigned"),
            },
            estimands=estimands,
        )

    formula = "rt ~ cond + (1 | subject) + (1 | subject:cond)"
    found = issue(
        data, formula, declared([declare_estimand("effect", "cond", kind="total_effect")])
    )
    assert found["code"] == "E7311"
    assert (
        "the design identifies it only without the random effects of 'subject:cond'"
        in found["message"]
    )
    # Without a focal estimand, the description states the budget of the finer
    # groups, 48 - 3, and that 'cond' is compared within the subjects.
    text = words(design_plan(data, formula, declared()))
    assert "45 degrees of freedom remain between the groups" in text
    assert (
        "The effect of 'cond', which does not vary within these groups but varies within those"
        " of 'subject', has fewer degrees of freedom than these."
    ) in text
    assert "because this design cannot determine every parameter" in text


def test_a_run_bound_to_a_plan_has_the_family_of_the_plan() -> None:
    data = crossed_data()
    data["acc"] = [float(i % 5 not in (1, 4)) for i in range(len(data))]
    plan = design_plan(data, "acc ~ cond + (1 | subject)", family="binomial")
    rung = text_lines(plan, "Rung 0")[0].removeprefix("Rung 0: ").rsplit(" (", 1)[0]
    bound = audit(data, rung, plan=plan, key=AUDIT_KEY)
    assert bound.document["inputs"]["model"]["family_class"] == "bernoulli"
    with pytest.raises(MixedcheckError) as raised:
        audit(data, rung, family="poisson", plan=plan, key=AUDIT_KEY)
    assert raised.value.issues[0]["code"] == "E7310"
    assert "its family differs" in raised.value.issues[0]["message"]


def test_fixed_effects_columns_that_the_engines_leave_out_are_named() -> None:
    data = school_data()
    data["region"] = ["north" if s in ("s1", "s2") else "south" for s in data["school"]]
    data["place"] = "the " + data["region"]
    with pytest.warns(UserWarning) as warned:
        plan = design_plan(data, "y ~ region + place + (1 | school)")
    assert [str(w.message) for w in warned] == [
        "The engines fit every rung without the columns of the fixed part that are 0 in every row"
        " of the design sample or depend on earlier columns, and the coefficients of any columns"
        " on which they depend include their effects. Columns left out: 'place[the south]'."
    ]
    assert len(plan["design"]["rungs"][0]["ir"]["fixed"]["columns"]) == 3
    # A focal term that the others determine, whatever the order of the formula.
    for fixed in ("class + arm", "arm + class"):
        formula = f"y ~ {fixed} + (1 | school) + (1 | class)"
        found = issue(data, formula, school_declaration())
        assert found["code"] == "E7322"
        assert (
            "cannot separate the focal term 'arm' from the other fixed effects" in found["message"]
        )
    # A factor of which the others determine one column.
    data = crossed_data()
    data["type"] = data["cond"].where((data["cond"] != "b") | (data["rep"] != 1), "c")
    declared = crossed_declaration()
    declared["estimands"][0]["term"] = "type"
    with pytest.warns(UserWarning) as warned:
        design_plan(data, "rt ~ type + cond + (1 | subject)", declared)
    assert str(warned[-1].message).endswith(
        "depend on the other fixed effects: 'type'. Columns left out: 'cond[b]'."
    )
    # An arm that loses every row to a missing covariate gives a column of 0,
    # which no other effect determines.
    schools = school_data()
    schools["arm"] = [
        ("control", "mentoring", "tutoring")[int(label[1:]) % 3] for label in schools["class"]
    ]
    schools["base"] = pd.array(
        [None if arm == "tutoring" else row % 7 for row, arm in enumerate(schools["arm"])],
        dtype="Int64",
    )
    with pytest.warns(UserWarning) as warned:
        design_plan(schools, "y ~ arm + base + (1 | class)", school_declaration())
    assert str(warned[-1].message).endswith(
        "that are 0 in every row or depend on the other fixed effects: 'arm'."
        " Columns left out: 'arm[tutoring]'."
    )
    # The main effects of an incomplete factorial are not refused.
    data = data[~((data["cond"] == "b") & (data["block"] == "y"))]
    with pytest.warns(UserWarning) as warned:
        design_plan(data, "rt ~ cond * block + (1 | subject)", crossed_declaration())
    assert str(warned[-1].message).endswith("effects. Columns left out: 'cond[b]:block[y]'.")


def test_the_budget_of_classes_with_unique_labels_is_not_that_of_an_effect_within_schools() -> None:
    # Twelve schools, whose number the privacy filter shows.
    first = school_data().assign(region="south")
    second = first.assign(
        school=first["school"] + "b", region="north", **{"class": first["class"] + "b"}
    )
    data = pd.concat([first, second], ignore_index=True)
    assert (
        "so these degrees of freedom limit its precision. If these groups lie within those of"
        " 'school', it has fewer degrees of freedom than these."
    ) in words(design_plan(data, "y ~ arm + (1 | school) + (1 | class)"))
    assert (
        "such as 'arm' and 'region', can be estimated only from the differences between the"
        " groups, so these degrees of freedom limit their precision. If these groups lie within"
        " those of 'school', they have fewer degrees of freedom than these."
    ) in words(design_plan(data, "y ~ arm + region + (1 | school) + (1 | class)"))
    text = words(design_plan(data, "y ~ region + (1 | school) + (1 | class)"))
    # Schools do not lie within classes, of which there are more.
    assert text.count("If these groups lie within") == 1
    assert "If these groups lie within those of 'school', it has fewer" in text
