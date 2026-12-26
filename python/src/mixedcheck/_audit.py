"""The entry point of Stream B: :func:`audit` runs the checks of the registry on
the design of a model and returns a results object (03-execution-plan.md, M2,
and docs/spec/documents.md, Results document)."""

from __future__ import annotations

import math
import os
import platform
import unicodedata
import warnings
from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from typing import TYPE_CHECKING, Any

from mixedcheck._checks import (
    TIERS,
    Run,
    agreement_fraction,
    assignment_elements,
    declaration_inferred,
    declared_role_columns,
    declared_units,
    document_finding,
    new_run,
    order_findings,
    outcome_reads_logged,
    pooled_constancy,
    resolve_finding_classes,
    run_checks,
    unit_label_columns,
)
from mixedcheck._commitments import (
    RunData,
    data_commitments,
    observation_key_columns,
    outcome_commitment,
    run_data,
)
from mixedcheck._declaration import path_pointer, validate_declaration
from mixedcheck._design import (
    analysis_rows,
    check_labels,
    design_build,
    design_model,
    design_response,
)
from mixedcheck._errors import MixedcheckError, display_text, raise_issue
from mixedcheck._formula_ir import (
    ModelTable,
    _check_coding_argument,
    build_formula_ir,
    coding_input,
    input_string,
)
from mixedcheck._hash import commitment_key_bytes, commitment_key_id, random_key_bytes
from mixedcheck._json_read import parse_json_bytes
from mixedcheck._json_write import canonical_bytes, canonical_hash
from mixedcheck._numbers import format_number
from mixedcheck._privacy import privacy_filter
from mixedcheck._registry import registry_document, registry_entries_by_id, registry_hash
from mixedcheck._results import Results
from mixedcheck._schema import term_variables
from mixedcheck._times import run_time, utc_timestamp
from mixedcheck._unicode import comparison_form, sort_identifiers
from mixedcheck._vendored import spec_versions
from mixedcheck._version import __version__

if TYPE_CHECKING:
    import pandas

# The family names that audit() accepts, in the order that E7008 lists them.
FAMILY_NAMES = (
    "gaussian",
    "binomial",
    "poisson",
    "negative_binomial",
    "beta",
    "gamma",
    "inverse_gaussian",
    "cumulative",
)


