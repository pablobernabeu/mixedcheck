"""The description of a plan in plain language (docs/spec/documents.md, Plan,
The description and the plots of a plan), which both packages write
identically from the plan alone, and the reading of a plan that the
description and the plots share."""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from typing import Any

from mixedcheck._errors import format_integer, join_alternatives
from mixedcheck._formula_ir import level_label
from mixedcheck._plan_text import (
    added_complex_grouping,
    centre_text,
    complex_factor,
    factors_of,
    join,
    outer_factor,
    quote,
    read_plan,
)

# The longest line of the description, in code points.
WIDTH = 72

INTERCEPT = "(Intercept)"

# words(n) for the numbers from one to nine.
NUMBER_WORDS = ("one", "two", "three", "four", "five", "six", "seven", "eight", "nine")

# The label of each family in the text, which the sentence of the family and
# the sentence of an engine without a function for it share.
FAMILY_LABELS = {
    "gaussian": "Gaussian",
    "binomial": "binomial",
    "poisson": "Poisson",
    "negative_binomial": "negative binomial",
    "beta": "beta",
    "gamma": "gamma",
    "inverse_gaussian": "inverse Gaussian",
    "cumulative": "cumulative",
}

# scale(): the scale on which the effects of each family other than gaussian
# act, with the link that a plan fixes at the family's default.
SCALES = {
    "binomial": "the log-odds of the event",
    "poisson": "the logarithm of the expected count",
    "negative_binomial": "the logarithm of the expected count",
    "beta": "the log-odds of the expected proportion",
    "gamma": "the reciprocal of the expected outcome",
    "inverse_gaussian": "the reciprocal of the square of the expected outcome",
    "cumulative": "the log-odds of the outcome lying above each threshold",
}

# For each generalised linear family, the outcome that it suits and what a
# positive effect does on its scale.
USES = {
    "binomial": (
        "an outcome of events out of a number of trials or of two categories",
        "makes the event more likely",
    ),
    "poisson": ("a count", "raises the expected count"),
    "negative_binomial": ("a count", "raises the expected count"),
    "beta": ("a proportion between 0 and 1", "raises the expected proportion"),
    "gamma": ("a positive continuous outcome", "lowers the expected outcome"),
    "inverse_gaussian": ("a positive continuous outcome", "lowers the expected outcome"),
}

# The sentences of the two families that have their own, gaussian and
# cumulative, whose links a plan fixes as identity and logit.
GAUSSIAN_SENTENCE = (
    "The model is a linear mixed-effects model of the Gaussian family, which treats the outcome"
    " as normally distributed around its prediction."
)
CUMULATIVE_SENTENCE = (
    "The model is a cumulative link mixed-effects model for an ordered outcome. With the logit"
    " link, its effects act on the log-odds of the outcome lying above each threshold between"
    " two adjacent categories, so a positive effect makes higher categories more likely."
)

# The name of each contrast in the sentences of the coding.
CODING_NAMES = {"treatment": "treatment (dummy)", "sum": "sum (effect)", "simple": "simple"}

# The sentence of the outcome access at each tier.
ACCESS_SENTENCES = {
    "T0": "The plan records that the outcome had not been read when the plan was made.",
    "T1": "The plan records that the outcome had been read on its own or by group (tier T1)"
    " when the plan was made, so its choices may reflect the outcome.",
    "T2": "The plan records that the outcome had been related to the predictors (tier T2) when"
    " the plan was made, so its choices may reflect the outcome.",
}

# The reasons of the protected components that a focal estimand gives.
FOCAL_REASONS = ("focal_slope", "focal_interaction_slope", "cross_level_interaction_slope")

# The sentence of each stopping rule, which follows the sentence that names it.
RULE_SENTENCES = {
    "localised_backoff": " It starts at rung 0 and moves to the next rung when a fit does not"
    " converge. When a fit finds no variation between the groups in random effects that the plan"
    " does not protect, it moves to the next rung that removes them, and otherwise it keeps the"
    " rung.",
    "protected_lrt": " It starts at rung 0 and moves to the next rung for as long as the"
    " likelihood-ratio test of a rung against the next is not significant at the level alpha.",
    "no_reduction": " It keeps rung 0.",
}


# What happens, by terminal state, when the protected rung cannot be estimated.
def terminal_sentence(state: str, ir: Mapping[str, Any]) -> str:
    if state == "no_confirmatory_model":
        return " no confirmatory model is reported."
    return (
        " the analysis instead uses cluster-robust standard errors with the small-sample"
        " correction called CR2, clustered on "
        + quote(outer_factor(ir))
        + ", which allow for observations in the same group being alike, and which the R package"
        " clubSandwich computes."
    )


