"""The plots of a plan (docs/spec/documents.md, Plan, The description and the
plots of a plan): the random effects of the ceiling and of rung 0, and the
random effects of every rung of the ladder. Both packages compute the same
cells for each plot. This one draws them with matplotlib, which the extra
'plot' installs."""

from __future__ import annotations

import math
from collections.abc import Mapping
from dataclasses import dataclass, field
from typing import TYPE_CHECKING, Any

from mixedcheck._errors import format_integer
from mixedcheck._formula_ir import level_label, term_name_of
from mixedcheck._plan_describe import (
    INTERCEPT,
    PlanReading,
    complex_factor,
    components,
    factors_of,
)
from mixedcheck._plan_text import read_plan

if TYPE_CHECKING:
    from matplotlib.figure import Figure

PLOTS = ("random_effects", "ladder")

WHICH_MESSAGE = "'which' must be 'random_effects' or 'ladder'."

PLOT_EXTRA_MESSAGE = (
    "plot_plan() needs matplotlib, which the extra 'plot' installs: "
    'python -m pip install "mixedcheck[plot]".'
)

# The fill of each state, the colour of its label and the label, after the
# rules for figures of docs/design/02-decisions.md (Q5). The fills are blue
# #0072B2, vermillion #D55E00 and bluish green #009E73, each at least 3:1
# against white, or white with a grey outline for a state that needs no
# colour. The label in words tells every state apart without its colour,
# and a cell of the ladder that is absent has none. Each label reaches 4.5:1
# against its fill, so 'excluded' is black on vermillion.
BLUE = "#0072B2"
STATES = {
    "rung_0": (BLUE, "white", "in rung 0"),
    "excluded": ("#D55E00", "black", "excluded"),
    "constant": ("white", "black", "constant"),
    "not_all_vary": ("white", "black", "not all vary"),
    "correlated": (BLUE, "white", "correlated"),
    "uncorrelated": ("#009E73", "black", "uncorrelated"),
    "absent": ("white", "black", ""),
}
PLOT_STATES = {
    "random_effects": ("rung_0", "excluded", "constant", "not_all_vary"),
    "ladder": ("correlated", "uncorrelated", "absent"),
}
# The keys of the legend: one for each state that the plot draws and one
# for the frame of the protected cells when it draws any. A ladder with
# bindings adds one for the cells of availability, which read 'yes' or
# 'no'. The specification leaves these texts, the titles and the labels of
# the axes to the packages, which keep them alike.
KEYS = {
    "rung_0": "In rung 0",
    "excluded": "Excluded: left out of rung 0",
    "constant": "Constant within the groups",
    "not_all_vary": "Not every variable of the term varies within the groups",
    "correlated": "Correlated",
    "uncorrelated": "Uncorrelated",
    "absent": "Absent",
}
PROTECTED_KEY = "Protected"
AVAILABILITY_KEY = "Engine can express the rung: yes or no"
AVAILABILITY = {True: "yes", False: "no"}
TITLES = {
    "random_effects": ("Random effects of rung 0", "Grouping factor", "Term"),
    "ladder": ("Random effects of each rung", "Rung", "Random effect"),
}
# The title of the rows of a ladder that has a row for each binding below
# its random effects.
ENGINE_AXIS = "Random effect or engine"
OUTLINE = "#808080"
OUTLINE_WIDTH = 1.0
PROTECTED_WIDTH = 2.5
# The white gap on each side of a cell, as a share of the cell, which leaves
# room between the thick frames of two protected neighbours.
GAP = 0.08
# The size of the labels of the cells in points, the smallest and the
# largest width of a cell in inches and the height of a row in inches. A gap
# of ENGINE_GAP rows sets the rows of the engines apart from the random
# effects.
LABEL_SIZE = 8
CELL_WIDTHS = {"random_effects": 1.4, "ladder": 1.1}
WIDEST_CELL = 2.4
ROW_HEIGHT = 0.45
ENGINE_GAP = 0.5
# The width in inches beyond which the label of a row of the ladder is
# wrapped after the label of its factor, and the angle in degrees of the
# labels of the columns that are turned.
WRAP_WIDTH = 3.5
TURN = 30
# The width in inches beyond which the legend stands below the grid, the
# width of the figures of the R package's guides.
WIDEST_FIGURE = 7.0
# The keys of the legend, in units of the size of its text: the width and
# height of a box, the space between a box and its label and between two
# columns of keys, and the padding around the legend. The word in the box of
# the key of the engines is 7 points in size.
KEY_LENGTH = 2.5
KEY_HEIGHT = 1.2
KEY_PAD = 0.8
KEY_SPACING = 2.0
KEY_BORDER = 0.4
KEY_LABEL_SIZE = 7
# The space in inches that the first estimate of the size of the figure
# leaves around the grid and its labels.
SPACE = 0.3