def audit(
    data: pandas.DataFrame | str | os.PathLike[str],
    formula: str,
    declaration: Any = None,
    family: str | None = None,
    coding: Mapping[str, Mapping[str, Any]] | None = None,
    weights: str | None = None,
    sample_columns: Sequence[str] | None = None,
    outcome_access: str = "T0",
    reason: str | None = None,
    exploratory: bool = False,
    outcome_seen: bool | None = None,
    privacy: str = "shareable",
    key: str | None = None,
    plan: Any = None,
) -> Results:
    """Audit the design of a mixed-effects model.

    Runs the checks of the registry on the design of a model before it is
    fitted and returns a results object. The checks of tier T0 read the table
    and the design sample and never the outcome. The checks of tier T1 read
    the outcome marginally or by grouping factor and run only when
    ``outcome_access`` asks for them with a reason. The exploratory check of
    tier T2 relates the outcome to the predictors by linear programs, which
    scipy's HiGHS solves. The access log of the results document records every
    access to the outcome with a keyed commitment to the column read.

    The check of tier T2, outcome.separation, solves two linear programs over
    every observation and, when it finds separation, two more for each kept
    fixed-effects column. Limits on the size of these programs, which grows
    with the observations and the kept columns, bound its time. Beyond the
    parameter max_size of its registry entry, the check is not available,
    and beyond max_bound_programs or max_bound_size, its finding leaves out
    the bounds of the coefficients and the columns involved.

    A run takes these 14 steps in order and stops at the first that fails:

    1. the arguments
    2. the declaration
    3. the data
    4. the columns that the declaration names
    5. the IR
    6. the columns that the outcome-blind checks may read
    7. the family class
    8. the design sample, with X and Z
    9. at T1 and T2, the analysis sample, with the response
    10. the checks
    11. the order of the findings
    12. the privacy filter
    13. the access log
    14. the inputs of the document.

    The data are converted as :func:`formula_ir` converts them, after the
    missing values that the declaration's table block lists are applied to a
    DataFrame. Every column of the data, the outcome included, must hold
    numbers, strings or booleans, since the whole table is converted before
    any check runs.

    The family class decides which checks apply. 'gaussian' gives the class
    'gaussian', 'binomial' the class 'binomial' when the response has a trials
    column and 'bernoulli' otherwise, 'poisson' and 'negative_binomial' the
    class 'poisson', and 'beta', 'gamma', 'inverse_gaussian' and 'cumulative'
    the class 'other'. Without a family, a run with a plan takes the family of
    the plan, and the class otherwise follows the measurement level that the
    declaration gives the response: 'binary' gives 'bernoulli', 'binomial'
    gives 'binomial', 'count' gives 'poisson', 'ordinal' gives 'other', and any
    other level, or none, gives 'gaussian'.

    The times of the run are UTC times truncated to whole seconds. When the
    environment variable MIXEDCHECK_TIME is set to a whole number of seconds
    since 1970-01-01T00:00:00Z, written as one or more of the ASCII digits 0 to
    9 and nothing else, every time of the run is that time instead, so that a
    run can be repeated byte for byte.

    Shareable mode, the default, passes the findings through the privacy
    filter of the `privacy specification
    <https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md>`_.
    It writes as null, with the reason privacy_suppressed and the rule that
    applied, the values that could disclose a person's data. These are counts
    of persons below the minimum count of the registry, values of findings
    with too few contributors or dominated by their largest contributors,
    values that would give back a suppressed one by a sum, difference or
    ratio, minima and maxima, and quantiles of too few values. They also
    include any value from which a reader could infer a suppressed value that
    depends on the outcome. A finding of an outcome check whose decision rests
    on a suppressed count is suppressed as a whole, messages are rendered from
    the written values and labels of grouping factors are replaced by
    pseudonyms, which the sidecar maps back to them. The names of columns and
    the levels of categorical predictors are written as they are, so a column
    whose values name people should be coded before the run. Internal mode
    writes every value, and its documents must stay on the analyst's machine.

    Each finding has the member ``status``, whose fields each hold a
    ``value``. ``availability`` is 'available' when the check ran and
    'not_available' when it did not, with a ``reason`` such as
    'package_missing', 'declaration_missing', 'too_large' or
    'privacy_suppressed'. A finding that is not available has no other field.
    ``finding`` is 'consistent' when the check found no departure,
    'detectable_inconsequential' when it found one below the threshold of
    consequence of its registry entry and 'consequential' when the departure
    reaches that threshold. ``assessability`` is 'adequate' when the check can
    detect what it looks for in this design, 'weak' when it can with reduced
    power and 'not_assessable' when it cannot. ``threshold_proximity`` is
    'near_threshold' when a statistic lies within the registry's proximity
    band of a threshold and 'clear' otherwise. ``validation`` is 'descriptive'
    for every finding of registry 0.1.0, whose thresholds come from the
    literature, from lme4 or from convention and have not been validated. A
    rule that uses such a threshold grades a finding
    'detectable_inconsequential' at most. A 'consequential' finding of this
    release therefore rests on a rule without a threshold, which states an
    exact fact of the design or of the data, such as 0 design degrees of
    freedom. Printing a results object shows one line for each finding, with
    its check, its scope and either its finding and message or the reason it
    is not available, and ``results.document["findings"]`` holds every field.
    `The checks of an audit <https://pablobernabeu.github.io/mixedcheck/python/checks/>`_
    lists every check of the registry and explains what its findings mean.

    Args:
        data: A pandas DataFrame, whose columns hold numbers, strings or
            booleans as :func:`formula_ir` reads them, or the path of a CSV
            file, which :func:`read_table` reads with the declaration.
        formula: The formula, as a str, such as
            ``"rt ~ cond + (1 + cond | subject)"``.
        declaration: ``None``, or a declaration as :func:`validate_declaration`
            accepts it: the path of a JSON or YAML file or a dict.
        family: ``None``, or the name of the family of the model that will be
            fitted: 'gaussian', 'binomial', 'poisson', 'negative_binomial',
            'beta', 'gamma', 'inverse_gaussian' or 'cumulative'. ``None``
            takes the family of ``plan``, when there is one.
        coding: The coding argument of :func:`formula_ir`.
        weights: The weights column of :func:`formula_ir`.
        sample_columns: The sample columns of :func:`formula_ir`.
        outcome_access: The highest tier of checks to run: 'T0', 'T1' or 'T2'.
        reason: The reason for reading the outcome, a text of 1 to 4000
            characters without control characters, which the access log
            records as given. It is required at T1 and T2 and refused at T0.
        exploratory: Whether the run is exploratory, which T2 requires.
        outcome_seen: ``None``, ``True`` or ``False``: whether the outcome had been
            seen before the run, as for secondary data. ``None`` takes
            ``/provenance/outcome_seen`` of the declaration, when it has one,
            and a value that differs from it is refused.
        privacy: 'shareable' or 'internal'. Only an explicit 'internal' skips
            the privacy filter.
        key: ``None``, or the commitment key of the run as 64 lower-case
            hexadecimal digits. Without it, the run creates a key as
            :func:`new_commitment_key` does.
        plan: ``None``, or the frozen plan that the run belongs to, as
            :func:`validate_plan` accepts it. The run's declaration hash must
            equal the plan's. Its IR, without the constant of each 'mean'
            centring, must be the IR of a rung, which the formula of that rung
            in :func:`preregistration_text` gives, and its family must be the
            plan's. For a plan with weights, the run also needs the argument
            ``weights`` set to the column that the text names, since no formula
            writes the weights. The run takes the coding of the ceiling of the
            plan, with any members that ``coding`` gives in place of the plan's
            own, so that its factors are frozen. Without ``sample_columns``, it
            also takes the sample columns of the ceiling, so that its design
            sample is the plan's. The access log then records the plan, and
            accesses at T1 and T2 have the mode 'planned', not 'exploratory'.

    Returns:
        A :class:`Results` object with the attributes ``document``, the
        results document in the form that :func:`read_json_strict` returns in
        the data profile, and ``sidecar``, the internal sidecar without
        ``results_hash``: its version, the commitment key of the run and the
        pseudonyms. The document has the members ``results_version``,
        ``created``, ``stream``, ``versions``, ``software``, ``privacy``,
        ``inputs``, ``access_log`` and ``findings``, as the `results
        specification
        <https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md#results-document>`_
        defines them. Each finding has the members ``check``,
        ``check_version``, ``tier``, ``scope`` and ``status`` and, when it is
        available, ``message``, ``statistics`` and ``support``. Printing the
        object shows the banner of its privacy mode, for an internal document
        of a run at T1 or T2 with a finding on the analysis sample the rows of
        the design sample and of the analysis sample, and one line for each
        finding. :func:`write_results` writes it.

    Raises:
        MixedcheckError: A run that cannot proceed, whose ``issues`` hold one
            issue, from the first step that fails:

            - E7008 for a family that is not accepted.
            - E7009 for an access at T1 or T2 without a valid reason or with a
              formula without a response, or at T2 without the exploratory
              mode.
            - E1311 for a key of the wrong form, and E1316 when no secure
              source of random bytes is available to create a key.
            - The error of :func:`validate_declaration` or :func:`read_table`.
            - E5012 for a value of a DataFrame that is not one of the declared
              categories of its field, whether or not the formula reads its
              column.
            - E5011 for a column that the declaration names and the data lack,
              a field of its table block included.
            - The error of :func:`formula_ir`.
            - E6069 for a predictor, grouping variable, offset, weights column,
              sample column, column of the observation key, column of a
              declared unit or assigned column that is the response, holds its
              trials or is declared an outcome or derived from one.
            - E7007 for a design sample, or at T1 and T2 an analysis sample,
              without rows.
            - The errors of :func:`design_matrices` for the values that the
              samples read.

            A plan that is not valid gives the error of :func:`validate_plan`,
            and a run that does not belong to its plan gives E7310.
        TypeError: An argument of the wrong type.
        ValueError: An argument with a value that is not accepted, such as a
            reason at T0 or an ``outcome_seen`` that differs from the
            declaration, data whose columns cannot be read, such as datetime
            columns, or an invalid MIXEDCHECK_TIME.

    Examples:
        >>> # Fixture Z08 of the pathology zoo: classes randomised within
        >>> # schools, with a formula that leaves out the class.
        >>> fixture = pathology_zoo("Z08")
        >>> key = bytes(range(32)).hex()
        >>> results = audit(fixture["data"], fixture["formula"], fixture["declaration"], key=key)
        >>> results.document["privacy"]["mode"]
        'shareable'
        >>> [f["message"]["id"] for f in results.document["findings"]
        ...  if f["check"] == "assignment.unit_in_random_part"]
        ['unit_missing']
        >>> # The quantile rule hides the size of the smallest school.
        >>> [f["statistics"]["smallest"]["availability"]["detail"]
        ...  for f in results.document["findings"] if f["check"] == "structure.cluster_sizes"]
        ['quantile']
        >>> # Internal mode writes every value.
        >>> results = audit(
        ...     fixture["data"], fixture["formula"], fixture["declaration"], privacy="internal",
        ...     key=key,
        ... )
        >>> [f["statistics"]["smallest"]["value"] for f in results.document["findings"]
        ...  if f["check"] == "structure.cluster_sizes"]
        [60]
        >>> # A family that audit() does not accept.
        >>> try:
        ...     audit(fixture["data"], "y ~ arm", family="logit", privacy="internal")
        ... except MixedcheckError as err:
        ...     print(err.issues[0]["code"])
        E7008
        >>> # Fixture Z24: a binary accuracy that one condition separates. A
        >>> # run at T2 relates the outcome to the predictors, so it needs a
        >>> # reason and the exploratory mode. The shareable default withholds
        >>> # the finding of outcome.separation as a whole, and internal mode
        >>> # shows it.
        >>> fixture = pathology_zoo("Z24")
        >>> results = audit(
        ...     fixture["data"], fixture["formula"], fixture["declaration"],
        ...     outcome_access="T2", exploratory=True,
        ...     reason="Check whether a condition predicts the accuracy perfectly.",
        ...     privacy="internal", key=key,
        ... )
        >>> [f["status"]["finding"]["value"] for f in results.document["findings"]
        ...  if f["check"] == "outcome.separation"]
        ['consequential']
    """
    # Step 1: the arguments, with the coding, sample columns and family of the
    # plan when the caller gives a plan and not them.
    if plan is not None:
        from mixedcheck._plan_validate import validate_plan

        plan = validate_plan(plan)
        coding = merged_coding(plan_coding(plan), coding)
        if sample_columns is None:
            sample_columns = plan_sample_columns(plan)
        if family is None:
            family = plan["design"]["family"]["name"]
    arguments = audit_arguments(
        data,
        formula,
        family,
        coding,
        weights,
        sample_columns,
        outcome_access,
        reason,
        exploratory,
        outcome_seen,
        privacy,
        key,
    )
    arguments.planned = plan is not None
    tier = arguments.tier
    # Step 2: the declaration, validated again as a minimal declaration.
    minimal: bool | None = None
    if declaration is not None:
        declaration = validate_declaration(declaration)
        try:
            validate_declaration(declaration, minimal=True)
            minimal = True
        except MixedcheckError:
            minimal = False
    seen = audit_outcome_seen(arguments.outcome_seen, declaration)
    # Step 3: the data.
    data_read = run_data(data, declaration)
    table = data_read.table
    # Step 4: the columns that the declaration names.
    declared_columns_present(declaration, table.keys)
    check_declared_labels(declaration, table)
    check_observation_unit(declaration, table)
    check_declared_levels(declaration, table)
    # Step 5: the IR, and a response for an access to the outcome.
    ir = build_formula_ir(
        arguments.formula,
        declaration,
        table,
        arguments.coding,
        arguments.weights,
        arguments.sample_columns,
    )
    if tier != "T0" and "response" not in ir:
        raise_issue("E7009", {"tier": tier, "requirement": "a formula with a response"})
    # Step 6: the columns that the outcome-blind checks may read, and the
    # run's declaration and IR against the plan.
    outcome_blind_columns(ir, declaration)
    if plan is not None:
        plan_run_belongs(plan, declaration, ir, arguments.family)
    # Step 7: the family class.
    family_class = audit_family_class(arguments.family, ir, declaration)
    # Step 8: the design sample, X and Z, without the response.
    model = design_model(ir, table, analysis=False)
    if len(model.design) == 0:
        raise_issue("E7007", {"sample": "design"})
    built = design_build(ir, model, table)
    run = new_run(declaration, table, ir, family_class, tier, model, built)
    # Step 9: at T1 and T2, the analysis sample and the response.
    if tier != "T0":
        analysis = analysis_rows(ir, table, model.design, model.column)
        if len(analysis) == 0:
            raise_issue("E7007", {"sample": "analysis"})
        check_measured_as_numbers(ir, declaration, table)
        response, trials = design_response(ir, model, table, analysis)
        run.analysis = analysis
        run.response = response
        run.trials = trials
    # Steps 10 and 11: the checks, the resolution of by_unit counts and the
    # order of the findings.
    checked = run_checks(run)
    findings = order_findings([resolve_finding_classes(run, f) for f in checked.findings])
    # Step 12: the privacy filter.
    pseudonyms: list[dict[str, Any]] = []
    if arguments.privacy == "shareable":
        findings, pseudonyms = privacy_filter(run, findings, arguments.key)
    # Step 13: the access log.
    access_log: dict[str, Any] = {
        "entries": access_log_entries(run, arguments, checked.times, data_read, declaration)
    }
    if plan is not None:
        access_log["plan"] = {
            "design_plan_hash": plan["design_plan_hash"],
            "outcome_access": plan["outcome_access"],
        }
    if seen is not None:
        access_log["outcome_seen"] = seen
    # Step 14: the inputs and the time of creation.
    response_column = ir["response"]["variable"] if "response" in ir else None
    inputs: dict[str, Any] = {"registry_hash": registry_hash()}
    if declaration is not None:
        inputs["declaration"] = {
            "hash": canonical_hash(declaration, "hashable"),
            "vocabulary": declaration["vocabulary"],
            "draft": "inferred" in declaration.get("provenance", {}),
            "minimal": minimal,
        }
    # A shareable document hashes the IR without the constants of its 'mean'
    # centrings, which are means over the design sample (documents.md, inputs).
    hashed = ir_without_means(ir) if arguments.privacy == "shareable" else ir
    # The schema refuses the tabs and line breaks that a formula may hold as
    # white space, and no quoted name holds one (E6004), so each is written as
    # a space, which leaves the IR as it is.
    inputs["model"] = {
        "formula": arguments.formula.translate({9: " ", 10: " ", 13: " "}),
        "family_class": family_class,
        "ir_hash": canonical_hash(hashed, "hashable"),
    }
    inputs["data"] = data_commitments(data_read, declaration, response_column, arguments.key)

    document = {
        "results_version": "0.1.0",
        "created": utc_timestamp(run_time()),
        "stream": "B",
        "versions": {"package": __version__, **spec_versions()},
        "software": audit_software(run),
        "privacy": audit_privacy(run, arguments.privacy),
        "inputs": inputs,
        "access_log": access_log,
        "findings": [document_finding(finding) for finding in findings],
    }
    document = parse_json_bytes(canonical_bytes(document, "data"), "data")
    sidecar = {
        "sidecar_version": "0.1.0",
        "keys": [
            {
                "created": arguments.key_created,
                "key": arguments.key,
                "key_id": commitment_key_id(arguments.key),
            }
        ],
        "pseudonyms": pseudonyms,
    }
    return Results(document, sidecar)


