"""The code-first builders of declarations and :func:`draft_design`, which
writes a draft declaration from the data (docs/design/02-decisions.md, Q4,
and docs/spec/declarations.md). Both give the JSON that a hand-written
declaration gives, and :func:`validate_declaration` checks it."""

from __future__ import annotations

import itertools
import os
import re
from collections import Counter
from collections.abc import Mapping, Sequence
from typing import TYPE_CHECKING, Any

import numpy as np

from mixedcheck._audit import audit_arguments
from mixedcheck._checks import Run, column_codes, column_index, value_codes
from mixedcheck._commitments import run_data
from mixedcheck._declaration import path_pointer, validate_declaration
from mixedcheck._design import check_labels
from mixedcheck._formula_ir import build_formula_ir
from mixedcheck._times import run_time, utc_timestamp

if TYPE_CHECKING:
    import pandas

_PLAN_KEY = "00" * 32
_UNIT_NAME = re.compile(r"[A-Za-z][A-Za-z0-9_.]{0,63}")


def declaration(
    units: Sequence[Mapping[str, Any]] | None = None,
    crossings: Sequence[Mapping[str, Any]] | None = None,
    observation: Mapping[str, Any] | None = None,
    assignment: Sequence[Mapping[str, Any]] | None = None,
    variables: Mapping[str, Mapping[str, Any]] | None = None,
    estimands: Sequence[Mapping[str, Any]] | None = None,
    table: Mapping[str, Any] | None = None,
    title: str | None = None,
    goal: str | None = None,
    features: Sequence[str] | None = None,
    disclosure_unit: str | None = None,
    provenance: Mapping[str, Any] | None = None,
    vocabulary: str = "0.1.0",
    minimal: bool = False,
) -> Any:
    """Build a design declaration in code.

    Assembles a declaration of vocabulary 0.1 from its blocks and validates it
    with :func:`validate_declaration`. The entries of the blocks come from
    :func:`declare_unit`, :func:`declare_crossing`, :func:`declare_observation`,
    :func:`declare_assignment`, :func:`declare_variable` and
    :func:`declare_estimand`, or are written as dicts. A block left ``None`` is
    absent. The result is the declaration that the same JSON file gives, with
    the same hash.

    Args:
        units: ``None`` or a list of units, each from :func:`declare_unit` or a
            dict.
        crossings: ``None`` or a list of crossings, each from
            :func:`declare_crossing` or a dict.
        observation: ``None`` or the observation block, from
            :func:`declare_observation` or a dict.
        assignment: ``None`` or a list of assignments, each from
            :func:`declare_assignment` or a dict.
        variables: ``None`` or a dict of variables by column, each from
            :func:`declare_variable` or a dict.
        estimands: ``None`` or a list of estimands, each from
            :func:`declare_estimand` or a dict.
        table: ``None`` or the table block as a dict, in the form of the
            `declaration specification
            <https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md>`_
            (table).
        title: ``None`` or the title of the study.
        goal: ``None``, 'confirmatory' or 'exploratory'.
        features: ``None`` or a list of features, any of 'cluster_randomised',
            'multisite', 'stepped_wedge', 'partially_nested', 'longitudinal',
            'intensive_longitudinal', 'family', 'crossed_experiment',
            'counterbalanced', 'trial_level', 'corpus' and 'observational'.
        disclosure_unit: ``None`` or the declared unit whose distinct members the
            privacy rules count.
        provenance: ``None`` or the provenance block as a dict.
        vocabulary: The vocabulary version.
        minimal: Whether the declaration must be a minimal declaration, as
            :func:`validate_declaration` defines it.

    Returns:
        The declaration, as :func:`validate_declaration` returns it.

    Raises:
        TypeError: An argument of the wrong type.
        MixedcheckError: The error of :func:`validate_declaration`.

    Examples:
        >>> d = declaration(
        ...     units=[declare_unit("school", ["school"], role="cluster"),
        ...            declare_unit("pupil", ["pupil"], nested_in="school",
        ...                         id_scope="global", role="participant")],
        ...     observation=declare_observation(key=["pupil"], unit="pupil"),
        ...     assignment=[declare_assignment("arm", "school", randomised=True,
        ...                                    level="between_unit")],
        ...     variables={"score": declare_variable("outcome", measurement="continuous"),
        ...                "arm": declare_variable("assigned")},
        ...     estimands=[declare_estimand("itt", "arm", kind="total_effect")],
        ...     features=["cluster_randomised"],
        ... )
        >>> d["units"][1]["nested_in"]
        'school'
    """
    value: dict[str, Any] = {"vocabulary": _string(vocabulary, "vocabulary")}
    members: dict[str, Any] = {
        "title": _string(title, "title"),
        "goal": _string(goal, "goal"),
        "features": _strings(features, "features"),
        "disclosure_unit": _string(disclosure_unit, "disclosure_unit"),
        "table": _object(table, "table"),
        "units": _entries(units, "units"),
        "crossings": _entries(crossings, "crossings"),
        "observation": _object(observation, "observation"),
        "assignment": _entries(assignment, "assignment"),
        "variables": _object(variables, "variables"),
        "estimands": _entries(estimands, "estimands"),
        "provenance": _object(provenance, "provenance"),
    }
    value.update({k: v for k, v in members.items() if v is not None})
    if not isinstance(minimal, bool):
        raise TypeError("'minimal' must be True or False.")
    return validate_declaration(value, minimal=minimal)


