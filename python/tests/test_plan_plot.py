"""plot_plan() and the cells of its two plots (docs/spec/documents.md, Plan,
The description and the plots of a plan). The cells, which both packages
compute identically, are tested whether or not matplotlib is installed, and
the drawing when it is, with the backend Agg."""

from __future__ import annotations

import io
import itertools
import re
import sys
from collections.abc import Iterator
from typing import Any

import pandas as pd
import pytest
from plan_helpers import (
    cluster_plan,
    crossed_data,
    crossed_declaration,
    site_plan,
    with_brms_binding,
)

from mixedcheck import MixedcheckError, _plan, design_plan, pathology_zoo, plot_plan
from mixedcheck._plan_describe import PlanReading
from mixedcheck._plan_plot import (
    GAP,
    KEY_LENGTH,
    WIDEST_FIGURE,
    ascii_text,
    factor_label,
    groups_text,
    plan_plot_cells,
)
from mixedcheck._plan_text import read_plan

WHICH = "'which' must be 'random_effects' or 'ladder'."
EXTRA = (
    "plot_plan() needs matplotlib, which the extra 'plot' installs: "
    'python -m pip install "mixedcheck[plot]".'
)


@pytest.fixture(autouse=True)
def fixed_plan(monkeypatch: pytest.MonkeyPatch) -> None:
    """Plans made at the time 0, with a binding for statsmodels 0.15.0
    whether or not statsmodels is installed."""
    monkeypatch.setenv("MIXEDCHECK_TIME", "0")
    monkeypatch.setattr(_plan, "statsmodels_version", lambda: "0.15.0")


def zoo_plan(fixture_id: str) -> Any:
    fixture = pathology_zoo(fixture_id)
    return design_plan(fixture["data"], fixture["formula"], fixture["declaration"])


def without_outcome(rows: list[dict[str, Any]], outcome: str = "y") -> pd.DataFrame:
    """A layout from its rows, with a missing outcome."""
    data = pd.DataFrame(rows)
    data[outcome] = float("nan")
    return data


def block_plan() -> Any:
    """Subjects crossed with items and the focal effect of a factor of three
    levels within both, whose protected slopes the ladder replaces by
    complex random intercepts."""
    return design_plan(
        crossed_data(),
        "rt ~ block + freq + (1 | subject) + (1 | item)",
        crossed_declaration(focal="block"),
    )


# r/tests/testthat/test-plan-plot.R builds the plans below from the same
# layouts. These are the design-plan hashes that both packages give them, so
# that the cells that the two suites test belong to the same plans.
LEFT_OUT_HASH = "sha256:799638773deba684430a6bcd1f9cb78f1815e0f077dd978f28e12b4a799de4cf"
R_BLOCK_HASH = "sha256:33fdd6dcedb1b924db00e8b2352b25e60c846da609faa732d617067dc16e742d"
BLOCK_HASH = "sha256:cf8c8fcc7225d8617d280fc55c7f88c682b8a5fc1a16184d037c47b4b264996c"
BETWEEN_WITHIN_HASH = "sha256:cb4b0076045959a47dd809d5176571d562482a8a069521492fa7c83dc20d1f3b"
SPLIT_HASH = "sha256:bdf8e75909818bb9b37b9e9dc1c7434dc7691cc1b2f0f1fca253bd23efa8f8ec"
ASCII_HASH = "sha256:72a4425ee4b4781583c5ad148aa9684531c9bb0ab75488f574595bb70f6a1f50"


def left_out_plan() -> Any:
    """One row for each subject and condition, so that the slope of the
    condition cannot be told apart from the residual, and an age that is
    constant within subjects."""
    data = without_outcome(
        [{"cond": c, "subject": f"s{k:02d}", "age": 20 + k % 7} for k in range(1, 21) for c in "ab"]
    )
    return design_plan(data, "y ~ cond + age + (1 | subject)")


def r_block_plan() -> Any:
    """Subjects crossed with items and the focal effect of a factor of three
    levels, with a random intercept by subject alone."""
    return design_plan(
        crossed_data(), "rt ~ block + (1 | subject)", crossed_declaration(focal="block")
    )