# --- Arguments ------------------------------------------------------------------


@dataclass
class AuditArguments:
    """The arguments of a run that later steps use, after step 1, with the key
    and the time of its creation."""

    formula: str
    family: str | None
    coding: Any
    weights: str | None
    sample_columns: list[str]
    tier: str
    reason: str | None
    outcome_seen: bool | None
    privacy: str
    key: str
    key_created: str
    planned: bool = False


def audit_arguments(
    data: Any,
    formula: Any,
    family: Any,
    coding: Any,
    weights: Any,
    sample_columns: Any,
    outcome_access: Any,
    reason: Any,
    exploratory: Any,
    outcome_seen: Any,
    privacy: Any,
    key: Any,
) -> AuditArguments:
    """Step 1: the arguments, checked for their types with ordinary errors,
    then E7008, E7009 for the reason and for T2 without the exploratory mode,
    and E1311 or E1316 for the key. Strings cross the input boundary."""
    import pandas as pd

    if not isinstance(data, pd.DataFrame | str | os.PathLike):
        raise TypeError("'data' must be a pandas DataFrame or the path of a CSV file.")
    if not isinstance(formula, str):
        raise TypeError("'formula' must be a str.")
    if family is not None and not isinstance(family, str):
        raise TypeError("'family' must be None or a str.")
    _check_coding_argument(coding)
    if weights is not None and not isinstance(weights, str):
        raise TypeError("'weights' must be None or a column name.")
    if sample_columns is not None and (
        isinstance(sample_columns, str)
        or not isinstance(sample_columns, Sequence)
        or not all(isinstance(name, str) for name in sample_columns)
    ):
        raise TypeError("'sample_columns' must be None or a list of column names.")
    if not isinstance(outcome_access, str):
        raise TypeError("'outcome_access' must be 'T0', 'T1' or 'T2'.")
    if outcome_access not in TIERS:
        raise ValueError("'outcome_access' must be 'T0', 'T1' or 'T2'.")
    if reason is not None and not isinstance(reason, str):
        raise TypeError("'reason' must be None or a str.")
    if outcome_access == "T0" and reason is not None:
        raise ValueError("'reason' is given only for outcome access at T1 or T2.")
    if not isinstance(exploratory, bool):
        raise TypeError("'exploratory' must be True or False.")
    if outcome_seen is not None and not isinstance(outcome_seen, bool):
        raise TypeError("'outcome_seen' must be None, True or False.")
    if not isinstance(privacy, str):
        raise TypeError("'privacy' must be 'shareable' or 'internal'.")
    if privacy not in ("shareable", "internal"):
        raise ValueError("'privacy' must be 'shareable' or 'internal'.")
    if key is not None and not isinstance(key, str):
        raise TypeError("'key' must be None or a str.")
    input_string(formula, ["formula"])
    if weights is not None:
        input_string(weights, ["weights"])
    names = list(sample_columns or [])
    for i, name in enumerate(names):
        input_string(name, ["sample_columns", str(i)])
    coding_value = coding_input(coding)
    if family is not None and family not in FAMILY_NAMES:
        raise_issue(
            "E7008",
            {"name": input_string(family, ["family"]), "expected": list(FAMILY_NAMES)},
        )
    if outcome_access != "T0":
        valid = False
        if reason is not None:
            input_string(reason, ["reason"])
            valid = 1 <= len(reason) <= 4000 and not any(
                ord(char) <= 0x1F or ord(char) == 0x7F for char in reason
            )
        if not valid:
            raise_issue(
                "E7009",
                {
                    "tier": outcome_access,
                    "requirement": "a reason of 1 to 4000 characters without control characters",
                },
            )
        if outcome_access == "T2" and not exploratory:
            raise_issue("E7009", {"tier": outcome_access, "requirement": "the exploratory mode"})
    key_created = utc_timestamp(run_time())
    if key is None:
        key = random_key_bytes().hex()
    else:
        commitment_key_bytes(key)
    return AuditArguments(
        formula=formula,
        family=family,
        coding=coding_value,
        weights=weights,
        sample_columns=names,
        tier=outcome_access,
        reason=reason,
        outcome_seen=outcome_seen,
        privacy=privacy,
        key=key,
        key_created=key_created,
    )


