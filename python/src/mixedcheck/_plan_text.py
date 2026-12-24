"""The preregistration text of a plan (02-decisions.md, Q3) and the formula of
an IR, which both packages write identically from the plan alone."""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from typing import Any

from mixedcheck._errors import format_integer
from mixedcheck._formula_ir import level_label, term_name_of
from mixedcheck._formula_parse import variable_text
from mixedcheck._json_read import parse_json_bytes
from mixedcheck._json_write import canonical_bytes
from mixedcheck._plan_validate import validate_plan

_REASONS = {
    "replication_unit": "replication unit",
    "randomisation_unit": "randomisation unit",
    "focal_slope": "focal slope",
    "focal_interaction_slope": "focal interaction slope",
    "cross_level_interaction_slope": "cross-level interaction slope",
}

# The end of the line of the family for each source (documents.md, Plan,
# The plan builder).
_FAMILY_SOURCES = {
    "argument": ".",
    "declaration": ", which the declared measurement of the response implies.",
    "default": ", the default when no family is given.",
}


def read_plan(plan: Any) -> Any:
    """A plan validated by :func:`validate_plan` and read back from its
    canonical bytes, so that the texts of a plan follow the canonical order of
    its members whatever the order of the value given."""
    plan = validate_plan(plan)
    return parse_json_bytes(canonical_bytes(plan, "hashable"), "hashable")


def quote(x: str) -> str:
    """x between single quotation marks."""
    return "'" + x + "'"


def join(items: list[str]) -> str:
    """One item as it is, two as 'a and b' and more as 'a, b and c'."""
    if len(items) <= 1:
        return "".join(items)
    return ", ".join(items[:-1]) + " and " + items[-1]


def factors_of(ir: Mapping[str, Any]) -> list[str]:
    """The grouping factors of an IR in IR order."""
    return list(dict.fromkeys(t["factor"] for t in ir["random"]))


def complex_factor(grouping: Sequence[str], ir: Mapping[str, Any]) -> bool:
    """Whether a grouping factor is complex: its last grouping variable is a
    predictor of the IR, as the step complex_intercepts gives."""
    return len(grouping) >= 2 and grouping[-1] in ir["predictors"]


def added_complex_grouping(before: Mapping[str, Any], after: Mapping[str, Any]) -> list[str]:
    """The grouping variables of the complex factor that a step
    complex_intercepts adds to a rung, or of the rung's first complex factor
    when the step adds none, or none without one."""
    earlier = factors_of(before)
    complex_terms = [t for t in after["random"] if complex_factor(t["grouping"], after)]
    added = [t for t in complex_terms if t["factor"] not in earlier]
    chosen = [*added, *complex_terms]
    return list(chosen[0]["grouping"]) if chosen else []


def complex_intercepts_text(terms: str, before: Mapping[str, Any], after: Mapping[str, Any]) -> str:
    """What a step complex_intercepts does. The step names the whole block, of
    which it replaces the slope of the last grouping variable of the complex
    factor that it adds."""
    grouping = added_complex_grouping(before, after)
    slope = quote(grouping[-1]) if grouping else ""
    return (
        "replacing "
        + ("the slope of " + slope + " in " if grouping else "")
        + terms
        + " by complex random intercepts, which restrict the correlations between "
        + ("the levels of " + slope if grouping else "its levels")
        + " to be non-negative"
    )


def outer_factor(ir: Mapping[str, Any]) -> str:
    """The grouping factor on which CR2 inference clusters: the one whose
    grouping variables every other grouping factor includes, which E7309
    requires, or an empty name for an IR without one."""
    groupings = [set(term["grouping"]) for term in ir["random"]]
    return next(
        (
            str(term["factor"])
            for term, own in zip(ir["random"], groupings, strict=True)
            if all(own <= g for g in groupings)
        ),
        "",
    )


def centre_text(centring: Mapping[str, Any]) -> str:
    """Where a numeric predictor of a plan is centred: at its mean, since a
    plan holds the rule and not the constant, or at the value that the caller
    gave."""
    if centring["rule"] == "value":
        return str(centring["constant"]["value"])
    digits = centring["significant_digits"]
    return (
        "its mean over the design sample, rounded to "
        + format_integer(digits)
        + " significant "
        + ("digit" if digits == 1 else "digits")
    )


def coding_lines(ir: Mapping[str, Any]) -> list[str]:
    """The line of each predictor of an IR whose coding is frozen or that is
    centred, in the order of the predictors: its contrast and its reference
    level, or the value at which it is centred."""
    lines = []
    for name, predictor in ir["predictors"].items():
        if predictor.get("frozen") is True:
            lines.append(
                "Coding of "
                + quote(name)
                + ": "
                + predictor["contrast"]
                + " contrasts against the reference level "
                + quote(level_label(predictor["reference"]))
                + ", one numeric column for each other level in every formula below."
            )
        elif predictor.get("centring", {"rule": "none"})["rule"] != "none":
            lines.append(
                "Centring of "
                + quote(name)
                + ": at "
                + centre_text(predictor["centring"])
                + ", in every formula below."
            )
    return lines