def declare_unit(
    name: str,
    columns: Sequence[str],
    nested_in: str | None = None,
    id_scope: str | None = None,
    membership: str | None = None,
    role: str | None = None,
) -> dict[str, Any]:
    """Declare a unit of the units block.

    Describes one kind of unit of the design, such as the pupils or the
    schools, as the `declaration specification
    <https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md>`_
    (units) defines it. The values are checked when :func:`declaration`
    validates the declaration that holds the entry.

    Args:
        name: The name of the unit, unique among the units.
        columns: The columns whose values together label a member of the
            unit.
        nested_in: ``None`` or the declared unit whose members contain the
            members of this one.
        id_scope: ``None``, 'global', when a label denotes the same member
            wherever it appears, or 'within_parent', when labels are unique
            only within a member of the parent unit. It is required with
            ``nested_in`` and allowed only with it.
        membership: ``None``, 'fixed', the default, when each member stays in one
            member of the parent unit, 'may_change_over_time' or 'multiple'.
            It is allowed only with ``nested_in``.
        role: ``None`` or the role of the members of the unit: 'participant',
            'item', 'cluster', 'site', 'family', 'dyad', 'rater', 'session',
            'trial', 'channel' or 'other'.

    Returns:
        The entry as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_unit("pupil", ["pupil"], nested_in="school", id_scope="global")
        {'name': 'pupil', 'columns': ['pupil'], 'nested_in': 'school', 'id_scope': 'global'}
    """
    return _entry(
        name=_string(name, "name"),
        columns=_strings(columns, "columns"),
        nested_in=_string(nested_in, "nested_in"),
        id_scope=_string(id_scope, "id_scope"),
        membership=_string(membership, "membership"),
        role=_string(role, "role"),
    )


def declare_crossing(units: Sequence[str], list_column: str | None = None) -> dict[str, Any]:
    """Declare a crossing of two units.

    Declares two units whose members are crossed, as subjects with items, so
    that a member of each meets several members of the other. The values
    are checked when :func:`declaration` validates the declaration that
    holds the entry.

    Args:
        units: The names of the two crossed units.
        list_column: ``None`` or the column that holds the counterbalancing list,
            written as the member ``list``.

    Returns:
        The entry as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_crossing(["subject", "item"])
        {'units': ['subject', 'item']}
    """
    return _entry(units=_strings(units, "units"), list=_string(list_column, "list_column"))