def audit_outcome_seen(argument: bool | None, declaration: Any) -> bool | None:
    """The attestation of the access log: the argument, or
    /provenance/outcome_seen of the declaration when the argument is None. The
    two must agree when both are given."""
    declared = None
    if isinstance(declaration, dict):
        declared = declaration.get("provenance", {}).get("outcome_seen")
    if argument is not None and declared is not None and argument != declared:
        raise ValueError("'outcome_seen' differs from /provenance/outcome_seen of the declaration.")
    return argument if argument is not None else declared


# --- Declaration and data ---------------------------------------------------------


def declared_column_places(declaration: Any) -> list[tuple[str, str]]:
    """The columns that a declaration names, with their pointers, in the order
    of the places that E2007 lists (declarations.md, Stage 4): unit columns,
    crossing lists, the observation key, the time column, assigned columns,
    the keys of variables, derived_from, trials, exposure columns, the
    outcomes of estimands, the primary key, the unique keys and the variables
    of estimand terms, and then the fields of the table block, each place in
    the order of its entries and the keys of variables in code-point order."""
    if not isinstance(declaration, dict):
        return []
    places: list[tuple[str, str]] = []

    def add(name: Any, *tokens: Any) -> None:
        if name is not None:
            places.append((name, path_pointer(*tokens)))

    for i, unit in enumerate(declaration.get("units", [])):
        for j, column in enumerate(unit.get("columns", [])):
            add(column, "units", i, "columns", j)
    for i, crossing in enumerate(declaration.get("crossings", [])):
        add(crossing.get("list"), "crossings", i, "list")
    observation = declaration.get("observation", {})
    for j, column in enumerate(observation.get("key", [])):
        add(column, "observation", "key", j)
    add(observation.get("time", {}).get("column"), "observation", "time", "column")
    for i, entry in enumerate(declaration.get("assignment", [])):
        add(entry.get("column"), "assignment", i, "column")
    variables = declaration.get("variables", {})
    ordered = sorted(variables)
    for name in ordered:
        add(name, "variables", name)
    for name in ordered:
        for j, column in enumerate(variables[name].get("derived_from", [])):
            add(column, "variables", name, "derived_from", j)
    for name in ordered:
        add(variables[name].get("trials"), "variables", name, "trials")
    for name in ordered:
        add(
            variables[name].get("exposure", {}).get("column"),
            "variables",
            name,
            "exposure",
            "column",
        )
    estimands = declaration.get("estimands", [])
    for i, estimand in enumerate(estimands):
        add(estimand.get("outcome"), "estimands", i, "outcome")
    table = declaration.get("table", {})
    for j, column in enumerate(table.get("primaryKey", [])):
        add(column, "table", "primaryKey", j)
    for i, unique in enumerate(table.get("uniqueKeys", [])):
        for j, column in enumerate(unique):
            add(column, "table", "uniqueKeys", i, j)
    for i, estimand in enumerate(estimands):
        if "term" in estimand:
            for name in dict.fromkeys(term_variables(estimand["term"])):
                add(name, "estimands", i, "term")
    for i, field in enumerate(table.get("fields", [])):
        add(field["name"], "table", "fields", i, "name")
    return places