def response_lines(ir: Mapping[str, Any]) -> list[str]:
    """The line of the trials or of the event level of the response of an IR,
    which no formula of the text writes, or no line without either."""
    response = ir.get("response") or {}
    if "trials" in response:
        return [
            "Response: "
            + quote(response["variable"])
            + " counts the events out of the trials in "
            + quote(response["trials"])
            + ", which no formula below writes."
        ]
    if "event_level" in response:
        return [
            "Response: "
            + quote(level_label(response["event_level"]))
            + " is the modelled event of "
            + quote(response["variable"])
            + ", which no formula below writes."
        ]
    return []


def sample_lines(ir: Mapping[str, Any]) -> list[str]:
    """The line of the sample columns that the IR of rung 0 does not read, or
    no line without any."""
    if not ir.get("sample_columns"):
        return []
    return [
        "Sample: every rung leaves out the rows with a missing value in "
        + join([quote(name) for name in ir["sample_columns"]])
        + ", which rung 0 does not read."
    ]


def weights_lines(ir: Mapping[str, Any]) -> list[str]:
    """The line of the column of weights of an IR, which no formula of the
    text writes, or no line for an IR without weights."""
    if "weights" not in ir:
        return []
    return [
        "Weights: each observation is weighted by "
        + quote(ir["weights"]["variable"])
        + ", which no formula below writes."
    ]


def preregistration_text(plan: Any) -> str:
    """Write the preregistration text of a plan.

    Writes the text that states a plan in words. It gives the hashes, the
    outcome access when the plan was frozen, the family with its link and
    where it came from, any column of weights and the coding of each
    categorical predictor. It then states the ceiling with its counts, every
    rung of the ladder with the step that leads to it, the protected set, the
    stopping rule, the terminal state and each execution binding with the
    function it calls. Both packages write the same text for the same plan.
    Plans written by 0.x releases are not for preregistration, and the text
    says so. :func:`describe_plan` states the same plan in plain language.

    Args:
        plan: A plan, as :func:`validate_plan` accepts it.

    Returns:
        The text, lines that each end with a line feed.

    Raises:
        MixedcheckError: The errors of :func:`validate_plan`.
        TypeError: A plan that is neither a path nor a dict.

    Examples:
        >>> fixture = pathology_zoo("Z05N")
        >>> plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
        >>> preregistration_text(plan).splitlines()[0]
        'Analysis plan'
    """
    plan = read_plan(plan)
    design = plan["design"]
    rungs = design["rungs"]
    family = design["family"]

    def count(value: Any, noun: str) -> str:
        """A count with its noun: the number, 'fewer than k' or, for a count
        that the privacy filter suppressed by another rule, a number it
        withholds."""
        if isinstance(value, dict) and "below" in value:
            return "fewer than " + format_integer(value["below"]) + " " + noun
        if isinstance(value, dict):
            return (
                "a number of "
                + noun
                + " that the privacy filter withholds ("
                + str(value["suppressed"])
                + ")"
            )
        return format_integer(value) + " " + noun

    versions = plan["versions"]
    lines = [
        "Analysis plan",
        "",
        "Design-plan hash: " + plan["design_plan_hash"],
        "Plan version "
        + plan["plan_version"]
        + ", written by mixedcheck "
        + versions["package"]
        + " ("
        + plan["language"]
        + ") with registry "
        + versions["registry"]
        + ", schemas "
        + versions["schemas"]
        + " and canonicaliser "
        + versions["canonicaliser"]
        + ".",
        "This plan is not for preregistration: plans written by 0.x releases are not, until the"
        " plan schema and the canonicaliser carry versions that later releases can verify.",
        "The plan was frozen without reading the outcome (T0)."
        if plan["outcome_access"] == "T0"
        else "The plan was frozen after the outcome had been read at "
        + plan["outcome_access"]
        + ", so it was planned after outcome inspection.",
        "The plan was built without a declaration."
        if "declaration_hash" not in design
        else "Declaration hash: " + design["declaration_hash"],
        "Family: "
        + family["name"]
        + ", with the link "
        + family["link"]
        + _FAMILY_SOURCES[family["source"]],
        *response_lines(rungs[0]["ir"]),
        *weights_lines(rungs[0]["ir"]),
        *coding_lines(rungs[0]["ir"]),
        *sample_lines(rungs[0]["ir"]),
        "",
        "Ceiling",
        "",
        "The design-implied ceiling is "
        + ir_formula(plan["ceiling"]["ir"])
        + ", and its identifiability verdict is "
        + plan["ceiling"]["verdict"]["value"]
        + ".",
    ]
    for factor in plan["ceiling"]["factors"]:
        groups = [
            count(t["informative_groups"], "informative groups") + " behind " + quote(t["term"])
            for t in factor["terms"]
        ]
        lines.append(
            "Grouping factor "
            + quote(factor["factor"])
            + ": "
            + count(factor["levels"], "levels")
            + ", "
            + count(factor["df_budget"], "degrees of freedom between levels")
            + " and "
            + join(groups)
            + "."
        )
    if plan["ceiling"].get("excluded"):
        lines.append(
            "Left out of rung 0 as not identifiable: "
            + join([quote(e["term"]) for e in plan["ceiling"]["excluded"]])
            + "."
        )
    lines += ["", "Ladder (" + design["ladder"] + ")", ""]
    for r, rung in enumerate(rungs):
        head = "Rung " + str(r)
        step = rung.get("step")
        if step is not None:
            terms = join([quote(t) for t in step["terms"]])
            head += (
                ", "
                + {
                    "decorrelate": "decorrelating " + terms,
                    "complex_intercepts": complex_intercepts_text(
                        terms, rungs[r - 1]["ir"], rung["ir"]
                    ),
                    "drop_terms": "dropping " + terms,
                }[step["kind"]]
            )
        lines.append(
            head + ": " + ir_formula(rung["ir"]) + " (" + plan["verdicts"][r]["value"] + ")."
        )
    if design["ladder"] == "protected":
        components = []
        for c in design["protected"]:
            if c["variables"]:
                what = "the slope of " + quote(term_name_of(list(c["variables"])))
            else:
                what = "the random intercept"
            components.append(
                what + " by " + quote(c["factor"]) + " (" + _REASONS[c["reason"]] + ")"
            )
        rule = design["rule"]
        parameters = [name + " " + value for name, value in rule["parameters"].items()]
        terminal = {
            "no_confirmatory_model": "no confirmatory model, which reports the failure",
            "cluster_robust_cr2": "CR2 cluster-robust inference, clustered on "
            + quote(outer_factor(rungs[0]["ir"]))
            + ", which is engine-specific",
        }[design["terminal"]["state"]]
        lines += [
            "The ladder never removes the protected set: " + join(components) + ".",
            "Rung " + str(len(rungs) - 1) + " is the protected rung.",
            "",
            "Stopping rule and terminal state",
            "",
            (
                "The ladder has one rung, so the confirmatory model is rung 0 and the stopping"
                " rule "
                if len(rungs) == 1
                else "The confirmatory model is the rung that the stopping rule "
            )
            + rule["id"]
            + ", version "
            + format_integer(rule["version"])
            + (" with " + join(parameters) if parameters else "")
            + (", has no other to select." if len(rungs) == 1 else ", selects from this ladder."),
            "The operating characteristics of the rule are known only for simulated conditions"
            " until its validation study has run.",
            "If the protected rung fails, the analysis ends in the terminal state "
            + terminal
            + ".",
        ]
        if len(rungs) > 1:
            lines.append(
                "The selected rung is reported with the protected rung and the adjacent rung as"
                " pre-declared sensitivity analyses."
            )
    else:
        lines += [
            "",
            "Without a focal estimand for this model, the protected set cannot be defined, so the"
            " ladder is exploratory and no stopping rule is executed.",
        ]
    if plan["bindings"]:
        lines += ["", "Execution bindings", ""]
        for entry in plan["bindings"]:
            binding = entry["binding"]
            name = binding["engine"]["name"]
            line = name + " " + binding["engine"]["version"] + " (" + binding["language"] + ")"
            if "function" in binding:
                line += ", " + binding["function"]
            if "family_call" in binding:
                line += " with the family " + binding["family_call"]
            if binding.get("priors") == "engine_defaults":
                line += ", with the default priors of " + name
            lines.append(line + ": " + entry["hash"])
    return "\n".join(lines) + "\n"