def declare_observation(
    key: Sequence[str] | None = None,
    unit: str | None = None,
    time_column: str | None = None,
    time_kind: str | None = None,
    time_within: str | None = None,
) -> dict[str, Any]:
    """Declare the observation block.

    Says what a row of the data is and, with the members of ``time``, when it
    was observed. The values are checked when :func:`declaration` validates
    the declaration that holds the block.

    Args:
        key: ``None`` or the columns whose values together identify a row.
        unit: ``None`` or the declared unit of which each row is one member.
        time_column: ``None`` or the column that places a row in time.
        time_kind: ``None``, 'occasion', 'timestamp', 'trial_index' or
            'duration_since_start'.
        time_within: ``None`` or the declared unit within whose members time
            runs.

    Returns:
        The observation block as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_observation(key=["pupil", "wave"], time_column="wave", time_kind="occasion")
        {'key': ['pupil', 'wave'], 'time': {'column': 'wave', 'kind': 'occasion'}}
    """
    time = _entry(
        column=_string(time_column, "time_column"),
        kind=_string(time_kind, "time_kind"),
        within=_string(time_within, "time_within"),
    )
    return _entry(unit=_string(unit, "unit"), key=_strings(key, "key"), time=time or None)


def declare_assignment(
    column: str,
    unit: str,
    randomised: bool,
    level: str | None = None,
    blocks: Sequence[str] | None = None,
) -> dict[str, Any]:
    """Declare an assignment of the assignment block.

    Declares a column whose values were assigned to the members of a unit,
    such as the arm of a trial. The values are checked when
    :func:`declaration` validates the declaration that holds the entry.

    Args:
        column: The assigned column.
        unit: The declared unit whose members were assigned.
        randomised: Whether the assignment was randomised.
        level: ``None``, 'between_unit' or 'within_unit'. It is 'between_unit'
            when every member of the unit has one value of the column, and
            'within_unit' when the column varies within the members, as in a
            crossover design. Classes randomised within schools have the unit
            class, the level 'between_unit' and the block school. Without it,
            the level is inferred from the data.
        blocks: ``None`` or the declared units within whose members the
            assignment was made.

    Returns:
        The entry as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_assignment("arm", "school", randomised=True, level="between_unit")
        {'column': 'arm', 'unit': 'school', 'randomised': True, 'level': 'between_unit'}
    """
    if not isinstance(randomised, bool):
        raise TypeError("'randomised' must be True or False.")
    return _entry(
        column=_string(column, "column"),
        unit=_string(unit, "unit"),
        randomised=randomised,
        level=_string(level, "level"),
        blocks=_strings(blocks, "blocks"),
    )