def declared_columns_present(declaration: Any, keys: Sequence[str]) -> None:
    """Step 4: E5011 for the first column that the declaration names and the
    data lack, compared after NFC, whatever the table block."""
    present = set(keys)
    for name, pointer in declared_column_places(declaration):
        if comparison_form(name) not in present:
            raise_issue("E5011", {"column": name}, pointer=pointer)


def check_declared_labels(declaration: Any, table: ModelTable) -> None:
    """The labels of the declared units and of the observation key, as
    check_labels() requires them, whether or not the formula reads them."""
    columns = [c for unit in declared_units(declaration).values() for c in unit["columns"]]
    columns += observation_key_columns(declaration)
    for key in dict.fromkeys(comparison_form(c) for c in columns):
        check_labels(table, key, table.keys.index(key))


def check_measured_as_numbers(ir: Mapping[str, Any], declaration: Any, table: ModelTable) -> None:
    """The message for a response whose declared measurement needs numbers while
    its column holds something else (declarations.md, variables), as text such
    as 'NA' among the numbers of a file makes it do. A count is refused with a
    ValueError, since outcome.zero_shares would report no zeros. The other
    measurements give a warning, which for a bounded score says that
    outcome.boundary_shares has nothing to count."""
    measurement = response_measurement(ir, declaration)
    if measurement not in ("continuous", "count", "bounded_score", "positive_duration"):
        return
    name = ir["response"]["variable"]
    kind = table.types[table.keys.index(name)]
    if kind == "number":
        check_measured_range(name, measurement, declaration, table)
        return
    held = {"string": "strings", "boolean": "booleans"}[kind]
    advice = (
        " Text such as 'NA' among the numbers of a file turns the whole column into strings."
        if kind == "string"
        else ""
    )
    effect = ""
    if measurement == "bounded_score":
        effect = ", so no check counts the scores at its bounds"
    text = (
        f"The column '{display_text(name)}' of 'data' holds {held}, and its declared measurement "
        f"'{measurement}' needs numbers{effect}.{advice}"
    )
    if measurement == "count":
        raise ValueError(text)
    warnings.warn(text, stacklevel=3)