def plot_plan(plan: Any, which: str = "random_effects") -> Figure:
    """Plot the random effects of a plan.

    Draws one of two plots of a plan as a grid of cells. 'random_effects', the
    default, has a column for each grouping factor of the ceiling and a row
    for the intercept and for each fixed term. A cell reads 'in rung 0' when
    rung 0 holds that random effect. It reads 'excluded' when the ceiling
    holds it and rung 0 leaves it out, because the design does not hold
    enough information to estimate it. Where the ceiling has no random slope
    of the term, the cell reads 'constant' for a term of one variable, which
    the plan treats as constant within the groups. It reads 'not all vary'
    for an interaction some of whose variables do not vary within them.

    'ladder' has a column for each rung and a row for each random effect of
    any rung, the same random effect whatever the order in which a rung
    writes the variables of its term. A cell reads 'correlated' when the rung
    holds the random effect together with its correlations with the other
    random effects of its grouping factor. It reads 'uncorrelated' when the
    rung holds it without them, and is blank when the rung does not hold it.
    Below these, set apart by a gap, a row for each execution binding reads
    'yes' for each rung that its engine can express and 'no' for the others.

    The cells are blue for 'in rung 0' and 'correlated', vermillion for
    'excluded' and bluish green for 'uncorrelated'. The others are white with
    a grey outline, and a white gap separates each cell from its neighbours.
    The words tell the states apart without the colours. A thick black frame
    marks each cell that holds a random effect that the plan protects.

    The legend explains the states that the plot draws. Its key for the
    protected random effects is a blue box with the thick frame. Since only
    their words tell white cells apart, the keys for 'constant' and 'not all
    vary' read those words, and the key for the engines reads 'yes'. The
    legend stands on the right of the grid when it takes at most half the
    width of the figure and the figure stays at most 7 inches wide.
    Otherwise it stands below the grid.

    Each grouping factor is labelled with its grouping variables, joined by
    ':' without the backquotes of the formula. A factor of the ceiling also
    shows its number of groups in short form, such as '12 groups', 'fewer
    than 10 groups' or 'groups withheld'. Every text is ASCII, with any other
    character written as its code point, such as ``<U+00E9>``, and no text is
    read as mathematics. The figure is sized to its labels, which keep their
    size. A long label of a row of the ladder is wrapped after the label of
    its factor. A label of a column wider than its cell is wrapped before the
    number of groups, or rotated when the wrapped label is still too wide.

    The plot reads the plan alone, never the data, so it cannot read the
    outcome. It needs matplotlib, which the extra 'plot' installs, and is drawn
    on a new figure from ``matplotlib.pyplot.subplots()``, which is returned
    and not shown. The figure stays open in pyplot until
    ``matplotlib.pyplot.close(figure)`` closes it, and later pyplot calls draw
    on it while it is the current figure, so a script that draws many plans
    closes each figure after saving it.

    Args:
        plan: A plan, as :func:`validate_plan` accepts it.
        which: 'random_effects' or 'ladder'.

    Returns:
        The matplotlib Figure that holds the plot.

    Raises:
        MixedcheckError: The errors of :func:`validate_plan`.
        TypeError: A plan that is neither a path nor a dict.
        ValueError: A ``which`` that is not 'random_effects' or 'ladder'.
        ImportError: matplotlib is not installed.

    Examples:
        >>> import matplotlib.pyplot as plt
        >>> fixture = pathology_zoo("Z05N")
        >>> plan = design_plan(fixture["data"], fixture["formula"], fixture["declaration"])
        >>> figure = plot_plan(plan, which="ladder")
        >>> figure.axes[0].get_title()
        'Random effects of each rung'
        >>> plt.close(figure)
    """
    check_which(which)
    reading = PlanReading(read_plan(plan))
    found = cells_of(reading, which)
    try:
        import matplotlib.pyplot as plt
    except ImportError as err:
        raise ImportError(PLOT_EXTRA_MESSAGE) from err
    grid = grid_of(reading, which, found)
    layout = layout_of(grid, which)
    figure, axes = plt.subplots(figsize=layout.size, layout="constrained")
    for x, y, state, label, protected in grid.boxes:
        draw_cell(axes, x, grid.top(y), state, label, protected)
    label_axes(axes, grid, layout)
    draw_legend(figure, grid, layout)
    fit_figure(figure, axes, layout.grid_width, layout.grid_height)
    return figure