def between_within_plan() -> Any:
    """An interaction of a group, which varies between subjects, and a kind,
    which varies within them: the ceiling has a slope of the kind by subject
    and none of the interaction."""
    rows = [
        {"subject": f"s{s:02d}", "kind": k, "group": "g" if s % 2 else "h"}
        for s, k, _ in itertools.product(range(1, 21), "ab", range(2))
    ]
    return design_plan(without_outcome(rows), "y ~ group * kind + (1 | subject)")


def split_plan() -> Any:
    """An interaction of a block of three levels and a covariate, both within
    subjects, which the simpler rungs write as 'freq:block' and then split by
    the levels of the block."""
    rows = [
        {"subject": f"s{s:02d}", "block": b, "freq": (f + s) % 5 / 2}
        for s, b, f in itertools.product(range(1, 13), "xyz", range(1, 5))
    ]
    return design_plan(without_outcome(rows), "y ~ block * freq + (1 | subject)")


ASCII_NAME = "\u00e9l\u00e8ve"


def ascii_plan() -> Any:
    """A grouping factor whose name is not ASCII, written between backquotes
    in the formula."""
    rows = [
        {ASCII_NAME: f"e{s:02d}", "cond": "a" if (s + t) % 2 else "b"}
        for s in range(1, 13)
        for t in range(4)
    ]
    return design_plan(without_outcome(rows), "y ~ cond + (1 | `" + ASCII_NAME + "`)")


def dollar_plan() -> Any:
    """A grouping factor and a covariate whose names hold the dollar sign,
    which matplotlib would otherwise read as the start of mathematics."""
    rows = [
        {"site_$": f"s{s:02d}", "cost_$": (s * 7 + t) % 5, "cond": "a" if (s + t) % 2 else "b"}
        for s in range(1, 13)
        for t in range(6)
    ]
    return design_plan(without_outcome(rows), "y ~ cond + `cost_$` + (1 | `site_$`)")


def long_plan() -> Any:
    """A grouping factor and a covariate with long names."""
    factor = "participant_identifier_in_the_registry"
    rows = [
        {factor: f"p{s:02d}", "log_word_frequency_per_million_tokens": (s * 3 + t) % 7}
        for s in range(1, 13)
        for t in range(4)
    ]
    formula = "y ~ log_word_frequency_per_million_tokens + (1 | " + factor + ")"
    return design_plan(without_outcome(rows), formula)


def test_cells_of_the_random_effects() -> None:
    found = plan_plot_cells(cluster_plan(), "random_effects")
    assert found == {
        "cells": [
            {"factor": f, "levels": n, "term": t, "state": s, "protected": t == "(Intercept)"}
            for f, n in [("school", 12), ("school:class", 24)]
            for t, s in [("(Intercept)", "rung_0"), ("arm", "constant"), ("pre", "rung_0")]
        ],
        "availability": [],
    }


def test_cells_of_the_ladder() -> None:
    found = plan_plot_cells(cluster_plan(), "ladder")
    components = [
        ("school", "(Intercept)"),
        ("school", "pre"),
        ("school:class", "(Intercept)"),
        ("school:class", "pre"),
    ]
    states = [
        ["correlated", "correlated", "correlated", "correlated"],
        ["uncorrelated", "uncorrelated", "correlated", "correlated"],
        ["uncorrelated", "uncorrelated", "uncorrelated", "uncorrelated"],
        ["uncorrelated", "absent", "uncorrelated", "uncorrelated"],
        ["uncorrelated", "absent", "uncorrelated", "absent"],
    ]
    assert found["cells"] == [
        {"rung": k, "factor": f, "term": t, "state": s, "protected": t == "(Intercept)"}
        for k, row in enumerate(states)
        for (f, t), s in zip(components, row, strict=True)
    ]
    assert found["availability"] == [
        {"engine": "statsmodels", "version": "0.15.0", "rung": k, "available": k >= 2}
        for k in range(5)
    ]