def declare_variable(
    role: str,
    measurement: str | None = None,
    derived_from: Sequence[str] | None = None,
    bounds: Sequence[float] | None = None,
    event_level: str | int | float | None = None,
    trials: str | None = None,
    exposure_column: str | None = None,
    exposure_scale: str | None = None,
) -> dict[str, Any]:
    """Declare an entry of the variables block.

    Declares the role of a column and, for a response, how it was measured,
    with the members of ``exposure`` as ``exposure_column`` and
    ``exposure_scale``. The values are checked when :func:`declaration`
    validates the declaration that holds the entry.

    Args:
        role: The role of the column: 'outcome', 'assigned',
            'baseline_covariate', 'time_varying_covariate',
            'post_assignment_covariate', 'mediator', 'outcome_derived',
            'time', 'block', 'weight', 'offset', 'exclusion_flag', 'id' or
            'auxiliary'.
        measurement: ``None``, 'continuous', 'binary', 'binomial', 'count',
            'bounded_score', 'ordinal' or 'positive_duration'. Without a
            ``family`` argument, the measurement that the declaration gives
            the response sets the family class of :func:`audit` and the
            family that :func:`design_plan` records in a plan.
        derived_from: ``None`` or the columns the column was computed from.
        bounds: ``None`` or the lowest and highest possible values.
        event_level: ``None`` or the value of a binary outcome that counts as the
            event. It has the type of the column: a string for a column of
            strings, and a number for a column of numbers. A boolean column
            needs none, since true is its event. Every other value counts as
            a non-event, so code answers that are missing, such as time-outs,
            as missing values.
        trials: ``None`` or the column of the number of trials.
        exposure_column: ``None`` or the column of the exposure.
        exposure_scale: ``None``, 'raw' or 'log'.

    Returns:
        The entry as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_variable("outcome", measurement="count", exposure_column="days",
        ...                  exposure_scale="raw")
        {'role': 'outcome', 'measurement': 'count', 'exposure': {'column': 'days', 'scale': 'raw'}}
    """
    if bounds is not None and (
        isinstance(bounds, str)
        or len(bounds) != 2
        or not all(isinstance(b, int | float) and not isinstance(b, bool) for b in bounds)
    ):
        raise TypeError("'bounds' must be None or two numbers.")
    if event_level is not None and (
        isinstance(event_level, bool) or not isinstance(event_level, str | int | float)
    ):
        raise TypeError("'event_level' must be None, a str or a number.")
    exposure = _entry(
        column=_string(exposure_column, "exposure_column"),
        scale=_string(exposure_scale, "exposure_scale"),
    )
    return _entry(
        role=_string(role, "role"),
        measurement=_string(measurement, "measurement"),
        derived_from=_strings(derived_from, "derived_from"),
        bounds=list(bounds) if bounds is not None else None,
        event_level=event_level,
        trials=_string(trials, "trials"),
        exposure=exposure or None,
    )


def declare_estimand(
    id: str,
    term: str,
    kind: str | None = None,
    focal: bool | None = None,
    outcome: str | None = None,
) -> dict[str, Any]:
    """Declare an estimand of the estimands block.

    Names an effect that the study sets out to estimate. The values are
    checked when :func:`declaration` validates the declaration that holds the
    entry.

    Args:
        id: The identifier of the estimand.
        term: The fixed-effect term, its variables joined by ':'.
        kind: ``None``, 'total_effect', 'direct_effect' or 'association'.
        focal: ``None``, ``True`` or ``False``. Absent, the estimand is focal, and for
            each grouping factor that is a declared unit,
            :func:`design_plan` protects the slope of the variables of its
            term that vary within that factor.
        outcome: ``None`` or the outcome column of the estimand.

    Returns:
        The entry as a dict, without the members left ``None``.

    Raises:
        TypeError: An argument of the wrong type.

    Examples:
        >>> declare_estimand("itt", "arm", kind="total_effect")
        {'id': 'itt', 'term': 'arm', 'kind': 'total_effect'}
    """
    if focal is not None and not isinstance(focal, bool):
        raise TypeError("'focal' must be None, True or False.")
    return _entry(
        id=_string(id, "id"),
        term=_string(term, "term"),
        kind=_string(kind, "kind"),
        focal=focal,
        outcome=_string(outcome, "outcome"),
    )


def _entry(**members: Any) -> dict[str, Any]:
    """The members that are not None."""
    return {k: v for k, v in members.items() if v is not None}


def _string(x: Any, name: str) -> str | None:
    if x is not None and not isinstance(x, str):
        raise TypeError(f"'{name}' must be None or a str.")
    return x


def _strings(x: Any, name: str) -> list[str] | None:
    if x is None:
        return None
    if isinstance(x, str) or not isinstance(x, Sequence) or not all(isinstance(v, str) for v in x):
        raise TypeError(f"'{name}' must be None or a list of str.")
    return list(x)


def _object(x: Any, name: str) -> dict[str, Any] | None:
    if x is not None and not isinstance(x, Mapping):
        raise TypeError(f"'{name}' must be None or a dict.")
    return None if x is None else dict(x)