@dataclass
class Grid:
    """What a plot draws. ``rows`` and ``columns`` hold the labels of the rows
    and of the columns on one line, and ``wrapped_rows`` and
    ``wrapped_columns`` the same labels wrapped. ``first`` is the number of
    rows of random effects, before those of the engines. ``boxes`` holds the
    boxes as (column, row, state, label, protected), ``keys`` the keys of the
    legend as (label, kind) and ``titles`` the title and the titles of the
    axes."""

    rows: list[str]
    wrapped_rows: list[str]
    columns: list[str]
    wrapped_columns: list[str]
    first: int
    boxes: list[tuple[int, int, str, str, bool]] = field(default_factory=list)
    keys: list[tuple[str, str]] = field(default_factory=list)
    titles: tuple[str, str, str] = ("", "", "")

    def top(self, row: int) -> float:
        """The top of a row, counted from the top of the grid in rows, the rows
        of the engines lying a gap lower."""
        return row + (ENGINE_GAP if row >= self.first else 0.0)

    def depth(self) -> float:
        """The depth of the grid in rows, with the gap above the rows of the
        engines when it has any."""
        return len(self.rows) + (ENGINE_GAP if len(self.rows) > self.first else 0.0)


@dataclass
class Layout:
    """How a plot is laid out. ``rows`` and ``columns`` are the labels that it
    draws, and ``turned`` tells whether the labels of the columns are turned.
    ``below`` tells whether the legend stands below the grid, in
    ``key_columns`` columns, and ``key_length`` gives the width of the box of
    each key in units of the size of the text of the legend. ``grid_width``
    and ``grid_height`` give the size of the grid in inches, and ``size`` a
    first estimate of the size of the figure."""

    rows: list[str]
    columns: list[str]
    turned: bool
    below: bool
    key_columns: int
    key_length: float
    grid_width: float
    grid_height: float
    size: tuple[float, float]


def grid_of(reading: PlanReading, which: str, found: Mapping[str, Any]) -> Grid:
    """The rows, the columns, the boxes and the keys of a plot from its
    cells."""
    if which == "random_effects":
        factors = factors_of(reading.ceiling)
        terms = [INTERCEPT] + [t["name"] for t in reading.fixed_terms()]
        rows = [ascii_text(term) for term in terms]
        grid = Grid(
            rows=rows,
            wrapped_rows=list(rows),
            columns=[factor_label(reading, f) for f in factors],
            wrapped_columns=[factor_label(reading, f, "\n") for f in factors],
            first=len(rows),
        )
        places = [(factors.index(c["factor"]), terms.index(c["term"])) for c in found["cells"]]
    else:
        order = [(factor, name) for factor, _, name, _ in ladder_components(reading)]
        heads = [factor_label(reading, f) + ":" for f, _ in order]
        terms = [ascii_text(term) for _, term in order]
        grid = Grid(
            rows=[h + " " + t for h, t in zip(heads, terms, strict=True)],
            wrapped_rows=[h + "\n" + t for h, t in zip(heads, terms, strict=True)],
            columns=[str(k) for k in range(len(reading.rungs))],
            wrapped_columns=[str(k) for k in range(len(reading.rungs))],
            first=len(order),
        )
        places = [(c["rung"], order.index((c["factor"], c["term"]))) for c in found["cells"]]
        # Below the random effects, a row for each binding, whose records of
        # availability come binding by binding.
        for entry in reading.plan["bindings"]:
            binding = entry["binding"]
            engine = binding["engine"]["name"] + " " + binding["engine"]["version"]
            label = ascii_text(engine + " (" + binding["language"] + ")")
            grid.rows.append(label)
            grid.wrapped_rows.append(label)
    for cell, (x, y) in zip(found["cells"], places, strict=True):
        grid.boxes.append((x, y, cell["state"], STATES[cell["state"]][2], cell["protected"]))
    for i, record in enumerate(found["availability"]):
        y = grid.first + i // len(reading.rungs)
        grid.boxes.append(
            (record["rung"], y, "availability", AVAILABILITY[record["available"]], False)
        )
    drawn = {c["state"] for c in found["cells"]}
    grid.keys = [(KEYS[state], state) for state in PLOT_STATES[which] if state in drawn]
    if any(c["protected"] for c in found["cells"]):
        grid.keys.append((PROTECTED_KEY, "protected"))
    if found["availability"]:
        grid.keys.append((AVAILABILITY_KEY, "availability"))
    title, xlabel, ylabel = TITLES[which]
    grid.titles = (title, xlabel, ENGINE_AXIS if len(grid.rows) > grid.first else ylabel)
    return grid