def test_protected_complex_intercepts() -> None:
    plan = block_plan()
    assert plan["design_plan_hash"] == BLOCK_HASH
    steps = [r["step"]["kind"] for r in plan["design"]["rungs"][1:]]
    assert steps == ["complex_intercepts", "decorrelate", "complex_intercepts", "drop_terms"]
    cells = plan_plot_cells(plan, "ladder")["cells"]
    # Each complex factor follows its parent. A cell that the rung leaves out
    # is never protected.
    order = [(c["factor"], c["term"], c["protected"]) for c in cells if c["rung"] == 0]
    assert order == [
        ("subject", "(Intercept)", True),
        ("subject", "block", True),
        ("subject", "freq", False),
        ("subject:block", "(Intercept)", False),
        ("item", "(Intercept)", True),
        ("item", "block", True),
        ("item:block", "(Intercept)", False),
    ]
    # The intercept of a complex factor is protected in the rungs that hold
    # it, because the slope of 'block' by the parent is.
    complex_cells = [
        (c["state"], c["protected"])
        for c in cells
        if (c["factor"], c["term"]) == ("subject:block", "(Intercept)")
    ]
    assert complex_cells == [("absent", False)] + [("uncorrelated", True)] * 4
    effects = plan_plot_cells(plan, "random_effects")["cells"]
    assert [(c["factor"], c["term"], c["state"], c["protected"]) for c in effects] == [
        ("subject", "(Intercept)", "rung_0", True),
        ("subject", "block", "rung_0", True),
        ("subject", "freq", "rung_0", False),
        ("item", "(Intercept)", "rung_0", True),
        ("item", "block", "rung_0", True),
        ("item", "freq", "constant", False),
    ]


def test_terms_of_several_variables_that_do_not_all_vary() -> None:
    plan = between_within_plan()
    assert plan["design_plan_hash"] == BETWEEN_WITHIN_HASH
    cells = plan_plot_cells(plan, "random_effects")["cells"]
    assert [(c["term"], c["state"]) for c in cells] == [
        ("(Intercept)", "rung_0"),
        ("group", "constant"),
        ("kind", "rung_0"),
        ("group:kind", "not_all_vary"),
    ]


def test_a_random_effect_is_one_row_whatever_the_order_of_its_variables() -> None:
    plan = split_plan()
    assert plan["design_plan_hash"] == SPLIT_HASH

    def terms(rung: int) -> list[str]:
        ir = plan["design"]["rungs"][rung]["ir"]
        return [t["name"] for random in ir["random"] for t in random["terms"]]

    # Rung 1 writes the interaction as 'freq:block', and rung 2 splits it by
    # the levels of the block.
    assert terms(1) == ["(Intercept)", "freq", "freq:block", "(Intercept)"]
    assert terms(2) == ["(Intercept)", "freq", "freq:block[y]", "freq:block[z]", "(Intercept)"]
    # Each row is named as the fixed term with the same variables is named.
    cells = plan_plot_cells(plan, "ladder")["cells"]
    rows = list(dict.fromkeys((c["factor"], c["term"]) for c in cells))
    assert rows == [
        ("subject", "(Intercept)"),
        ("subject", "block"),
        ("subject", "freq"),
        ("subject", "block:freq"),
        ("subject", "block[y]:freq"),
        ("subject", "block[z]:freq"),
        ("subject:block", "(Intercept)"),
    ]
    states = {(c["rung"], c["factor"], c["term"]): c["state"] for c in cells}
    assert states[(1, "subject", "block:freq")] == "correlated"
    assert states[(2, "subject", "block:freq")] == "absent"
    assert states[(2, "subject", "block[y]:freq")] == "uncorrelated"


def test_excluded_cells_and_counts() -> None:
    cells = plan_plot_cells(zoo_plan("Z07"), "random_effects")["cells"]
    assert [(c["factor"], c["levels"], c["term"], c["state"]) for c in cells[4:]] == [
        ("subject:item", 144, "(Intercept)", "excluded"),
        ("subject:item", 144, "cond", "constant"),
    ]
    cells = plan_plot_cells(zoo_plan("Z16N"), "random_effects")["cells"]
    assert [c["levels"] for c in cells] == [{"suppressed": "min_count_rule"}] * 2 + [8] * 2
    # The counts of the ceiling lie outside the design-plan hash.
    plan = cluster_plan()
    plan["ceiling"]["factors"][0]["levels"] = {"below": 5}
    cells = plan_plot_cells(plan, "random_effects")["cells"]
    assert [c["levels"] for c in cells] == [{"below": 5}] * 3 + [24] * 3