def check_measured_range(
    variable: str, measurement: str, declaration: Any, table: ModelTable
) -> None:
    """A warning for an outcome of numbers that its declared measurement rules
    out: a count that is negative or not whole, and a score outside its bounds.
    The checks of zeros and bounds count only the values that they name, so
    that their shares say nothing of the others."""
    import numpy as np

    values = table.values[table.keys.index(variable)]
    values = values[np.isfinite(values)]
    name = next(k for k in declaration["variables"] if comparison_form(k) == variable)
    bounds = declaration["variables"][name].get("bounds")
    if declaration_inferred(declaration, path_pointer("variables", name, "bounds")):
        bounds = None
    text = None
    if measurement == "count" and bool(((values < 0) | (values != np.floor(values))).any()):
        text = "numbers that are negative or not whole, and its declared measurement is 'count'"
    elif measurement == "bounded_score" and bounds is not None:
        low, high = float(bounds[0]), float(bounds[1])
        if bool(((values < low) | (values > high)).any()):
            text = (
                f"scores outside its declared bounds, {format_number(low)} and "
                f"{format_number(high)}"
            )
    if text is not None:
        warnings.warn(
            f"The column '{display_text(variable)}' of 'data' holds {text}, so its declaration "
            "or its values need correcting.",
            stacklevel=4,
        )


def check_observation_unit(declaration: Any, table: ModelTable) -> None:
    """A warning for a declared unit of observation of which some member has
    two rows or more, although each row is then one member (declarations.md,
    observation)."""
    unit = observation_unit(declaration)
    if unit is not None and not unit_of_rows(declaration, table, unit):
        warnings.warn(
            f"The declaration gives '{display_text(unit)}' as the unit of observation, so that "
            "each row is one member of it, but some members have several rows. Name the unit "
            "whose members the rows are, or leave the unit of observation out.",
            stacklevel=3,
        )


def observation_unit(declaration: Any) -> str | None:
    """The name of the declared observation unit, or None when there is none or
    it counts as absent."""
    if not isinstance(declaration, dict):
        return None
    unit = declaration.get("observation", {}).get("unit")
    if unit is None or unit not in declared_units(declaration):
        return None
    pointers = ("/observation", "/observation/unit")
    if any(declaration_inferred(declaration, pointer) for pointer in pointers):
        return None
    return str(unit)


def unit_of_rows(declaration: Any, table: ModelTable, unit: str) -> bool:
    """Whether no two rows of a table belong to one member of a declared unit."""
    codes = list(label_rows(table, unit_label_columns(declaration, unit)).values())
    return len(set(codes)) == len(codes)


def label_rows(table: ModelTable, columns: Sequence[str]) -> dict[int, int]:
    """The rows of a table that hold a value in each of the columns given by
    their comparison forms, each with a code of the combination of these
    values."""
    at = [table.keys.index(column) for column in columns]
    held = []
    for j in at:
        values = table.values[j].tolist()
        if table.types[j] == "string":
            values = [None if v is None else comparison_form(v) for v in values]
        elif table.types[j] == "number":
            # One object for every NaN, since NaN equals NaN here (registry.md,
            # Terms) and a dictionary compares its keys by identity first.
            values = [math.nan if v != v else v for v in values]
        held.append(values)
    codes: dict[tuple[Any, ...], int] = {}
    found = {}
    for row in range(table.rows):
        if not any(table.missing[j][row] for j in at):
            key = tuple(values[row] for values in held)
            found[row] = codes.setdefault(key, len(codes))
    return found


@dataclass
class DeclaredLevel:
    column: str
    level: str
    unit: str