def layout_of(grid: Grid, which: str) -> Layout:
    """The layout of a plot, from the sizes of its texts measured from their
    glyphs. Every label keeps its size. A cell is wide enough for its label
    within the gaps and, up to WIDEST_CELL, for the label of its column, which
    is wrapped before its number of groups or turned when it is wider. A row
    of the ladder is wrapped after the label of its factor when it is wider
    than WRAP_WIDTH. The grid is at least as wide as the title, which is
    centred over it and so never reaches a legend on the right. The legend
    stands on the right of the grid when it takes at most half the width of
    the figure, as in the R package, and the figure stays at most
    WIDEST_FIGURE inches wide. Otherwise it stands below the grid, in as many
    columns as the width of the figure allows."""
    import matplotlib.pyplot as plt
    from matplotlib.font_manager import FontProperties
    from matplotlib.textpath import TextToPath

    measure = TextToPath()

    def width(text: str, size: Any, weight: str = "normal") -> float:
        lines = text.split("\n")
        font = FontProperties(size=size, weight=weight)
        return max(
            float(measure.get_text_width_height_descent(line, font, ismath=False)[0]) / 72
            for line in lines
        )

    tick = plt.rcParams["xtick.labelsize"]
    line = FontProperties(size=tick).get_size_in_points() / 72
    key_size = FontProperties(size=plt.rcParams["legend.fontsize"]).get_size_in_points() / 72
    rows = [
        wrapped if width(row, tick) > WRAP_WIDTH else row
        for row, wrapped in zip(grid.rows, grid.wrapped_rows, strict=True)
    ]
    inside = [label for *_, label, _ in grid.boxes if label]
    label_width = max((width(label, LABEL_SIZE) for label in inside), default=0.0)
    cell_width = max(CELL_WIDTHS[which], label_width / (1 - 2 * GAP) + 0.12)
    columns = grid.columns
    longest = max((width(label, tick) for label in columns), default=0.0)
    if longest + 0.2 > WIDEST_CELL:
        wrapped = max((width(label, tick) for label in grid.wrapped_columns), default=0.0)
        if wrapped + 0.2 <= WIDEST_CELL:
            columns, longest = grid.wrapped_columns, wrapped
    cell_width = max(cell_width, min(longest + 0.2, WIDEST_CELL))
    title = width(grid.titles[0], plt.rcParams["axes.titlesize"], "bold")
    cell_width = max(cell_width, (title + 0.2) / len(columns))
    row_width = max((width(row, tick) for row in rows), default=0.0)
    # The box of each key is KEY_LENGTH long, or long enough for the widest
    # word that a key reads with 0.05 inches on each side.
    words = [key_word(kind) for _, kind in grid.keys]
    key_length = max(
        KEY_LENGTH,
        max((width(word, KEY_LABEL_SIZE) + 0.1 for word in words if word), default=0.0) / key_size,
    )
    key_widths = [
        (key_length + KEY_PAD) * key_size + width(label, plt.rcParams["legend.fontsize"])
        for label, _ in grid.keys
    ]
    legend_width = max(key_widths, default=0.0) + 2 * KEY_BORDER * key_size
    beside = row_width + 3 * line + SPACE
    wide = beside + cell_width * len(columns) + legend_width + SPACE
    below = legend_width > 0.5 * wide or wide > WIDEST_FIGURE
    key_columns = 1
    if below:
        room = beside + cell_width * len(columns)
        ranked = sorted(key_widths, reverse=True)
        while key_columns < len(key_widths):
            widest = ranked[: key_columns + 1]
            if sum(widest) + KEY_SPACING * key_size * key_columns > room:
                break
            key_columns += 1
        needed = sum(ranked[:key_columns]) + KEY_SPACING * key_size * (key_columns - 1) + SPACE
        cell_width = max(cell_width, (needed - beside) / len(columns))
    turned = longest > cell_width - 0.1
    grid_width = cell_width * len(columns)
    grid_height = ROW_HEIGHT * grid.depth()
    # A first estimate of the size of the figure, which leaves room on the left
    # for a turned label of the first column, and which fit_figure() then
    # corrects.
    lines = max(label.count("\n") + 1 for label in columns)
    reach = longest * math.cos(math.radians(TURN)) - cell_width / 2 if turned else 0.0
    depth = longest * math.sin(math.radians(TURN)) + line if turned else lines * line
    figure_width = max(beside, reach + SPACE) + grid_width + SPACE
    figure_height = grid_height + depth + 5 * line + SPACE
    entries = len(grid.keys) * KEY_HEIGHT * key_size * 1.6
    if below:
        figure_height += math.ceil(len(grid.keys) / key_columns) * KEY_HEIGHT * key_size * 1.6
    else:
        figure_width += legend_width
        figure_height = max(figure_height, entries + 3 * line)
    return Layout(
        rows=rows,
        columns=columns,
        turned=turned,
        below=below,
        key_columns=key_columns,
        key_length=key_length,
        grid_width=grid_width,
        grid_height=grid_height,
        size=(figure_width, figure_height),
    )