def test_labels_of_the_grouping_factors() -> None:
    assert groups_text(1) == "1 group"
    assert groups_text(12) == "12 groups"
    assert groups_text({"below": 10}) == "fewer than 10 groups"
    assert groups_text({"suppressed": "min_count_rule"}) == "groups withheld"
    plan = r_block_plan()
    reading = PlanReading(read_plan(plan))
    assert factor_label(reading, "subject") == "subject (12 groups)"
    assert factor_label(reading, "subject", "\n") == "subject\n(12 groups)"
    # A complex factor lies outside the ceiling, so it has no count.
    assert factor_label(reading, "subject:block") == "subject:block"
    plan["ceiling"]["factors"][0]["levels"] = {"below": 10}
    reading = PlanReading(read_plan(plan))
    assert factor_label(reading, "subject") == "subject (fewer than 10 groups)"


def test_plans_of_the_r_tests() -> None:
    plan = left_out_plan()
    assert plan["design_plan_hash"] == LEFT_OUT_HASH
    assert plan_plot_cells(plan, "random_effects")["cells"] == [
        {"factor": "subject", "levels": 20, "term": t, "state": s, "protected": False}
        for t, s in [("(Intercept)", "rung_0"), ("cond", "excluded"), ("age", "constant")]
    ]
    plan = r_block_plan()
    assert plan["design_plan_hash"] == R_BLOCK_HASH
    components = [
        ("subject", "(Intercept)"),
        ("subject", "block"),
        ("subject:block", "(Intercept)"),
    ]
    states = [["correlated", "correlated", "absent"], ["uncorrelated", "absent", "uncorrelated"]]
    assert plan_plot_cells(plan, "ladder")["cells"] == [
        {"rung": k, "factor": f, "term": t, "state": s, "protected": s != "absent"}
        for k, row in enumerate(states)
        for (f, t), s in zip(components, row, strict=True)
    ]


def test_availability_of_each_binding() -> None:
    found = plan_plot_cells(with_brms_binding(site_plan()), "ladder")
    assert found["availability"] == [
        {"engine": engine, "version": version, "rung": k, "available": True}
        for engine, version in [("statsmodels", "0.15.0"), ("brms", "2.22.0")]
        for k in range(3)
    ]


def test_which_and_validation() -> None:
    plan = site_plan()
    for which in ("rungs", None, ["ladder"]):
        with pytest.raises(ValueError, match=re.escape(WHICH)):
            plan_plot_cells(plan, which)  # type: ignore[arg-type]
        with pytest.raises(ValueError, match=re.escape(WHICH)):
            plot_plan(plan, which)  # type: ignore[arg-type]
    edited = dict(plan, design_plan_hash="sha256:" + "0" * 64)
    with pytest.raises(MixedcheckError):
        plan_plot_cells(edited, "ladder")


def test_plot_needs_matplotlib(monkeypatch: pytest.MonkeyPatch) -> None:
    for name in ("matplotlib", "matplotlib.pyplot", "matplotlib.lines", "matplotlib.patches"):
        monkeypatch.setitem(sys.modules, name, None)
    with pytest.raises(ImportError, match=re.escape(EXTRA)):
        plot_plan(site_plan())
    # The plan is validated before matplotlib is imported.
    with pytest.raises(MixedcheckError):
        plot_plan(dict(site_plan(), design_plan_hash="sha256:" + "0" * 64))


@pytest.fixture
def pyplot() -> Iterator[Any]:
    """matplotlib.pyplot with the backend Agg, which draws without a display,
    closing every figure afterwards."""
    matplotlib = pytest.importorskip("matplotlib")
    matplotlib.use("Agg")
    import matplotlib.pyplot

    yield matplotlib.pyplot
    matplotlib.pyplot.close("all")


def texts(figure: Any) -> dict[str, Any]:
    axes = figure.axes[0]
    return {
        "title": axes.get_title(),
        "axes": (axes.get_xlabel(), axes.get_ylabel()),
        "columns": [t.get_text() for t in axes.get_xticklabels()],
        "rows": [t.get_text() for t in axes.get_yticklabels()],
        "legend": [t.get_text() for t in figure.legends[0].get_texts()],
    }