def describe_plan(plan: Any) -> str:
    """Describe a plan in plain words.

    States a plan in plain words for a reader with little or moderate
    statistical training. It covers the model and its fixed effects, the
    groupings, the random effects of each rung, the rule that chooses between
    the rungs and the engines that can express them. It reads the plan alone,
    never the data, and states nothing about the study that the plan does not
    record.

    Both packages write the same text for the same plan, wrapped at spaces
    into lines of at most 72 characters. :func:`preregistration_text` states
    the same plan with its hashes and formulas, as a preregistration needs
    them, and :func:`plot_plan` draws its random effects.

    Args:
        plan: A plan, as :func:`validate_plan` accepts it.

    Returns:
        The text, lines that each end with a line feed, with an empty line
        between its title, headings, paragraphs and lists.

    Raises:
        MixedcheckError: The errors of :func:`validate_plan`.
        TypeError: A plan that is neither a path nor a dict.

    Examples:
        >>> fixture = pathology_zoo("Z05N")
        >>> plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
        >>> describe_plan(plan).splitlines()[0]
        'The plan in plain language'
    """
    reading = PlanReading(read_plan(plan))
    blocks = [
        paragraph("The plan in plain language"),
        paragraph(opening_text(reading)),
        paragraph("Fixed effects"),
        paragraph(fixed_effects_text(reading)),
        *groups_blocks(reading),
        *rung_zero_blocks(reading),
        *simpler_models_blocks(reading),
        paragraph("Engines"),
        paragraph(engines_text(reading)),
        paragraph(
            "This description belongs to the plan with the design-plan hash "
            + reading.plan["design_plan_hash"]
            + ", whose formal text, written by preregistration_text(), gives the formula of every"
            " rung."
        ),
    ]
    return "\n\n".join("\n".join(lines) for lines in blocks if lines) + "\n"


# --- The reading of a plan ---------------------------------------------------------


@dataclass
class Component:
    """A component of an IR: a grouping factor with one term of one of its
    random terms, the intercept counting as the term '(Intercept)', and the
    numbers of terms and columns of that random term."""

    factor: str
    grouping: list[str]
    term: Mapping[str, Any]
    terms: int
    columns: int

    @property
    def name(self) -> str:
        return str(self.term["name"])

    @property
    def intercept(self) -> bool:
        return not self.term["variables"]

    @property
    def key(self) -> tuple[str, frozenset[tuple[str, str | None]]]:
        """The factor with the set of variables of the term, each with the
        label of the level it carries, so that two components are the same
        whatever the order in which their terms write the variables."""
        return (self.factor, term_key(self.term))


def term_key(term: Mapping[str, Any]) -> frozenset[tuple[str, str | None]]:
    """The set of variables of an IR term, each with the label of the level
    it carries, or None."""
    return frozenset(
        (v["variable"], level_label(v["level"]) if "level" in v else None)
        for v in term["variables"]
    )


def components(ir: Mapping[str, Any]) -> list[Component]:
    """The components of an IR, in the order of its random terms and of their
    terms."""
    return [
        Component(t["factor"], list(t["grouping"]), term, len(t["terms"]), len(t["columns"]))
        for t in ir["random"]
        for term in t["terms"]
    ]


class PlanReading:
    """What the description and the plots read from a plan that
    :func:`read_plan` returns. It holds the design, the IRs of the ceiling and
    of the rungs and the counts of the ceiling's factors. It also holds the
    grouping variables of every grouping factor of the ceiling or of a
    rung."""

    def __init__(self, plan: Mapping[str, Any]) -> None:
        self.plan = plan
        self.design = plan["design"]
        self.ceiling = plan["ceiling"]["ir"]
        self.rungs = [rung["ir"] for rung in self.design["rungs"]]
        self.groupings: dict[str, list[str]] = {}
        for ir in [self.ceiling, *self.rungs]:
            for term in ir["random"]:
                self.groupings.setdefault(term["factor"], list(term["grouping"]))
        self.counts = {entry["factor"]: entry for entry in plan["ceiling"]["factors"]}
        self.ceiling_components = components(self.ceiling)
        self.rung_zero_components = components(self.rungs[0])
        terms = self.rungs[0]["fixed"]["terms"]
        self.intercept = bool(terms) and not terms[0]["variables"]

    def group(self, factor: str) -> str:
        """group(f): how the text names the groups of a grouping factor, by
        its grouping variables, or by its name when no IR of the plan holds
        it."""
        grouping = self.groupings.get(factor)
        return quote(factor) if grouping is None else group_phrase(grouping)

    def count_of(self, factor: str) -> Any:
        """The number of levels of a grouping factor of the ceiling as the plan
        records it."""
        return self.counts[factor]["levels"]

    def constant_within(self, factor: str, term: Mapping[str, Any]) -> bool:
        """Whether a fixed term other than the intercept is constant within a
        grouping factor of the ceiling: the ceiling has no component of that
        factor with that term."""
        return (factor, term_key(term)) not in {c.key for c in self.ceiling_components}

    def fixed_terms(self) -> list[Mapping[str, Any]]:
        """The fixed terms other than the intercept, in term order."""
        return [t for t in self.rungs[0]["fixed"]["terms"] if t["variables"]]

    def column_counts(self) -> list[int]:
        """The number of columns of each fixed term other than the intercept,
        in term order."""
        ir = self.rungs[0]
        counts = [0] * len(ir["fixed"]["terms"])
        for column in ir["fixed"]["columns"]:
            counts[column["term"]] += 1
        return [n for t, n in zip(ir["fixed"]["terms"], counts, strict=True) if t["variables"]]

    def intercept_kept(self, factor: str) -> bool:
        """Whether rung 0 has the random intercept of a grouping factor."""
        return any(c.factor == factor and c.intercept for c in self.rung_zero_components)

    def rung_zero_factors(self) -> list[str]:
        """The factors of rung 0: the factors of the ceiling, in IR order, of
        which rung 0 has a component."""
        held = {c.factor for c in self.rung_zero_components}
        return [f for f in factors_of(self.ceiling) if f in held]

    def family_name(self) -> str:
        return str(self.design["family"]["name"])

    def level(self) -> str:
        """level(): the average level of the outcome for the gaussian family,
        and scale() for the others."""
        if self.family_name() == "gaussian":
            return "the average level of " + outcome_phrase(self.rungs[0])
        return SCALES[self.family_name()]

    def has_fixed_effects(self) -> bool:
        """Whether the model has fixed effects: the thresholds of the
        cumulative family, an intercept or another fixed term."""
        return self.family_name() == "cumulative" or self.intercept or bool(self.fixed_terms())

    def term_text(self, variables: Sequence[Mapping[str, Any]]) -> str:
        """term(t) of the variables of a term, in the order of the fixed term
        with the same variables when there is one, so that the text names a
        term alike wherever it appears."""
        names = [v["variable"] for v in variables]
        for t in self.fixed_terms():
            order = [v["variable"] for v in t["variables"]]
            if len(order) == len(names) and set(order) == set(names):
                return term_phrase(sorted(variables, key=lambda v: order.index(v["variable"])))
        return term_phrase(variables)

    def protected(self, factor: str, grouping: Sequence[str], term: Mapping[str, Any]) -> bool:
        """Whether a protected component has the factor and the set of
        variables of a term or, for the intercept of a complex factor, its
        parent and its last grouping variable."""
        variables = {v["variable"] for v in term["variables"]}
        parent = None
        if not variables and complex_factor(grouping, self.rungs[0]):
            parent = next((f for f, g in self.groupings.items() if g == list(grouping[:-1])), None)
        for c in self.design.get("protected", []):
            if c["factor"] == factor and set(c["variables"]) == variables:
                return True
            if (
                parent is not None
                and c["factor"] == parent
                and set(c["variables"]) == {grouping[-1]}
            ):
                return True
        return False