def _entries(x: Any, name: str) -> list[Any] | None:
    if x is None:
        return None
    if isinstance(x, str | Mapping) or not isinstance(x, Sequence):
        raise TypeError(f"'{name}' must be None or a list of entries.")
    return list(x)


def draft_design(
    data: pandas.DataFrame | str | os.PathLike[str],
    formula: str,
    coding: Mapping[str, Mapping[str, Any]] | None = None,
) -> Any:
    """Draft a design declaration from the data.

    Writes a declaration pre-filled from what the data and the formula show,
    with every entry listed in ``/provenance/inferred``, so that it is a draft.
    Each entry counts as absent for every check until the analyst accepts it
    by removing its pointer, as the `declaration specification
    <https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md>`_
    (provenance) states. To accept every entry at once, delete the member
    ``inferred``, since an empty list is not valid (E1413). The draft is built
    from the grouping columns of the formula and never from the outcome, whose
    column it names from the formula alone. The function also builds the IR of
    the formula from the data, so it stops on a predictor that cannot be coded,
    such as a categorical predictor with fewer than two levels (E6056), but no
    value of a predictor enters the draft.

    The draft holds a unit for each grouping column that is not a predictor,
    in the order of the formula. A unit is nested, with id_scope 'global', in
    another unit when each of its labels meets exactly one label of that unit
    in the rows where both are present and the reverse does not hold. When
    several units qualify, it is nested in the one with the most labels.
    Labels reused within parents, as class labels 1, 2 and 3 in every school,
    look like crossed units in the data, so the draft never infers id_scope
    'within_parent'. Nor does a grouping such as ``(1 | school/class)`` decide
    it, since the formula writes crossed factors in the same way. Two units
    neither of which is nested in the other, directly or through other units,
    are crossed when a label of each meets two or more labels of the other.
    The observation key is the first set of grouping columns, by size and then
    in the order of the units, whose values identify every row and are never
    missing. The response is declared with the role outcome. Roles of units,
    assignments, measurement levels and estimands cannot be read from the data
    and are left to the analyst.

    Args:
        data: A pandas DataFrame or the path of a CSV file, as :func:`audit`
            takes it.
        formula: The formula, whose grouping columns and response the draft
            reads.
        coding: ``None`` or the coding argument of :func:`formula_ir`.

    Returns:
        The draft declaration, as :func:`validate_declaration` returns it.

    Raises:
        MixedcheckError: The errors of :func:`audit` for the data, the
            formula and the coding.
        TypeError: An argument of the wrong type.
        ValueError: An argument of the wrong value, such as data whose
            columns cannot be read.

    Examples:
        >>> fixture = pathology_zoo("Z01")
        >>> draft = draft_design(fixture["data"], fixture["formula"])
        >>> draft["provenance"]["inferred"][0]
        '/units/0'
    """
    arguments = audit_arguments(
        data, formula, None, coding, None, None, "T0", None, False, None, "shareable", _PLAN_KEY
    )
    table = run_data(data, None).table
    ir = build_formula_ir(arguments.formula, None, table, arguments.coding, None, [])
    run = Run.__new__(Run)
    run.table = table
    run.cache = {}
    # The grouping columns in order, other than predictors, such as the
    # factor f of (1 | g:f).
    columns: list[str] = []
    for term in ir["random"]:
        for column in term["grouping"]:
            check_labels(table, column, column_index(run, column))
            if column not in columns and column not in ir["predictors"]:
                columns.append(column)
    names = _unit_names(columns)

    def rows_of(a: str, b: str) -> Any:
        missing = table.missing[column_index(run, a)] | table.missing[column_index(run, b)]
        return np.flatnonzero(~missing)

    def within(a: str, b: str) -> bool:
        """Whether each label of a meets exactly one label of b where both are
        present."""
        rows = rows_of(a, b)
        if len(rows) == 0:
            return False
        codes_a = column_codes(run, a)[rows]
        pairs = set(zip(codes_a.tolist(), column_codes(run, b)[rows].tolist(), strict=True))
        return len(pairs) == len(set(codes_a.tolist()))

    def label_count(a: str) -> int:
        codes = column_codes(run, a)
        return len(set(codes[codes >= 0].tolist()))

    units: list[dict[str, Any]] = []
    parent_of: list[int | None] = [None] * len(columns)

    def ancestors(i: int) -> list[int]:
        found: list[int] = []
        parent = parent_of[i]
        while parent is not None and parent not in found:
            found.append(parent)
            parent = parent_of[parent]
        return found

    for i, column in enumerate(columns):
        unit: dict[str, Any] = {"name": names[i], "columns": [column]}
        # Pairs of columns are compared on the rows that hold both, so with
        # missing cells a column could nest in one that nests in it.
        candidates = [
            j
            for j in range(len(columns))
            if j != i
            and i not in ancestors(j)
            and within(column, columns[j])
            and not within(columns[j], column)
        ]
        if candidates:
            counts = [label_count(columns[j]) for j in candidates]
            parent_of[i] = candidates[counts.index(max(counts))]
            unit["nested_in"] = names[candidates[counts.index(max(counts))]]
            unit["id_scope"] = "global"
        units.append(unit)
    crossings = []
    for i in range(len(columns)):
        for j in range(i + 1, len(columns)):
            if j in ancestors(i) or i in ancestors(j):
                continue
            if _crossed(run, rows_of(columns[i], columns[j]), columns[i], columns[j]):
                crossings.append({"units": [names[i], names[j]]})
    key = _draft_key(run, columns)
    draft: dict[str, Any] = {"vocabulary": "0.1.0"}
    inferred: list[str] = []
    if units:
        draft["units"] = units
        inferred += [path_pointer("units", i) for i in range(len(units))]
    if crossings:
        draft["crossings"] = crossings
        inferred += [path_pointer("crossings", i) for i in range(len(crossings))]
    if key:
        draft["observation"] = {"key": key}
        inferred.append("/observation/key")
    response = ir.get("response")
    if response is not None:
        draft["variables"] = {response["variable"]: {"role": "outcome"}}
        inferred.append(path_pointer("variables", response["variable"]))
    draft["provenance"] = {"created": utc_timestamp(run_time())}
    if inferred:
        draft["provenance"]["inferred"] = inferred
    return validate_declaration(draft)


