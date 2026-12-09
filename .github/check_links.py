"""Resolve every internal link in a built documentation site against the page it sits on.

The bug this exists to catch is a link that is correct from the site root and broken
everywhere else. pkgdown renders a footer component verbatim into every page without
adjusting a relative href for the page's depth, so `[MIT licence](LICENSE.html)` reaches
`/pkg/LICENSE.html` from the home page and `/pkg/articles/LICENSE.html` from an article.
That went unnoticed across five sites because the obvious check, asking whether
`LICENSE.html` exists at the root, passes. A link has to be resolved against the
directory of the page that carries it, which is what this does.

Usage:

    python check_links.py <built-site-dir> [--prefix /pkg] [--anchors]

`--prefix` is the path GitHub Pages serves the site under, so that a root-relative href
such as `/pilotr/r/LICENSE.html` can be resolved back to a file in the tree. Give it the
prefix that corresponds to the directory you passed, for example `/pilotr/r` for a
pkgdown site staged under `site/r`. Without it, root-relative hrefs are reported as
unresolvable rather than silently skipped, since those are exactly the ones that go wrong.

`--anchors` additionally checks that a `#fragment` names an id that exists on the target
page. It is off by default because a page whose anchors are written by JavaScript will
report false positives.

Exit status is 1 if anything failed, so this can gate a build.
"""

from __future__ import annotations

import argparse
import os
import posixpath
import re
import sys
from html.parser import HTMLParser
from urllib.parse import unquote, urlsplit

# Attributes that carry a URL we can resolve to a file in the tree. srcset is deliberately
# left out: it holds a comma-separated candidate list with descriptors, which is a parsing
# job of its own and has never been the source of one of these bugs.
URL_ATTRS = {
    "a": "href",
    "link": "href",
    "area": "href",
    "img": "src",
    "script": "src",
    "iframe": "src",
    "source": "src",
    "embed": "src",
}

# Schemes that leave the site, plus the in-page and inline forms.
EXTERNAL = re.compile(r"^(?:[a-z][a-z0-9+.-]*:|//)", re.I)


class LinkCollector(HTMLParser):
    """Collect (tag, url, line) for every attribute that points somewhere."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.links: list[tuple[str, str, int]] = []
        self.ids: set[str] = set()

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        d = dict(attrs)
        if "id" in d and d["id"]:
            self.ids.add(d["id"])
        # pkgdown gives every heading an anchor whose href is the id it links to, and
        # mkdocs-material does the same, so a heading contributes both sides of a pair.
        attr = URL_ATTRS.get(tag)
        if attr and d.get(attr):
            self.links.append((tag, d[attr], self.getpos()[0]))


def collect(path: str) -> tuple[list[tuple[str, str, int]], set[str]]:
    parser = LinkCollector()
    with open(path, encoding="utf-8", errors="replace") as fh:
        parser.feed(fh.read())
    return parser.links, parser.ids


def target_file(root: str, rel_dir: str, url: str, prefix: str | None) -> str | None:
    """Map a URL written on a page in `rel_dir` to a path under `root`, or None.

    Returns None when the URL leaves the site or cannot be placed, which the caller
    treats as a failure only for the root-relative case.
    """
    path = urlsplit(url).path
    if not path:
        return None
    if path.startswith("/"):
        if prefix is None:
            return None
        # A root-relative href is written against the Pages project root, so the site's
        # own prefix has to come off before the rest can be found in the tree.
        pref = "/" + prefix.strip("/")
        if not (path == pref or path.startswith(pref + "/")):
            return None
        rest = path[len(pref):].lstrip("/")
        return os.path.join(root, *unquote(rest).split("/")) if rest else root
    resolved = posixpath.normpath(posixpath.join(rel_dir.replace(os.sep, "/"), path))
    if resolved.startswith(".."):
        return None
    return os.path.join(root, *unquote(resolved).split("/"))


def exists(target: str) -> str | None:
    """Return the file a target resolves to, following the directory-index convention."""
    if os.path.isfile(target):
        return target
    if os.path.isdir(target):
        index = os.path.join(target, "index.html")
        if os.path.isfile(index):
            return index
    return None


def check(root: str, prefix: str | None, check_anchors: bool) -> int:
    root = os.path.abspath(root)
    pages = [
        os.path.join(dirpath, name)
        for dirpath, _, names in os.walk(root)
        for name in names
        if name.endswith(".html")
    ]
    if not pages:
        print(f"no .html files under {root}", file=sys.stderr)
        return 1

    ids_cache: dict[str, set[str]] = {}
    failures: list[str] = []
    checked = 0

    for page in sorted(pages):
        rel_page = os.path.relpath(page, root)
        rel_dir = os.path.dirname(rel_page)
        links, ids = collect(page)
        ids_cache[os.path.normcase(page)] = ids

        for tag, url, line in links:
            if EXTERNAL.match(url) or url.startswith("#") or not url.strip():
                continue
            checked += 1
            target = target_file(root, rel_dir, url, prefix)
            if target is None:
                if url.startswith("/"):
                    hint = (
                        "root-relative, and no --prefix was given"
                        if prefix is None
                        else f"root-relative, and outside the --prefix {prefix}"
                    )
                    failures.append(f"{rel_page}:{line}  <{tag} {url}>  {hint}")
                else:
                    failures.append(f"{rel_page}:{line}  <{tag} {url}>  escapes the site root")
                continue
            found = exists(target)
            if found is None:
                failures.append(f"{rel_page}:{line}  <{tag} {url}>  no such file")
                continue
            if check_anchors:
                frag = urlsplit(url).fragment
                key = os.path.normcase(found)
                if frag:
                    if key not in ids_cache:
                        ids_cache[key] = collect(found)[1]
                    if frag not in ids_cache[key]:
                        failures.append(
                            f"{rel_page}:{line}  <{tag} {url}>  target has no id '{frag}'"
                        )

    print(f"{len(pages)} pages, {checked} internal links checked")
    if failures:
        print(f"\n{len(failures)} broken:\n")
        for f in failures:
            print("  " + f)
        return 1
    print("all internal links resolve from the page that carries them")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("site", help="the built site directory")
    ap.add_argument("--prefix", help="the path the site is served under, e.g. /pilotr/r")
    ap.add_argument(
        "--anchors",
        action="store_true",
        help="also check that a #fragment names an id on the target page",
    )
    args = ap.parse_args()
    return check(args.site, args.prefix, args.anchors)


if __name__ == "__main__":
    raise SystemExit(main())