# --- Phrases -------------------------------------------------------------------------


def words(n: int) -> str:
    """words(n): 'one' to 'nine' for 1 to 9, and decimal digits otherwise."""
    return NUMBER_WORDS[n - 1] if 1 <= n <= 9 else format_integer(n)


def count_phrase(value: Any) -> str:
    """count(n): a number of groups, or what the privacy filter withholds."""
    if isinstance(value, dict) and "below" in value:
        return "fewer than " + format_integer(value["below"]) + " groups"
    if isinstance(value, dict):
        return "a withheld number of groups"
    return "1 group" if value == 1 else format_integer(value) + " groups"


def withheld(value: Any) -> bool:
    """Whether the privacy filter withholds a count by a rule other than the
    minimum count, so that count() writes it as withheld."""
    return isinstance(value, dict) and "below" not in value


def outcome_phrase(ir: Mapping[str, Any]) -> str:
    """outcome(): the response of an IR with its transform."""
    response = ir.get("response")
    if response is None:
        return "the outcome"
    if response["transform"] == "log":
        return "the natural logarithm of " + quote(response["variable"])
    return quote(response["variable"])


def term_phrase(variables: Sequence[Mapping[str, Any]]) -> str:
    """term(t): the variable of a term of one or the interaction of the
    variables of a term of several, each variable followed by the level it
    carries, so that the terms that '||' splits from one term read apart."""
    names = []
    for v in variables:
        text = quote(v["variable"])
        if "level" in v:
            text += " at level " + quote(level_label(v["level"]))
        names.append(text)
    if len(names) == 1:
        return names[0]
    return "the interaction of " + join(names)


def group_phrase(grouping: Sequence[str]) -> str:
    """group(f) of the grouping variables of a factor: the variable for one,
    and the combinations of the variables for several. The text never calls
    one grouping nested in another or crossed with it, which the plan does
    not record."""
    if len(grouping) == 1:
        return quote(grouping[0])
    return "the combinations of " + join([quote(v) for v in grouping])


def rungs_phrase(numbers: Sequence[int]) -> str:
    """rungs(): 'rung n' for one rung and 'rungs ' with their numbers for
    several."""
    if len(numbers) == 1:
        return "rung " + str(numbers[0])
    return "rungs " + join([str(n) for n in numbers])


# --- Blocks ----------------------------------------------------------------------------


def wrap(text: str, first: str = "", rest: str = "") -> list[str]:
    """A block wrapped at spaces into lines of at most WIDTH code points,
    each prefixed, a word longer than that standing on a line of its own."""
    pieces = text.split(" ")
    lines = []
    line = first + pieces[0]
    for word in pieces[1:]:
        if len(line) + 1 + len(word) <= WIDTH:
            line += " " + word
        else:
            lines.append(line)
            line = rest + word
    lines.append(line)
    return lines


def paragraph(text: str) -> list[str]:
    """The lines of a title, a heading or a paragraph."""
    return wrap(text)


def item_list(items: Sequence[str]) -> list[str]:
    """The lines of a list, each item starting with '- ' and continued after
    two spaces."""
    lines: list[str] = []
    for item in items:
        lines += wrap(item, "- ", "  ")
    return lines