def _unit_names(columns: list[str]) -> list[str]:
    """Unit names for grouping columns: the column name when it is a valid name
    of a unit (defs.schema.json, name), and otherwise 'unit' followed by the
    position of the column, counted from 1, with '_' and a number added until
    the name differs from those before it."""
    found: list[str] = []
    for i, column in enumerate(columns):
        name = column if _UNIT_NAME.fullmatch(column) else "unit" + str(i + 1)
        base = name
        k = 1
        while name in found:
            k += 1
            name = base[:60] + "_" + str(k)
        found.append(name)
    return found


def _crossed(run: Run, rows: Any, a: str, b: str) -> bool:
    """Whether a label of each of two columns meets two or more labels of the
    other in the rows given."""
    if len(rows) == 0:
        return False
    pairs = set(
        zip(column_codes(run, a)[rows].tolist(), column_codes(run, b)[rows].tolist(), strict=True)
    )
    first = Counter(p[0] for p in pairs)
    second = Counter(p[1] for p in pairs)
    return max(first.values()) >= 2 and max(second.values()) >= 2


def _draft_key(run: Run, columns: list[str]) -> list[str]:
    """The first set of columns, by size and then in the order given, whose
    values are present in every row and identify the rows of the table."""
    present = [c for c in columns if not run.table.missing[column_index(run, c)].any()]
    for size in range(1, len(present) + 1):
        for chosen in itertools.combinations(present, size):
            codes = value_codes(run, list(chosen))
            if len(np.unique(codes)) == len(codes):
                return list(chosen)
    return []