def drawn_cells(figure: Any) -> list[tuple[str, str, float, str, str]]:
    """The cells as drawn, in the order of the specification with the cells
    of availability last: the fill, the colour of the edge and its width,
    and the label with its colour, '' for a cell without one. Each label lies
    within its cell."""
    from matplotlib.colors import to_hex

    axes = figure.axes[0]
    figure.canvas.draw()
    renderer = figure.canvas.get_renderer()
    # A label stands in the middle of its cell, whose rectangle starts a gap
    # from the corner of the cell.
    labels = {}
    for text in axes.texts:
        x, y = text.get_position()
        labels[(round(x - 0.5, 6), round(y - 0.5, 6))] = text
    found = []
    for patch in axes.patches:
        x, y = patch.get_xy()
        label = labels.pop((round(x - GAP, 6), round(y - GAP, 6)), None)
        edge = "none" if patch.get_linewidth() == 0 else to_hex(patch.get_edgecolor())
        if label is None:
            found.append((to_hex(patch.get_facecolor()), edge, patch.get_linewidth(), "", ""))
            continue
        # The extent of a label lies within that of its cell.
        inner = patch.get_window_extent(renderer)
        outer = label.get_window_extent(renderer)
        assert inner.x0 <= outer.x0 and outer.x1 <= inner.x1, label.get_text()
        assert inner.y0 <= outer.y0 and outer.y1 <= inner.y1, label.get_text()
        found.append(
            (
                to_hex(patch.get_facecolor()),
                edge,
                patch.get_linewidth(),
                label.get_text(),
                to_hex(label.get_color()),
            )
        )
    assert not labels
    return found


def legend_place(figure: Any) -> str:
    """Where the legend stands: 'right' of the grid or 'below' it."""
    figure.canvas.draw()
    renderer = figure.canvas.get_renderer()
    grid = figure.axes[0].get_window_extent(renderer)
    legend = figure.legends[0].get_window_extent(renderer)
    if legend.x0 >= grid.x1:
        return "right"
    assert legend.y1 <= grid.y0
    return "below"


def legend_keys(figure: Any) -> list[tuple[str, Any]]:
    """The labels of the legend with the boxes of their keys, line by line in
    the order in which they read."""
    legend = figure.legends[0]
    figure.canvas.draw()
    renderer = figure.canvas.get_renderer()
    keys = list(zip(legend.get_texts(), legend.legend_handles, strict=True))
    places = [box.get_window_extent(renderer) for _, box in keys]
    order = sorted(range(len(keys)), key=lambda i: (-round(places[i].y0), places[i].x0))
    return [(keys[i][0].get_text(), keys[i][1]) for i in order]


def within_figure(figure: Any) -> bool:
    """Whether every text and box lies within the figure."""
    figure.canvas.draw()
    extent = figure.get_tightbbox()
    width, height = figure.get_size_inches()
    return bool(
        extent.x0 >= -0.01
        and extent.y0 >= -0.01
        and extent.x1 <= width + 0.01
        and extent.y1 <= height + 0.01
    )


BLUE, VERMILLION, GREEN = "#0072b2", "#d55e00", "#009e73"
WHITE, BLACK, GREY = "#ffffff", "#000000", "#808080"
# The fill and the label of each state, with the colour of the label.
DRAWN = {
    "rung_0": (BLUE, "in rung 0", WHITE),
    "excluded": (VERMILLION, "excluded", BLACK),
    "constant": (WHITE, "constant", BLACK),
    "not_all_vary": (WHITE, "not all vary", BLACK),
    "correlated": (BLUE, "correlated", WHITE),
    "uncorrelated": (GREEN, "uncorrelated", BLACK),
    "absent": (WHITE, "", ""),
}


def drawn(state: str, protected: bool) -> tuple[str, str, float, str, str]:
    """A cell as the specification draws it: a thick black frame when it is
    protected, a grey outline when it is white and no edge otherwise."""
    fill, label, ink = DRAWN[state]
    if protected:
        edge, width = BLACK, 2.5
    elif fill == WHITE:
        edge, width = GREY, 1.0
    else:
        edge, width = "none", 0.0
    return (fill, edge, width, label, ink)