def opening_text(reading: PlanReading) -> str:
    """The paragraph after the title: what the description is written from,
    the rungs, whether the plan is for preregistration and the access to
    the outcome when it was made."""
    plan = reading.plan
    sentences = [
        "This description is written from the plan alone, and it says nothing about the study"
        " that the plan does not record."
    ]
    if len(reading.rungs) == 1:
        sentences.append("The plan sets out one model, called rung 0.")
    else:
        sentences.append(
            "The plan sets out a sequence of models, called rungs, that share the fixed effects and"
            " differ only in their random effects. Rung 0 has the most random effects, and each"
            " later rung is a little simpler."
        )
    if plan["for_preregistration"] is False:
        sentences.append(
            "The plan is marked as not for preregistration, as every plan written by a 0.x release"
            " of mixedcheck is."
        )
    sentences.append(ACCESS_SENTENCES[plan["outcome_access"]])
    return " ".join(sentences)


def family_text(family: Mapping[str, Any]) -> str:
    """The sentences of the family: the kind of model, the outcome it suits,
    the scale on which its effects act with its link and what a positive
    effect does."""
    name = family["name"]
    if name == "gaussian":
        return GAUSSIAN_SENTENCE
    if name == "cumulative":
        return CUMULATIVE_SENTENCE
    use, direction = USES[name]
    scale = SCALES[name]
    if name == "binomial":
        scale += ", the logarithm of the odds that it occurs"
    return (
        "The model is a generalised linear mixed-effects model of the "
        + FAMILY_LABELS[name]
        + " family, which suits "
        + use
        + ". With the "
        + str(family["link"])
        + " link, its effects act on "
        + scale
        + ", so a positive effect "
        + direction
        + "."
    )


def fixed_terms_text(reading: PlanReading) -> str:
    """The sentence of the fixed effects: the intercept, or the thresholds
    of the cumulative family, and the other fixed terms."""
    terms = reading.fixed_terms()
    names = [reading.term_text(t["variables"]) for t in terms]
    if len(terms) == 1 and reading.column_counts()[0] == 1:
        effects = "the effect of " + names[0]
    else:
        effects = "the effects of " + join(names)
    if reading.family_name() == "cumulative":
        return (
            "The model estimates a threshold between each pair of adjacent categories of the"
            " outcome and " + (effects if terms else "no other fixed effect") + "."
        )
    if terms and reading.intercept:
        return "The model estimates an intercept and " + effects + "."
    if terms:
        return "The model has no intercept and estimates " + effects + "."
    if reading.intercept:
        return "The model estimates an intercept and no other fixed effect."
    return "The model has no fixed effects."


def coding_text(name: str, predictor: Mapping[str, Any], intercept: bool) -> str:
    """The sentence of a categorical predictor whose coding is frozen: its
    levels and the columns that its contrast gives it."""
    labels = [level_label(level) for level in predictor["levels"]]
    reference = level_label(predictor["reference"])
    others = [label for label in labels if label != reference]
    n = len(labels) - 1
    columns = "one column" if n == 1 else words(n) + " columns"
    contrast = predictor["contrast"]
    if not intercept:
        phrase = (
            columns
            + " of "
            + CODING_NAMES[contrast]
            + " coding with the reference level "
            + quote(reference)
            + "."
        )
    elif contrast == "sum" and n == 1:
        phrase = (
            "one column that compares "
            + quote(others[0])
            + " with the average of its two levels, by sum (effect) coding, the reference level "
            + quote(reference)
            + " taking -1."
        )
    elif contrast == "sum":
        phrase = (
            columns
            + " that compare each of its levels other than "
            + quote(reference)
            + " with the average of all its levels, by sum (effect) coding, the reference level"
            " taking -1 in every column."
        )
    else:
        phrase = (
            (
                "one column that compares " + quote(others[0]) + " with"
                if n == 1
                else columns + " that compare each of its other levels with"
            )
            + " its reference level "
            + quote(reference)
            + ", by "
            + CODING_NAMES[contrast]
            + " coding."
        )
    return (
        "The categorical predictor "
        + quote(name)
        + ", with the levels "
        + join([quote(label) for label in labels])
        + ", enters the model as "
        + phrase
    )


