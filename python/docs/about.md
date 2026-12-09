---
description: How to cite the Python package mixedcheck, with its developer, licence, versioning and support.
---

# About

## Citing mixedcheck

If mixedcheck contributes to published work, please cite it:

````python exec="1"
# The reference, the BibTeX entry and the download link are all written from
# one string at build time, so the version cannot drift between them. It comes
# from mixedcheck.__version__, the version the package itself reports. The year
# is that of the first release. The download link is a self-contained data URI
# that carries exactly the entry the fenced block shows, so the two cannot
# disagree and no file has to be shipped beside the site.
#
# Until PyPI publishes the package, the reference ends with the address of this
# site, which is also the entry's `url`, since the PyPI project does not exist
# before then. On publication, https://pypi.org/project/mixedcheck/ takes both
# places. Once the first release has been archived, the repository's Zenodo
# concept DOI ends the reference instead, as a full https://doi.org/ link, and
# joins the entry as its `doi` field, with `url` still the PyPI project.
from urllib.parse import quote

import mixedcheck

version = mixedcheck.__version__
title = "mixedcheck: Design audits and random-effects plans for mixed-effects models"
site = "https://pablobernabeu.github.io/mixedcheck/python/"
# The entry protects the package name with braces, as the R package's entry
# does, so that a style that sets titles in sentence case leaves it as written.
bib_title = title.replace("mixedcheck", "{mixedcheck}", 1)

bibtex = "\n".join(
    [
        "@Manual{mixedcheck-py,",
        f"  title  = {{{bib_title}}},",
        "  author = {Pablo Bernabeu},",
        "  year   = {2026},",
        f"  note   = {{Python package version {version}}},",
        f"  url    = {{{site}}},",
        "}",
    ]
)

# A Markdown quote block, the form that every page of the family gives a
# reference in, worded as the R package's About page words its own: the title,
# then the version as a sentence of its own.
print(f"> Bernabeu, P. (2026). {title}. Python package version {version}.")
print(f"> <{site}>")
print()

# Printed as a fenced block, which Material highlights and gives a copy button,
# where raw HTML would get neither. Printing a fence from inside a fence is why
# the enclosing one takes four backticks.
print("```bibtex")
print(bibtex)
print("```")
print()

# safe="" is deliberate: the default would leave the slashes of the URL
# unescaped.
uri = "data:application/x-bibtex;charset=utf-8," + quote(bibtex, safe="")
print(
    f'You can <a href="{uri}" download="mixedcheck-py.bib">download the BibTeX '
    "entry</a>."
)
````

The source code is developed in the
[GitHub repository](https://github.com/pablobernabeu/mixedcheck), where GitHub
turns the machine-readable
[`CITATION.cff`](https://github.com/pablobernabeu/mixedcheck/blob/main/CITATION.cff)
into a ready-made citation through the *Cite this repository* button.

## The developer

mixedcheck is developed and maintained by
[Pablo Bernabeu](https://pablobernabeu.github.io), a researcher in the
Department of Education at the University of Oxford. His work spans cognitive
psychology and neuroscience, linguistics, education and digital technologies,
and research methods and open science, with hands-on experience in behavioural
and EEG experiments, corpus analysis, computational modelling and statistics. He
develops open, reproducible research software in R and Python, and is a Fellow
of the Software Sustainability Institute. His
[ORCID record](https://orcid.org/0000-0003-1083-2460) lists his other work.

This Python package has a feature-parity twin written in R. Its documentation
lives at the [mixedcheck (R) site](https://pablobernabeu.github.io/mixedcheck/r/).
The two packages share one registry of checks, one set of schemas and one set of
test fixtures. The parity harness of the repository checks that they agree on
every case of the shared test corpora and every fixture of the pathology zoo.

## Licence

mixedcheck is released under the MIT licence, a permissive licence that allows
use, modification and redistribution provided the copyright and licence notices
are kept. The full text is reproduced on this site's [licence page](licence.md).
The one exception is the list of the code points that Unicode 14.0 assigns,
which is derived from the Unicode Character Database and keeps the Unicode
License V3. The package's file COPYRIGHTS gives its notice, which the licence
page also reproduces.

## Versioning and archival

<!-- Once PyPI publishes the package, the first sentence reads 'Releases are
tagged on GitHub, published on PyPI and archived on Zenodo', with [PyPI] linked
to https://pypi.org/project/mixedcheck/, and the sentence 'The package is not
yet on PyPI.' is removed. -->

Releases are tagged on
[GitHub](https://github.com/pablobernabeu/mixedcheck/releases) and archived on
Zenodo. The package is not yet on PyPI. The R and Python packages are released
separately, so their versions can differ, although their first releases share
the version 0.1.1. The concept DOI of the Zenodo archive, which resolves to the
latest version, joins the citation above once the first release has been
archived. The [changelog](changelog.md) records what changed in each release.

## Contributing and support

Bugs and feature requests are best reported on the
[GitHub issues page](https://github.com/pablobernabeu/mixedcheck/issues), and
the
[contributing guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md)
explains how to run the checks and how the artefacts shared by the two packages
are vendored. A fixture of the pathology zoo or a small simulated data set is
the safest way to show a problem. Never attach the data of a study, an internal
results document or an internal sidecar to an issue, and keep in mind that a
shareable document, although filtered, is not anonymous data. A shareable output
that reveals what the privacy filter should have withheld is a security problem,
which the
[security policy](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/SECURITY.md)
asks you to report privately.