def test_plot_of_the_random_effects(pyplot: Any) -> None:
    from matplotlib.figure import Figure

    plan = zoo_plan("Z07")
    figure = plot_plan(plan)
    assert isinstance(figure, Figure)
    # The figure stays open in pyplot until it is closed.
    assert figure.number in pyplot.get_fignums()
    axes = figure.axes[0]
    # The legend explains the three states that the plot draws.
    assert texts(figure) == {
        "title": "Random effects of rung 0",
        "axes": ("Grouping factor", "Term"),
        "columns": ["subject (12 groups)", "item (12 groups)", "subject:item (144 groups)"],
        "rows": ["(Intercept)", "cond"],
        "legend": [
            "In rung 0",
            "Excluded: left out of rung 0",
            "Constant within the groups",
        ],
    }
    assert axes.title.get_fontweight() == "bold"
    # Each cell is labelled in words, and no cell is hatched.
    cells = plan_plot_cells(plan, "random_effects")["cells"]
    assert drawn_cells(figure) == [drawn(c["state"], c["protected"]) for c in cells]
    assert [c["state"] for c in cells].count("excluded") == 1
    assert not [p for p in axes.patches if p.get_hatch()]
    assert not axes.lines
    # The legend shows the fills of the three states. On the right of the
    # grid it would take less than half the width of the figure, but the
    # figure would then be wider than WIDEST_FIGURE, so it stands below.
    handles = figure.legends[0].legend_handles
    assert [patch.get_linewidth() for patch in handles] == [0.0, 0.0, 1.0]
    assert legend_place(figure) == "below"
    assert within_figure(figure)


def test_legend_of_a_narrow_grid_stands_on_the_right(pyplot: Any) -> None:
    # Two columns leave the figure within WIDEST_FIGURE with the legend on
    # the right of the grid.
    figure = plot_plan(zoo_plan("Z05N"))
    assert legend_place(figure) == "right"
    assert figure.get_size_inches()[0] <= WIDEST_FIGURE
    assert within_figure(figure)


def test_plot_of_the_ladder(pyplot: Any) -> None:
    from matplotlib.colors import to_hex

    plan = block_plan()
    figure = plot_plan(plan, "ladder")
    axes = figure.axes[0]
    found = texts(figure)
    assert found["title"] == "Random effects of each rung"
    assert found["axes"] == ("Rung", "Random effect or engine")
    assert found["columns"] == ["0", "1", "2", "3", "4"]
    assert found["rows"][3] == "subject:block: (Intercept)"
    assert found["rows"][-1] == "statsmodels 0.15.0 (Python)"
    # With the legend on the right the figure would be wider than
    # WIDEST_FIGURE, so the legend stands below the grid, where its keys read
    # line by line.
    assert legend_place(figure) == "below"
    keys = legend_keys(figure)
    assert [label for label, _ in keys] == [
        "Correlated",
        "Uncorrelated",
        "Absent",
        "Protected",
        "Engine can express the rung: yes or no",
    ]
    # The key of the protected cells is a blue box with the thick frame, and
    # that of the engines a white box that reads 'yes'.
    protected, engine = [box for _, box in keys][3:]
    assert (to_hex(protected.get_facecolor()), protected.get_linewidth()) == (BLUE, 2.5)
    assert (to_hex(engine.get_facecolor()), engine.get_linewidth()) == (WHITE, 1.0)
    assert "yes" in [
        t.get_text() for t in figure.legends[0].findobj(lambda x: hasattr(x, "get_text"))
    ]
    # A cell for each rung and random effect, with a thick black frame when
    # it is protected, and a cell for each rung of the binding that reads
    # 'yes' or 'no' in black on white.
    found = plan_plot_cells(plan, "ladder")
    expected = [drawn(c["state"], c["protected"]) for c in found["cells"]]
    expected += [
        (WHITE, GREY, 1.0, "yes" if a["available"] else "no", BLACK) for a in found["availability"]
    ]
    assert drawn_cells(figure) == expected
    assert {c["state"] for c in found["cells"]} == {"correlated", "uncorrelated", "absent"}
    assert {a["available"] for a in found["availability"]} == {True, False}
    # The row of the engine is set apart from the random effects by a gap of
    # half a row.
    ticks = list(axes.get_yticks())
    assert ticks[-1] - ticks[-2] == pytest.approx(1.5)
    assert ticks[1] - ticks[0] == pytest.approx(1.0)
    assert within_figure(figure)


