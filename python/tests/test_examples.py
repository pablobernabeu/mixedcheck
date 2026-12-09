"""The examples in the docstrings of the exported functions run as written."""

from __future__ import annotations

import doctest

import pytest

import mixedcheck
from mixedcheck import (
    _audit,
    _declaration,
    _declare,
    _design,
    _formula_ir,
    _hash,
    _json_read,
    _json_write,
    _plan,
    _plan_describe,
    _plan_plot,
    _plan_text,
    _plan_validate,
    _registry,
    _results,
    _results_validate,
    _table,
    _vendored,
    _zoo,
)

MODULES = [
    _audit,
    _declaration,
    _declare,
    _design,
    _formula_ir,
    _hash,
    _json_read,
    _json_write,
    _plan,
    _plan_describe,
    _plan_plot,
    _plan_text,
    _plan_validate,
    _registry,
    _results,
    _results_validate,
    _table,
    _vendored,
    _zoo,
]


@pytest.mark.parametrize("module", MODULES, ids=[module.__name__ for module in MODULES])
def test_the_examples_run(module):
    # The example of plot_plan() draws a figure, so it runs where matplotlib
    # is installed, with the backend Agg, which needs no display.
    if module is _plan_plot:
        matplotlib = pytest.importorskip("matplotlib")
        matplotlib.use("Agg")
    finder = doctest.DocTestFinder()
    runner = doctest.DocTestRunner(optionflags=doctest.ELLIPSIS)
    globs = {name: getattr(mixedcheck, name) for name in mixedcheck.__all__}
    examples = 0
    for test in finder.find(module, globs=globs):
        examples += len(test.examples)
        runner.run(test)
    assert examples > 0
    assert runner.summarize(verbose=False).failed == 0


def test_every_exported_function_has_an_example():
    for name in mixedcheck.__all__:
        value = getattr(mixedcheck, name)
        if callable(value) and not isinstance(value, type):
            assert ">>>" in (value.__doc__ or ""), name