def ir_formula(ir: Mapping[str, Any]) -> str:
    """The formula of an IR in the grammar of ir.md: the response, the fixed
    part by the names of its terms, the offsets and the random terms, where the
    terms that '||' has split from one term of a frozen factor are written as
    that term with '||'."""
    response = ir.get("response")
    lhs = ""
    if response is not None:
        text = variable_text(response["variable"])
        lhs = ("log(" + text + ")" if response["transform"] == "log" else text) + " "
    terms = [t["name"] for t in ir["fixed"]["terms"]]
    fixed = ["1", *terms[1:]] if terms and terms[0] == "(Intercept)" else ["0", *terms]
    offsets = []
    for o in ir["offsets"]:
        text = variable_text(o["variable"])
        offsets.append("offset(" + ("log(" + text + ")" if o["transform"] == "log" else text) + ")")
    random: list[str] = []
    previous: tuple[str, tuple[str, ...]] | None = None
    for term in ir["random"]:
        levels = []
        if len(term["terms"]) == 1:
            levels = [v["level"] for v in term["terms"][0]["variables"] if "level" in v]
        if levels:
            variables = [v["variable"] for v in term["terms"][0]["variables"]]
            key = (term["factor"], tuple(variables))
            if key != previous:
                random.append("(0 + " + term_name_of(variables) + " || " + term["factor"] + ")")
            previous = key
        else:
            random.append("(" + term["name"] + ")")
            previous = None
    return lhs + "~ " + " + ".join(fixed + offsets + random)