def declared_levels(declaration: Any) -> list[DeclaredLevel]:
    """The declared levels of the assignments that do not count as absent, each
    with the comparison form of its column and the name of its unit."""
    if not isinstance(declaration, dict):
        return []
    assignment = declaration.get("assignment", [])
    found = []
    for element in assignment_elements(declaration):
        i = next(k for k, a in enumerate(assignment) if a["column"] == element["column"])
        level = assignment[i].get("level")
        if level is None or declaration_inferred(
            declaration, path_pointer("assignment", i, "level")
        ):
            continue
        found.append(DeclaredLevel(comparison_form(element["column"]), level, element["unit"]))
    return found


def check_declared_levels(declaration: Any, table: ModelTable, plan: bool = False) -> None:
    """A warning for each declared level of an assignment that the data
    contradict. The level 'within_unit' is contradicted when no member of the
    unit has two values, and leaves the checks of the assignment out. The level
    'between_unit' is contradicted when the column varies within the members by
    the rule of structure.within_between. audit() reports that case as a
    finding of assignment.constant_within_unit, and a plan has only this
    warning."""
    import numpy as np

    agreement = agreement_fraction(registry_entries_by_id()["structure.within_between"])
    for level in declared_levels(declaration):
        unit = label_rows(table, unit_label_columns(declaration, level.unit))
        column = label_rows(table, [level.column])
        both = [row for row in unit if row in column]
        groups = np.array([unit[row] for row in both], dtype=np.int64)
        values = np.array([column[row] for row in both], dtype=np.int64)
        if len(np.unique(groups)) == len(groups):
            continue
        found = pooled_constancy(groups, values, agreement)
        text = None
        if level.level == "within_unit" and found.exact:
            text = (
                "each member has one value of it in the data. The level 'between_unit' describes "
                "such an assignment, and only that level has checks."
            )
        elif plan and level.level == "between_unit" and not found.constant:
            text = (
                "it varies within the members in the data. The plan follows the declaration and "
                "has no random slope of it for that unit. Correct the level or the data."
            )
        if text is not None:
            warnings.warn(
                f"The declaration gives the assignment of '{display_text(level.column)}' to "
                f"'{display_text(level.unit)}' the level '{level.level}', but {text}",
                stacklevel=3,
            )


def outcome_blind_columns(ir: dict[str, Any], declaration: Any) -> None:
    """Step 6: E6069 for the first column that the outcome-blind checks would
    read and that is the response, its trials column or a column that the
    declaration gives the role outcome or outcome_derived (registry.md, Tier
    and inputs). The columns come in this order: the predictors in code-point
    order, the grouping variables in the order of the IR, the offsets, the
    weights, the sample columns of the IR, the key in its declared order, the
    columns of the declared units and the assigned columns, each block in its
    declared order and leaving out what counts as absent."""
    refused = set(declared_role_columns(declaration, ("outcome", "outcome_derived")))
    response = ir.get("response")
    if response is not None:
        refused.add(response["variable"])
        if "trials" in response:
            refused.add(response["trials"])
    if not refused:
        return
    given = (
        sort_identifiers(ir["predictors"])
        + [key for term in ir["random"] for key in term["grouping"]]
        + [o["variable"] for o in ir["offsets"]]
        + ([ir["weights"]["variable"]] if "weights" in ir else [])
        + list(ir.get("sample_columns", []))
        + observation_key_columns(declaration)
        + [column for unit in declared_units(declaration).values() for column in unit["columns"]]
        + [entry["column"] for entry in assignment_elements(declaration)]
    )
    for column in given:
        if comparison_form(column) in refused:
            raise_issue("E6069", {"column": column})


def audit_family_class(family: str | None, ir: dict[str, Any], declaration: Any) -> str:
    """Step 7: the family class (registry.md, Family classes)."""
    if family is not None:
        if family == "gaussian":
            return "gaussian"
        if family == "binomial":
            return "binomial" if "trials" in ir.get("response", {}) else "bernoulli"
        if family in ("poisson", "negative_binomial"):
            return "poisson"
        return "other"
    return {
        "binary": "bernoulli",
        "binomial": "binomial",
        "count": "poisson",
        "ordinal": "other",
    }.get(response_measurement(ir, declaration) or "", "gaussian")


def response_measurement(ir: Mapping[str, Any], declaration: Any) -> str | None:
    """The measurement level that the declaration gives the response of an IR,
    or None without a response, without a declared level or for a level that
    counts as absent because it was inferred. The family class of an audit
    and the family of a plan follow it when no family is given."""
    response = ir.get("response")
    if response is None or not isinstance(declaration, dict):
        return None
    for name, entry in declaration.get("variables", {}).items():
        if comparison_form(name) == response["variable"]:
            pointer = path_pointer("variables", name, "measurement")
            if declaration_inferred(declaration, pointer):
                return None
            measurement = entry.get("measurement")
            return measurement if isinstance(measurement, str) else None
    return None


# --- The plan ----------------------------------------------------------------------


def plan_coding(plan: Mapping[str, Any]) -> dict[str, dict[str, Any]]:
    """The coding of the ceiling of a plan as a coding argument: the contrast
    and reference level of each categorical predictor, frozen, and the
    centring of each numeric one, with its significant digits or value."""
    coding: dict[str, dict[str, Any]] = {}
    for name, p in plan["ceiling"]["ir"]["predictors"].items():
        if p["kind"] == "categorical":
            coding[name] = {"contrast": p["contrast"], "reference": p["reference"], "frozen": True}
            continue
        centring = p["centring"]
        if centring["rule"] == "mean":
            digits = centring.get("significant_digits")
            if digits is None:
                digits = centring["constant"]["significant_digits"]
            coding[name] = {"centring": "mean", "significant_digits": digits}
        elif centring["rule"] == "value":
            coding[name] = {"centring": "value", "value": centring["constant"]["value"]}
    return coding