def fixed_effects_text(reading: PlanReading) -> str:
    """The paragraph of the fixed effects: the family, the outcome, the fixed
    terms, the coding of each frozen predictor, the centring of each numeric
    one, the offsets, the weights and the sample columns that rung 0 does not
    read."""
    family = reading.design["family"]
    ir = reading.rungs[0]
    response = ir.get("response")
    sentences = [family_text(family)]
    if family["source"] == "declaration":
        sentences.append(
            "No family was given, so the plan takes it from the measurement that the declaration"
            " gives " + quote(response["variable"]) + "."
        )
    elif family["source"] == "default":
        sentences.append("No family was given, so the plan uses the Gaussian family, the default.")
    if response is None:
        sentences.append("The formula names no outcome.")
    else:
        outcome = "The outcome is " + outcome_phrase(ir)
        if "trials" in response:
            outcome += ", a number of events out of the trials in " + quote(response["trials"])
        elif "event_level" in response:
            outcome += (
                ", with " + quote(level_label(response["event_level"])) + " counted as the event"
            )
        sentences.append(outcome + ".")
    sentences.append(fixed_terms_text(reading))
    # The frozen predictors in the order in which they first appear in the
    # fixed terms, and any other after them in the order of the predictors.
    order: list[str] = []
    for t in ir["fixed"]["terms"]:
        order += [v["variable"] for v in t["variables"] if v["variable"] not in order]
    order += [name for name in ir["predictors"] if name not in order]
    for name in order:
        predictor = ir["predictors"].get(name)
        if predictor is not None and predictor.get("frozen") is True:
            sentences.append(coding_text(name, predictor, reading.intercept))
    for name in order:
        centring = ir["predictors"].get(name, {}).get("centring", {"rule": "none"})
        if centring["rule"] != "none":
            sentences.append(
                "The numeric predictor "
                + quote(name)
                + " is centred at "
                + centre_text(centring)
                + ", so that 0 stands for that value."
            )
    # Offsets taken as they are come before logged ones, so that 'the
    # natural logarithm of' never seems to reach the names after it.
    ordered = [o for o in ir["offsets"] if o["transform"] != "log"] + [
        o for o in ir["offsets"] if o["transform"] == "log"
    ]
    offsets = [
        "the natural logarithm of " + quote(o["variable"])
        if o["transform"] == "log"
        else quote(o["variable"])
        for o in ordered
    ]
    target = "its prediction" if family["name"] == "gaussian" else SCALES[family["name"]]
    if len(offsets) == 1:
        sentences.append(
            "It also adds "
            + offsets[0]
            + " to "
            + target
            + " as an offset, with a coefficient fixed at 1."
        )
    elif offsets:
        sentences.append(
            "It also adds "
            + join(offsets)
            + " to "
            + target
            + " as offsets, each with a coefficient fixed at 1."
        )
    if "weights" in ir:
        sentences.append(
            "Each observation is weighted by " + quote(ir["weights"]["variable"]) + "."
        )
    if ir.get("sample_columns"):
        sentences.append(
            "Every model of the plan leaves out the observations with a missing value in "
            + join([quote(name) for name in ir["sample_columns"]])
            + ", which rung 0 does not use."
        )
    return " ".join(sentences)


def groups_blocks(reading: PlanReading) -> list[list[str]]:
    """The heading 'Groups', the paragraph of the grouping factors of the
    ceiling, with the groups that each combination of grouping variables
    belongs to, and one paragraph for each factor of rung 0 whose df budget
    the plan records."""
    factors = factors_of(reading.ceiling)
    named = []
    for factor in factors:
        grouping = reading.groupings[factor]
        count = count_phrase(reading.count_of(factor))
        if len(grouping) > 1:
            count = quote(":".join(grouping)) + ", " + count
        named.append(reading.group(factor) + " (" + count + ")")
    sentences = ["The observations are grouped by " + join(named) + "."]
    for factor in factors:
        grouping = reading.groupings[factor]
        if len(grouping) < 2:
            continue
        # The other factors of the ceiling all of whose grouping variables
        # are among those of this one, in IR order.
        within = [
            reading.groupings[g]
            for g in factors
            if g != factor and set(reading.groupings[g]) <= set(grouping)
        ]
        if not within:
            continue
        sentences.append(
            "Each combination of "
            + join([quote(v) for v in grouping])
            + " belongs to "
            + join(
                [
                    "one group of " + quote(g[0])
                    if len(g) == 1
                    else "one combination of " + join([quote(v) for v in g])
                    for g in within
                ]
            )
            + "."
        )
    if any(withheld(reading.count_of(f)) for f in factors):
        sentences.append("The privacy filter withholds the numbers of groups marked as withheld.")
    sentences.append(
        "Observations in the same group may be more alike than observations in different groups,"
        " and random effects can allow for this."
    )
    if reading.has_fixed_effects():
        sentences.append(
            "The fixed effects describe a typical group, one whose random effects are all zero."
        )
        if reading.family_name() != "gaussian":
            sentences.append(
                "For this family, the effects in a typical group can differ from the average"
                " effects over all groups."
            )
    blocks = [paragraph("Groups"), paragraph(" ".join(sentences))]
    for factor in reading.rung_zero_factors():
        budget = reading.counts[factor]["df_budget"]
        if not isinstance(budget, int) or isinstance(budget, bool):
            continue
        text = (
            "For "
            + reading.group(factor)
            + ", "
            + (
                "1 degree of freedom remains"
                if budget == 1
                else format_integer(budget) + " degrees of freedom remain"
            )
            + " between the groups: the number of groups less one for each independent"
            " combination of the fixed-effects columns"
            + (
                ""
                if not reading.intercept
                else ", the thresholds counted as one,"
                if reading.family_name() == "cumulative"
                else ", the intercept included,"
            )
            + " that does not vary within them."
        )
        # The factors of the ceiling whose grouping variables are a proper
        # subset of this one's, within which a constant term is named
        # instead.
        own = set(reading.groupings[factor])
        smaller = [g for g in factors if set(reading.groupings[g]) < own]
        terms = [
            t
            for t in reading.fixed_terms()
            if len(t["variables"]) == 1
            and reading.constant_within(factor, t)
            and not any(reading.constant_within(g, t) for g in smaller)
        ]
        constant = [reading.term_text(t["variables"]) for t in terms]
        coarser = [g for g in smaller if g in reading.rung_zero_factors()]
        around = around_sentence(reading, factor, terms)
        if coarser and constant:
            # The terms that vary within the groups of a smaller factor that
            # rung 0 holds, where they are compared on fewer degrees of freedom.
            one = len(constant) == 1
            text += (
                (" The effect of " if one else " The effects of ")
                + join(constant)
                + (", which does" if one else ", which do")
                + " not vary within these groups but "
                + ("varies" if one else "vary")
                + " within those of "
                + join([reading.group(g) for g in coarser])
                + (", has" if one else ", have")
                + " fewer degrees of freedom than these."
            )
        elif len(constant) == 1:
            text += (
                " The effect of a predictor that does not vary within these groups, such as "
                + constant[0]
                + ", can be estimated only from the differences between the groups, so these"
                " degrees of freedom limit its precision." + around
            )
        elif constant:
            text += (
                " The effects of predictors that do not vary within these groups, such as "
                + join(constant)
                + ", can be estimated only from the differences between the groups, so these"
                " degrees of freedom limit their precision." + around
            )
        blocks.append(paragraph(text))
    return blocks