def draw_cell(axes: Any, x: int, y: float, state: str, label: str, protected: bool) -> None:
    """A cell at column x and the top y: a rectangle within a white gap, in
    the fill of its state, with its label in the middle. A protected cell is
    framed in thick black, and any other white cell is outlined in grey."""
    from matplotlib.patches import Rectangle

    fill, ink, _ = STATES.get(state, ("white", "black", ""))
    edge, line_width = outline(fill, protected)
    axes.add_patch(
        Rectangle(
            (x + GAP, y + GAP),
            1 - 2 * GAP,
            1 - 2 * GAP,
            facecolor=fill,
            edgecolor=edge,
            linewidth=line_width,
        )
    )
    if label:
        axes.text(
            x + 0.5,
            y + 0.5,
            label,
            ha="center",
            va="center",
            color=ink,
            fontsize=LABEL_SIZE,
            parse_math=False,
        )


def label_axes(axes: Any, grid: Grid, layout: Layout) -> None:
    """The labels of the rows and of the columns, which are never read as
    mathematics, the title, in bold as in the R package, and the titles of
    the axes."""
    axes.set_xlim(0, len(layout.columns))
    axes.set_ylim(grid.depth(), 0)
    axes.set_xticks([k + 0.5 for k in range(len(layout.columns))])
    axes.set_xticklabels(
        layout.columns,
        rotation=TURN if layout.turned else 0,
        ha="right" if layout.turned else "center",
        rotation_mode="anchor" if layout.turned else "default",
        parse_math=False,
    )
    axes.set_yticks([grid.top(k) + 0.5 for k in range(len(layout.rows))])
    axes.set_yticklabels(layout.rows, parse_math=False)
    axes.tick_params(length=0)
    for spine in axes.spines.values():
        spine.set_visible(False)
    title, xlabel, ylabel = grid.titles
    axes.set_title(title, fontweight="bold")
    axes.set_xlabel(xlabel)
    axes.set_ylabel(ylabel)


