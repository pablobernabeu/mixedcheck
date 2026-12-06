"""A griffe extension that writes the Sphinx markup of the docstrings as Markdown.

The docstrings of mixedcheck name other functions as :func:`audit` and classes
as :class:`Results`, the roles that Sphinx reads and that help() shows as they
are written. mkdocstrings renders a docstring as Markdown, which has no roles,
so the reference page would show ':func:' before each name, and the colon of a
role in the first line of a Returns section would end what griffe reads as the
name of the returned value. Before a docstring is parsed, this extension writes
each role as a cross-reference to the entry of its object on the reference
page, shown as `audit()` or `Results`, and a role whose name the package does
not export as plain code. It also writes a hyperlink of reStructuredText,
`text <url>`_, as a Markdown link. The source shown under each entry keeps the
docstrings as they are written.

mkdocs.yml loads the extension through the option extensions of the Python
handler of mkdocstrings.
"""

from __future__ import annotations

import re
from typing import Any

import griffe

# A role such as :func:`audit` or :class:`~mixedcheck.Results`, whose tilde
# asks for the last part of the name alone.
ROLE = re.compile(r":(?:py:)?(func|meth|class|exc|attr|data|obj|mod):`(~?)([\w.]+)`")
# A hyperlink of reStructuredText, whose text may run over two lines.
LINK = re.compile(r"`([^`<>]+?)\s*<(https?://[^\s<>`]+)>`__?")
# The roles of callables, which Sphinx shows with parentheses.
CALLABLE = {"func", "meth"}


class SphinxRoles(griffe.Extension):
    """Rewrite the Sphinx roles and reStructuredText links of each docstring."""

    def on_instance(self, *, obj: griffe.Object, **kwargs: Any) -> None:
        if obj.docstring is None:
            return
        package = obj.package
        # The package's __all__, which griffe has read by the time it visits
        # the modules that define the documented objects.
        exports = {str(name) for name in package.exports or ()}

        def markdown(match: re.Match[str]) -> str:
            kind, tilde, name = match.groups()
            shown = name.rsplit(".", 1)[-1] if tilde else name
            code = f"`{shown}()`" if kind in CALLABLE else f"`{shown}`"
            target = name.removeprefix(f"{package.name}.")
            return f"[{code}][{package.name}.{target}]" if target in exports else code

        value = ROLE.sub(markdown, obj.docstring.value)
        obj.docstring.value = LINK.sub(r"[\1](\2)", value)