def test_plot_of_terms_that_do_not_all_vary(pyplot: Any) -> None:
    plan = between_within_plan()
    figure = plot_plan(plan)
    cells = plan_plot_cells(plan, "random_effects")["cells"]
    assert drawn_cells(figure) == [drawn(c["state"], c["protected"]) for c in cells]
    assert texts(figure)["legend"] == [
        "In rung 0",
        "Constant within the groups",
        "Not every variable of the term varies within the groups",
    ]
    # Only their words tell the two white states apart, so their keys read
    # them, in boxes long enough for 'not all vary'.
    legend = figure.legends[0]
    words = [t.get_text() for t in legend.findobj(lambda x: hasattr(x, "get_text"))]
    assert "constant" in words
    assert "not all vary" in words
    assert "in rung 0" not in words
    assert legend.handlelength > KEY_LENGTH
    # This legend would take more than half the width of the figure, so it
    # stands below the grid.
    assert legend_place(figure) == "below"
    assert within_figure(figure)


def test_long_labels_are_wrapped_or_turned(pyplot: Any) -> None:
    plan = long_plan()
    figure = plot_plan(plan)
    # The label of the column is too long to wrap within a cell, so it is
    # turned, and the figure leaves it room on the left.
    label = figure.axes[0].get_xticklabels()[0]
    assert label.get_text() == "participant_identifier_in_the_registry (12 groups)"
    assert label.get_rotation() == 30
    assert within_figure(figure)
    figure = plot_plan(plan, "ladder")
    # A long label of a row is wrapped after the label of its factor.
    head = "participant_identifier_in_the_registry (12 groups):"
    assert texts(figure)["rows"] == [
        head + "\n(Intercept)",
        head + "\nlog_word_frequency_per_million_tokens",
        "statsmodels 0.15.0 (Python)",
    ]
    assert within_figure(figure)


def test_labels_are_never_mathematics(pyplot: Any) -> None:
    plan = dollar_plan()
    for which in ("random_effects", "ladder"):
        figure = plot_plan(plan, which)
        figure.savefig(io.BytesIO(), format="png")
        found = texts(figure)
        labels = found["columns"] if which == "random_effects" else found["rows"]
        assert labels[0].startswith("site_$ (12 groups)")
        drawn_texts = figure.findobj(lambda x: hasattr(x, "get_parse_math"))
        assert not [t.get_text() for t in drawn_texts if "$" in t.get_text() and t.get_parse_math()]
    assert texts(figure)["rows"][2] == "site_$ (12 groups): `cost_$`"


def test_text_of_a_plot_is_ascii(pyplot: Any) -> None:
    plan = ascii_plan()
    assert plan["design_plan_hash"] == ASCII_HASH
    assert plan_plot_cells(plan, "random_effects")["cells"][0]["factor"] == "`" + ASCII_NAME + "`"
    # The label of the factor leaves out the backquotes of the formula, and is
    # wrapped before its number of groups when it is wider than its cell.
    for which in ("random_effects", "ladder"):
        figure = plot_plan(plan, which)
        found = texts(figure)
        labels = found["columns"] if which == "random_effects" else found["rows"]
        assert labels[0].replace("\n", " ").startswith("<U+00E9>l<U+00E8>ve (12 groups)")
        drawn_texts = [t.get_text() for t in figure.findobj(lambda x: hasattr(x, "get_text"))]
        assert all(text.isascii() for text in drawn_texts)
    # As in the R package, a control character is written as its code point
    # too, so that every text is printable.
    assert ascii_text("a\tb\u00e9") == "a<U+0009>b<U+00E9>"


def test_a_factor_written_beside_its_parent_has_one_row_for_each_rung() -> None:
    rows = [
        {
            "rater": f"r{rater:02d}",
            "scene": scene,
            "z": float((rep * 7 + rater * 3) % 11),
            "score": None,
        }
        for rater in range(1, 17)
        for scene in "abcd"
        for rep in range(1, 6)
    ]
    plan = design_plan(pd.DataFrame(rows), "score ~ scene + z + (1 | rater) + (1 | rater:scene)")
    cells = [(c["rung"], c["factor"], c["term"]) for c in plan_plot_cells(plan, "ladder")["cells"]]
    assert len(set(cells)) == len(cells) == 4 * len(plan["design"]["rungs"])