def draw_legend(figure: Any, grid: Grid, layout: Layout) -> None:
    """The legend of the figure, on the right of the grid or below it. It
    has a box for each state that the plot draws, which reads the word of
    the state when the box is white, a blue box with the thick frame for the
    protected cells and a white box that reads 'yes' for the engines. Since
    matplotlib fills the columns of a legend one after the
    other, the keys of a legend below are given column by column, which lays
    them out line by line in their order."""
    from matplotlib.legend_handler import HandlerPatch
    from matplotlib.patches import Patch
    from matplotlib.text import Text

    class WordHandler(HandlerPatch):
        """The box of a key that reads a word in its middle."""

        def __init__(self, word: str) -> None:
            super().__init__()
            self.word = word

        def create_artists(
            self,
            legend: Any,
            orig_handle: Any,
            xdescent: float,
            ydescent: float,
            width: float,
            height: float,
            fontsize: float,
            trans: Any,
        ) -> list[Any]:
            artists = super().create_artists(
                legend, orig_handle, xdescent, ydescent, width, height, fontsize, trans
            )
            word = Text(
                width / 2 - xdescent,
                height / 2 - ydescent,
                self.word,
                ha="center",
                va="center",
                fontsize=KEY_LABEL_SIZE,
                color="black",
                parse_math=False,
                transform=trans,
            )
            return [*artists, word]

    handles: list[Any] = []
    handler_map: dict[Any, Any] = {}
    for label, kind in grid.keys:
        if kind == "protected":
            fill = BLUE
            edge, line_width = outline(fill, True)
        else:
            fill = "white" if kind == "availability" else STATES[kind][0]
            edge, line_width = outline(fill, False)
        handle = Patch(facecolor=fill, edgecolor=edge, linewidth=line_width, label=label)
        word = key_word(kind)
        if word:
            handler_map[handle] = WordHandler(word)
        handles.append(handle)
    columns = layout.key_columns
    lines = math.ceil(len(handles) / columns)
    ordered = [
        handles[j * columns + k]
        for k in range(columns)
        for j in range(lines)
        if j * columns + k < len(handles)
    ]
    figure.legend(
        handles=ordered,
        handler_map=handler_map,
        loc="outside lower center" if layout.below else "outside right upper",
        ncols=columns,
        frameon=False,
        handlelength=layout.key_length,
        handleheight=KEY_HEIGHT,
        handletextpad=KEY_PAD,
        columnspacing=KEY_SPACING,
        borderpad=KEY_BORDER,
    )


def fit_figure(figure: Any, axes: Any, width: float, height: float) -> None:
    """Sizes the figure so that the grid of its axes, which the layout places
    within the labels, the title and the legend, is ``width`` by ``height``
    inches, and every text lies within the figure."""
    for _ in range(4):
        figure.draw_without_rendering()
        size = figure.get_size_inches()
        box = axes.get_position()
        grow = (width - box.width * size[0], height - box.height * size[1])
        extent = figure.get_tightbbox()
        # Any text that still lies outside the figure widens it on that side.
        over = max(0.0, -extent.x0) + max(0.0, extent.x1 - size[0])
        upper = max(0.0, -extent.y0) + max(0.0, extent.y1 - size[1])
        if max(abs(grow[0]), abs(grow[1]), over, upper) < 0.005:
            return
        figure.set_size_inches(size[0] + grow[0] + over, size[1] + grow[1] + upper)


def key_word(kind: str) -> str:
    """The word that the box of a key of the legend reads: since only their
    words tell white cells apart, the word of a state whose cells are white,
    'yes' for the cells of availability, and none for the other keys."""
    if kind == "availability":
        return AVAILABILITY[True]
    if kind not in STATES:
        return ""
    fill, _, word = STATES[kind]
    return word if fill == "white" else ""


def outline(fill: str, protected: bool) -> tuple[str, float]:
    """The colour and width of the edge of a cell or of a box of the legend:
    a thick black frame when it is protected, a grey outline when it is white
    and none otherwise."""
    if protected:
        return "black", PROTECTED_WIDTH
    if fill == "white":
        return OUTLINE, OUTLINE_WIDTH
    return "none", 0.0