def around_sentence(reading: PlanReading, factor: str, terms: list[Mapping[str, Any]]) -> str:
    """The sentences for the other factors of rung 0 within whose groups these
    terms vary and which may hold the groups of a factor, as a factor with the
    same number of groups or more does not: one sentence for each set of terms
    that vary within the same factors, in the order of the terms, and nothing
    for a term without any. The sentence names its terms when it is not about
    all of them."""

    def levels(name: str) -> int | None:
        count = reading.counts[name]["levels"]
        return count if isinstance(count, int) else None

    own = levels(factor)
    wider = []
    for g in reading.rung_zero_factors():
        count = levels(g)
        if g != factor and (count is None or own is None or count < own):
            wider.append(g)
    sets: dict[tuple[str, ...], list[str]] = {}
    for t in terms:
        groups = tuple(reading.group(g) for g in wider if not reading.constant_within(g, t))
        if groups:
            sets.setdefault(groups, []).append(reading.term_text(t["variables"]))
    text = ""
    for groups, those in sets.items():
        one = len(those) == 1
        if len(those) == len(terms):
            subject = "it" if one else "they"
        else:
            subject = ("the effect of " if one else "the effects of ") + join(those)
        text += (
            f" If these groups lie within those of {join_alternatives(list(groups))}, {subject} "
            + ("has" if one else "have")
            + " fewer degrees of freedom than these."
        )
    return text


def rung_zero_items(reading: PlanReading) -> list[str]:
    """The items of the list of the random effects of rung 0: one for each of
    its grouping factors, in IR order."""
    rung = reading.rungs[0]
    items = []
    for factor in factors_of(rung):
        found = [c for c in reading.rung_zero_components if c.factor == factor]
        parts = ["a random intercept"] if any(c.intercept for c in found) else []
        slopes = [reading.term_text(c.term["variables"]) for c in found if not c.intercept]
        if len(slopes) == 1:
            parts.append("a random slope of " + slopes[0])
        elif slopes:
            parts.append("random slopes of " + join(slopes))
        width = max(len(t["columns"]) for t in rung["random"] if t["factor"] == factor)
        correlations = ""
        if width == 2:
            correlations = ", and the correlation between them"
        elif width > 2:
            correlations = ", and the correlations between them"
        items.append("For " + reading.group(factor) + ": " + join(parts) + correlations + ".")
    return items


def left_out_sentences(reading: PlanReading) -> list[str]:
    """The sentence on the components of the ceiling that rung 0 lacks, if
    any."""
    held = {c.key for c in reading.rung_zero_components}
    items = []
    for factor in factors_of(reading.ceiling):
        ceiling = [c for c in reading.ceiling_components if c.factor == factor]
        if any(c.intercept for c in ceiling) and not reading.intercept_kept(factor):
            items.append("any random effect for " + reading.group(factor))
            continue
        items += [
            "the random slope of "
            + reading.term_text(c.term["variables"])
            + " for "
            + reading.group(factor)
            for c in ceiling
            if not c.intercept and c.key not in held
        ]
    if not items:
        return []
    return [
        "Rung 0 leaves out "
        + join(items)
        + ", because this design cannot determine every parameter of rung 0 with "
        + ("it added." if len(items) == 1 else "any of them added.")
    ]


def constant_sentences(reading: PlanReading) -> list[str]:
    """The sentences on the slopes that the ceiling lacks because their terms
    are constant within groups, first for terms of one variable and then for
    terms of several. Each sentence covers a set of terms that are constant
    within the same factors whose intercept rung 0 keeps, in the order of its
    first term."""
    kept = [f for f in factors_of(reading.ceiling) if reading.intercept_kept(f)]
    sentences = []
    for several in (False, True):
        sets: dict[tuple[str, ...], list[str]] = {}
        for t in reading.fixed_terms():
            if (len(t["variables"]) > 1) != several:
                continue
            within = tuple(f for f in kept if reading.constant_within(f, t))
            if within:
                sets.setdefault(within, []).append(reading.term_text(t["variables"]))
        for within, names in sets.items():
            groups = join_alternatives(["for " + reading.group(f) for f in within])
            head = (
                "There is no random slope of " + names[0]
                if len(names) == 1
                else "There are no random slopes of " + join(names)
            ) + (" " + groups + ", because the plan ")
            if several:
                sentences.append(
                    head + "gives a random slope only to a term whose variables all vary within"
                    " the groups."
                )
            elif len(names) == 1:
                sentences.append(
                    head
                    + "treats "
                    + names[0]
                    + " as constant within these groups, so the data cannot show whether its"
                    " effect differs between them."
                )
            else:
                sentences.append(
                    head + "treats them as constant within these groups, so the data cannot show"
                    " whether their effects differ between them."
                )
    return sentences