def merged_coding(
    planned: dict[str, dict[str, Any]], coding: Mapping[str, Mapping[str, Any]] | None
) -> dict[str, dict[str, Any]]:
    """The coding of a plan with the members that the caller's coding gives in
    place of its own, column by column, so that every factor stays frozen."""
    if coding is None:
        return planned
    _check_coding_argument(coding)
    keys = {comparison_form(name): name for name in planned}
    for name, entry in coding.items():
        key = keys.get(comparison_form(name))
        if key is None:
            planned[name] = dict(entry)
            keys[comparison_form(name)] = name
        else:
            if "centring" in entry:
                # A centring of the caller's replaces the plan's with its members.
                for member in ("centring", "significant_digits", "value"):
                    planned[key].pop(member, None)
            planned[key].update({m: v for m, v in entry.items() if m != "frozen"})
    return planned


def plan_sample_columns(plan: Mapping[str, Any]) -> list[str]:
    """The sample columns of every rung of a plan: the columns that its ceiling
    reads other than the response and its trials, and its sample columns."""
    from mixedcheck._plan import ceiling_read_columns

    ir = plan["ceiling"]["ir"]
    return ceiling_read_columns(ir) + list(ir.get("sample_columns", []))


def plan_run_belongs(
    plan: Mapping[str, Any], declaration: Any, ir: dict[str, Any], family: str | None
) -> None:
    """E7310 unless the run's declaration hash equals the plan's and its IR,
    with each 'mean' centring as its rule, is the IR of a rung, and unless its
    family is the plan's (documents.md, Access log)."""
    declared = canonical_hash(declaration, "hashable") if declaration is not None else None
    if declared != plan["design"].get("declaration_hash"):
        raise_issue("E7310", {"member": "declaration hash"})
    found = canonical_hash(ir_without_means(ir), "hashable")
    if found not in [canonical_hash(rung["ir"], "hashable") for rung in plan["design"]["rungs"]]:
        raise_issue("E7310", {"member": "IR hash"})
    if family != plan["design"]["family"]["name"]:
        raise_issue("E7310", {"member": "family"})


# --- The document -----------------------------------------------------------------


def access_log_entries(
    run: Run,
    arguments: AuditArguments,
    times: Mapping[str, str],
    data: RunData,
    declaration: Any,
) -> list[dict[str, Any]]:
    """Step 13: one entry at T0 and, for each further tier that the run
    reached, one entry for the response and then one for its trials column
    when the IR's response has one, whether or not a check of the tier read
    them, each with its outcome commitment, computed once for each column, and
    the reason. The time of each tier is the time at which its checks
    started."""
    entries: list[dict[str, Any]] = [{"tier": "T0", "time": times["T0"], "mode": "outcome_blind"}]
    reached = TIERS[1 : TIERS.index(run.tier) + 1]
    response = run.ir.get("response")
    columns: list[str] = []
    if response is not None:
        columns = [response["variable"]] + ([response["trials"]] if "trials" in response else [])
    commitments = []
    if reached:
        commitments = [
            outcome_commitment(data, declaration, column, arguments.key) for column in columns
        ]
    for tier in reached:
        for column, commitment in zip(columns, commitments, strict=True):
            entries.append(
                {
                    "tier": tier,
                    "time": times[tier],
                    "mode": "planned" if arguments.planned else "exploratory",
                    "outcome": {"column": column, "commitment": commitment},
                    "reason": arguments.reason,
                }
            )
    outcome_reads_logged(run, entries)
    return entries


def audit_software(run: Run) -> dict[str, Any]:
    """software: the language, the version of Python, the NFC library and the
    packages that the checks record in run.packages, such as the solver of
    outcome.separation, which that check records whenever it is available."""
    software: dict[str, Any] = {
        "language": "Python",
        "runtime": platform.python_version(),
        "unicode": {"library": "unicodedata", "version": unicodedata.unidata_version},
    }
    if run.packages:
        software["packages"] = dict(run.packages)
    return software


def audit_privacy(run: Run, mode: str) -> dict[str, Any]:
    """privacy: the mode, the parameters of the filter, copied from the compiled
    registry, and the disclosure unit."""
    parameters = registry_document()["privacy"]
    privacy: dict[str, Any] = {
        "mode": mode,
        "min_count": parameters["min_count"],
        "dominance": parameters["dominance"],
        "rounding_base": parameters["rounding_base"],
        "zeros_disclosive": parameters["zeros_disclosive"],
    }
    if run.disclosure is not None:
        privacy["disclosure_unit"] = {
            "name": run.disclosure.name,
            "source": run.disclosure.source,
        }
    return privacy


def ir_without_means(ir: dict[str, Any]) -> dict[str, Any]:
    """The IR that the IR hash of a shareable document covers: each 'mean'
    centring holds the significant digits of its constant in place of the
    constant, as before the data are seen (ir.md, The IR document), since the
    constant is a mean over the design sample, which an unkeyed hash would
    let a reader confirm by search."""
    predictors = {}
    for name, predictor in ir["predictors"].items():
        centring = predictor.get("centring", {})
        if centring.get("rule") == "mean" and "constant" in centring:
            predictor = {
                **predictor,
                "centring": {
                    "rule": "mean",
                    "sample": centring["sample"],
                    "significant_digits": centring["constant"]["significant_digits"],
                },
            }
        predictors[name] = predictor
    return {**ir, "predictors": predictors}