def plan_plot_cells(plan: Any, which: str) -> dict[str, list[dict[str, Any]]]:
    """The cells of a plot of a plan, which both packages compute identically:
    ``cells``, a list of records, and ``availability``, a list of records,
    empty for 'random_effects'. A record of 'random_effects' holds factor,
    levels, the plan's count of the levels as recorded, term, state and
    protected, and a record of 'ladder' rung, counted from 0, factor, term,
    state and protected. A record of availability holds engine, version, rung
    and available. The records are in the order of the specification."""
    check_which(which)
    return cells_of(PlanReading(read_plan(plan)), which)


def check_which(which: Any) -> None:
    """A ValueError for a ``which`` that names no plot."""
    if not isinstance(which, str) or which not in PLOTS:
        raise ValueError(WHICH_MESSAGE)


def cells_of(reading: PlanReading, which: str) -> dict[str, list[dict[str, Any]]]:
    """The cells and the availability of a plot of a plan that has been
    read."""
    if which == "random_effects":
        return {"cells": random_effects_cells(reading), "availability": []}
    return {"cells": ladder_cells(reading), "availability": availability_records(reading)}


def term_key(term: Mapping[str, Any]) -> frozenset[tuple[str, str | None]]:
    """What makes the terms of two components the same: the set of their
    variables, each with the label of the level that it carries, whatever the
    order in which the terms write them."""
    return frozenset(
        (v["variable"], level_label(v["level"]) if "level" in v else None)
        for v in term["variables"]
    )


def random_effects_cells(reading: PlanReading) -> list[dict[str, Any]]:
    """One cell for each grouping factor of the ceiling in IR order and each
    row, the intercept and then every other fixed term in term order. A cell
    is 'rung_0' when rung 0 has the component and 'excluded' when the
    ceiling has it and rung 0 does not. Otherwise it is 'constant' for a term
    of one variable and 'not_all_vary' for a term of several."""
    rung = {(c.factor, term_key(c.term)) for c in components(reading.rungs[0])}
    ceiling = {(c.factor, term_key(c.term)) for c in reading.ceiling_components}
    rows = [{"name": INTERCEPT, "variables": []}, *reading.fixed_terms()]
    cells = []
    for factor in factors_of(reading.ceiling):
        for term in rows:
            key = (factor, term_key(term))
            if key in rung:
                state = "rung_0"
            elif key in ceiling:
                state = "excluded"
            else:
                state = "not_all_vary" if len(term["variables"]) >= 2 else "constant"
            cells.append(
                {
                    "factor": factor,
                    "levels": reading.count_of(factor),
                    "term": term["name"],
                    "state": state,
                    "protected": cell_protected(reading, factor, term, state),
                }
            )
    return cells


def ladder_components(
    reading: PlanReading,
) -> list[tuple[str, frozenset[tuple[str, str | None]], str, Mapping[str, Any]]]:
    """The components of any rung as (factor, the key of the term, the name of
    the term, the term where it first appears). They are ordered by factor,
    those of the ceiling in IR order, each complex factor after its parent
    and any other factor after them. Within a factor, the intercept comes
    first and the other terms follow in the order in which they first
    appear."""
    seen: dict[str, dict[frozenset[tuple[str, str | None]], Mapping[str, Any]]] = {}
    for ir in reading.rungs:
        for c in components(ir):
            seen.setdefault(c.factor, {}).setdefault(term_key(c.term), c.term)
    ceiling = factors_of(reading.ceiling)
    children: dict[str, list[str]] = {f: [] for f in ceiling}
    others = []
    for factor in seen:
        if factor in children:
            continue
        grouping = reading.groupings[factor]
        parent = next((f for f in ceiling if reading.groupings[f] == grouping[:-1]), None)
        if parent is not None and complex_factor(grouping, reading.rungs[0]):
            children[parent].append(factor)
        else:
            others.append(factor)
    order = []
    for factor in ceiling:
        order += [factor, *children[factor]]
    order += others
    found = []
    for factor in order:
        terms = seen.get(factor, {})
        keys = [k for k in terms if not k] + [k for k in terms if k]
        found += [(factor, k, component_name(reading, terms[k]), terms[k]) for k in keys]
    return found