def rung_zero_blocks(reading: PlanReading) -> list[list[str]]:
    """The heading 'Random effects of rung 0', its paragraph, the list of its
    grouping factors and, when any applies, the paragraph of the random
    effects that rung 0 or the ceiling lacks."""
    lead = (
        "The plan starts from the most complex random effects that the design implies: for each"
        " grouping, a random intercept and a random slope of each fixed effect whose variables all"
        " vary within its groups. A random intercept lets "
        + reading.level()
        + " differ between the groups, and a random slope lets the effect of a predictor differ"
        " between them."
    )
    if any(len(t["columns"]) >= 2 for t in reading.rungs[0]["random"]):
        lead += (
            " Where a grouping has several random effects, the model also estimates the"
            " correlations between them, that is, whether groups that differ in one tend to differ"
            " in the others."
        )
    if reading.plan["verdicts"][0]["value"] == "identified":
        lead += " Rung 0 keeps those that the design holds enough information to estimate:"
    else:
        lead += (
            " For this family, the check of the design can show that it holds too little"
            " information to estimate a random effect, but not that it holds enough, so rung 0"
            " keeps those that the check does not rule out:"
        )
    blocks = [
        paragraph("Random effects of rung 0"),
        paragraph(lead),
        item_list(rung_zero_items(reading)),
    ]
    sentences = left_out_sentences(reading) + constant_sentences(reading)
    if sentences:
        blocks.append(paragraph(" ".join(sentences)))
    return blocks


def step_text(reading: PlanReading, k: int) -> str:
    """What rung k changes in the rung before it."""
    step = reading.design["rungs"][k]["step"]
    before, after = reading.rungs[k - 1], reading.rungs[k]
    if step["kind"] == "decorrelate":
        return (
            "the model no longer estimates the correlations between the random effects for "
            + reading.group(step["factor"])
            + ", and treats them as unrelated."
        )
    if step["kind"] == "complex_intercepts":
        # v is the last grouping variable of the complex factor that the rung
        # adds, and the groups are those of its parent. A plan whose step adds
        # none, which validate_plan() does not refuse, takes the rung's first
        # complex factor, or an empty name and the step's factor without one,
        # as the R package does.
        grouping = added_complex_grouping(before, after)
        if grouping:
            v, parent = quote(grouping[-1]), group_phrase(grouping[:-1])
        else:
            v, parent = quote(""), reading.group(step["factor"])
        return (
            "the random slope of "
            + v
            + " for "
            + parent
            + " takes a simpler form, a random intercept for each level of "
            + v
            + " within each group. The effect of "
            + v
            + " can still differ between the groups, but a group that lies above the average at"
            " one level of " + v + " can no longer tend to lie below it at another."
        )
    kept = {c.key for c in components(after)}
    removed = []
    # The intercepts of a complex factor are plural, so that one item takes
    # ' are removed.' when it is theirs.
    plural = False
    for c in components(before):
        if c.key in kept:
            continue
        if c.intercept and complex_factor(c.grouping, before):
            removed.append(
                "the random intercepts for the levels of "
                + quote(c.grouping[-1])
                + " within the groups of "
                + group_phrase(c.grouping[:-1])
            )
            plural = True
        elif c.intercept:
            removed.append("the random intercept for " + reading.group(c.factor))
        else:
            removed.append(
                "the random slope of "
                + reading.term_text(c.term["variables"])
                + " for "
                + reading.group(c.factor)
            )
    single = len(removed) == 1 and not plural
    return join(removed) + (" is removed." if single else " are removed.")


def replacement_text(reading: PlanReading, component: Mapping[str, Any]) -> str:
    """For a protected slope of one variable v that a rung replaces by a
    complex factor, the words that say from which rung it is held as random
    intercepts for the levels of v."""
    variables = list(component["variables"])
    grouping = reading.groupings.get(component["factor"])
    if len(variables) != 1 or grouping is None:
        return ""
    wanted = [*grouping, variables[0]]
    for k in range(1, len(reading.rungs)):
        ir = reading.rungs[k]
        if any(list(t["grouping"]) == wanted and complex_factor(wanted, ir) for t in ir["random"]):
            return (
                ", which rung "
                + str(k)
                + " and the later rungs hold as random intercepts for the levels of "
                + quote(variables[0])
                + " within each group"
            )
    return ""