def component_name(reading: PlanReading, term: Mapping[str, Any]) -> str:
    """The name of the term of a component: that of the fixed term with the
    same set of variables, each variable followed by the level that it
    carries, or the term's own name when no fixed term has that set."""
    if not term["variables"]:
        return INTERCEPT
    labels = {
        v["variable"]: level_label(v["level"]) if "level" in v else None for v in term["variables"]
    }
    for fixed in reading.fixed_terms():
        variables = [v["variable"] for v in fixed["variables"]]
        if len(variables) == len(labels) and set(variables) == set(labels):
            return term_name_of(variables, [labels[v] for v in variables])
    return str(term["name"])


def ladder_cells(reading: PlanReading) -> list[dict[str, Any]]:
    """One cell for each rung and each component of any rung. A cell is
    'correlated' when the rung holds the component in a random term of two
    or more terms, 'uncorrelated' when it holds it in a random term of one,
    and 'absent' otherwise."""
    order = ladder_components(reading)
    cells = []
    for k, ir in enumerate(reading.rungs):
        held = {(c.factor, term_key(c.term)): c.terms for c in components(ir)}
        for factor, key, name, term in order:
            width = held.get((factor, key))
            state = "absent" if width is None else "correlated" if width >= 2 else "uncorrelated"
            cells.append(
                {
                    "rung": k,
                    "factor": factor,
                    "term": name,
                    "state": state,
                    "protected": cell_protected(reading, factor, term, state),
                }
            )
    return cells


def cell_protected(reading: PlanReading, factor: str, term: Mapping[str, Any], state: str) -> bool:
    """Whether a cell is protected. It must not be absent, and a protected
    component must have its factor and the set of variables of its term. For
    the intercept of a complex factor, a protected component may instead
    have the factor's parent and its last grouping variable."""
    if state == "absent":
        return False
    variables = {v["variable"] for v in term["variables"]}
    grouping = reading.groupings[factor]
    parent = None
    if not variables and complex_factor(grouping, reading.rungs[0]):
        parent = next((f for f, g in reading.groupings.items() if g == list(grouping[:-1])), None)
    for c in reading.design.get("protected", []):
        if c["factor"] == factor and set(c["variables"]) == variables:
            return True
        if parent is not None and c["factor"] == parent and c["variables"] == [grouping[-1]]:
            return True
    return False


def availability_records(reading: PlanReading) -> list[dict[str, Any]]:
    """For each binding and each rung, whether the engine can express the
    rung."""
    records = []
    for entry in reading.plan["bindings"]:
        binding = entry["binding"]
        for k, rung in enumerate(binding["rungs"]):
            records.append(
                {
                    "engine": binding["engine"]["name"],
                    "version": binding["engine"]["version"],
                    "rung": k,
                    "available": rung["availability"]["value"] == "available",
                }
            )
    return records


def groups_text(value: Any) -> str:
    """The number of groups of a factor in short form: '1 group', 'n
    groups', 'fewer than k groups' for a count below k, or 'groups withheld'
    for a count that the privacy filter suppressed by another rule."""
    if isinstance(value, dict) and "below" in value:
        return "fewer than " + format_integer(value["below"]) + " groups"
    if isinstance(value, dict):
        return "groups withheld"
    return "1 group" if value == 1 else format_integer(value) + " groups"


def factor_label(reading: PlanReading, factor: str, space: str = " ") -> str:
    """The label of a grouping factor in ASCII: its grouping variables joined
    by ':', without the backquotes of the formula. For a factor of the
    ceiling, its number of groups follows between brackets after ``space``,
    which is a space or, for a label wrapped onto two lines, a line feed."""
    grouping = reading.groupings.get(factor)
    label = ascii_text(factor if grouping is None else ":".join(grouping))
    if factor in reading.counts:
        label += space + "(" + groups_text(reading.count_of(factor)) + ")"
    return label


def ascii_text(text: str) -> str:
    """Text with each character outside printable ASCII, a control character
    included, written as <U+XXXX>, as the R package writes it, so that every
    text of a plot is ASCII."""
    return "".join(ch if 0x20 <= ord(ch) <= 0x7E else f"<U+{ord(ch):04X}>" for ch in text)