def protected_text(reading: PlanReading, component: Mapping[str, Any]) -> str:
    """The item of a protected component with the reason that the
    declaration gives for it."""
    group = reading.group(component["factor"])
    reason = component["reason"]
    if reason == "randomisation_unit":
        return (
            "The random intercept for "
            + group
            + ", because the declaration names these groups as the units of a randomised"
            " assignment."
        )
    if reason == "replication_unit":
        return (
            "The random intercept for "
            + group
            + ", because the declaration names these groups as one of the study's units."
        )
    term = reading.term_text([{"variable": v} for v in component["variables"]])
    head = "The random slope of " + term + " for " + group + replacement_text(reading, component)
    if reason == "focal_slope":
        return (
            head
            + ", because the declaration names a focal estimand for "
            + term
            + ", and "
            + term
            + " varies within these groups."
        )
    if reason == "focal_interaction_slope":
        return (
            head + ", because the declaration names a focal estimand for this interaction, and all"
            " of its variables vary within these groups."
        )
    return (
        head
        + ", because the declaration names as a focal estimand an interaction of "
        + term
        + " with one or more variables that do not vary within these groups."
    )


def protected_blocks(reading: PlanReading) -> list[list[str]]:
    """The paragraph of the protected rung, the list of the protected
    components and the paragraph of the stopping rule and the terminal
    state."""
    design = reading.design
    protected = design["protected"]
    count = len(reading.rungs)
    lead = (
        "Rung " + str(count - 1) + ", the simplest model that the plan allows, is the protected"
        " rung."
    )
    if any(c["reason"] in FOCAL_REASONS for c in protected):
        lead += " A focal estimand is a quantity that the study sets out to estimate."
    if len(protected) == 1:
        lead += " No rung removes this random effect:"
    else:
        lead += " No rung removes these random effects:"
    terminal = terminal_sentence(design["terminal"]["state"], reading.rungs[0])
    if count == 1:
        rule_text = "The confirmatory analysis uses rung 0. If it cannot be estimated," + terminal
    else:
        rule = design["rule"]
        parameters = [name + " " + value for name, value in rule["parameters"].items()]
        rule_text = (
            "A rule fixed in advance, "
            + quote(rule["id"])
            + " (version "
            + format_integer(rule["version"])
            + (" with " + join(parameters) if parameters else "")
            + "), chooses the rung for the confirmatory analysis."
            + RULE_SENTENCES[rule["id"]]
            + ("" if rule["id"] == "no_reduction" else " It never moves past the protected rung.")
            + " How well the rule works is known only from simulations until its validation study"
            " has run. If even the protected rung cannot be estimated," + terminal
        )
    return [
        paragraph(lead),
        item_list([protected_text(reading, c) for c in protected]),
        paragraph(rule_text),
    ]


def simpler_models_blocks(reading: PlanReading) -> list[list[str]]:
    """The heading 'Simpler models', the steps of the ladder and the protected
    set with the stopping rule, or what an exploratory ladder means."""
    design = reading.design
    count = len(reading.rungs)
    blocks = [paragraph("Simpler models")]
    if count == 1:
        blocks.append(paragraph("The plan has no simpler model than rung 0."))
    else:
        blocks += [
            paragraph(
                "Each later rung is a simpler model that makes one change to the rung before it, in"
                " an order that the plan fixes before any model is fitted:"
            ),
            item_list(["Rung " + str(k) + ": " + step_text(reading, k) for k in range(1, count)]),
        ]
    if design["ladder"] == "protected":
        return blocks + protected_blocks(reading)
    text = (
        "The declaration names no focal estimand for this model, so"
        if "declaration_hash" in design
        else "The plan was built without a declaration, so"
    )
    if count == 1:
        text += " no random effect is protected."
    else:
        text += (
            " no random effect is protected and no rule chooses between the rungs. The rungs are"
            " simpler models to compare, and every rung keeps the random intercept of each"
            " grouping of rung 0."
        )
    return [*blocks, paragraph(text)]


def engines_text(reading: PlanReading) -> str:
    """The paragraph of the engines: what an engine is, which rungs each
    binding can express and, for an engine left with its default priors,
    that it would use them."""
    bindings = reading.plan["bindings"]
    if not bindings:
        return (
            "The plan records no engine, so it does not say which software can express each rung."
        )
    sentences = [
        "An engine is the software that fits the models, and it can express a rung when it can"
        " fit that model as the plan writes it."
    ]
    label = FAMILY_LABELS[reading.family_name()]
    for entry in bindings:
        binding = entry["binding"]
        name = binding["engine"]["name"]
        head = name + " " + binding["engine"]["version"] + " (" + binding["language"] + ")"
        values = [rung["availability"]["value"] for rung in binding["rungs"]]
        available = [k for k, value in enumerate(values) if value == "available"]
        missing = [k for k, value in enumerate(values) if value != "available"]
        if "function" not in binding:
            sentences.append(
                head + " has no function for the " + label + " family, so it cannot express any"
                " rung."
            )
        elif not missing:
            sentences.append(head + " can express every rung.")
        elif not available:
            sentences.append(head + " cannot express any rung.")
        else:
            sentences.append(
                head
                + " can express "
                + rungs_phrase(available)
                + ", but not "
                + rungs_phrase(missing)
                + "."
            )
        if binding.get("priors") == "engine_defaults":
            sentences.append(
                name
                + " fits models by Bayesian estimation, which needs prior distributions for the"
                " parameters. The plan records none, so " + name + " would use its default priors."
            )
    sentences.append("Whether the data can estimate a model is known only when it is fitted.")
    return " ".join(sentences)
