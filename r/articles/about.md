# About

## Citing mixedcheck

If mixedcheck contributes to published work, please cite it:

> Bernabeu, P. (2026). mixedcheck: Design audits and random-effects
> plans for mixed-effects models. R package version 0.1.1.
> <https://pablobernabeu.github.io/mixedcheck/r/>

```
@Manual{mixedcheck,
  title  = {{mixedcheck}: Design audits and random-effects plans for mixed-effects models},
  author = {Pablo Bernabeu},
  year   = {2026},
  note   = {R package version 0.1.1},
  url    = {https://pablobernabeu.github.io/mixedcheck/r/},
}
```

Copy BibTeX [Download
.bib](data:application/x-bibtex;charset=utf-8,%40Manual%7Bmixedcheck%2C%0A%20%20title%20%20%3D%20%7B%7Bmixedcheck%7D%3A%20Design%20audits%20and%20random-effects%20plans%20for%20mixed-effects%20models%7D%2C%0A%20%20author%20%3D%20%7BPablo%20Bernabeu%7D%2C%0A%20%20year%20%20%20%3D%20%7B2026%7D%2C%0A%20%20note%20%20%20%3D%20%7BR%20package%20version%200.1.1%7D%2C%0A%20%20url%20%20%20%20%3D%20%7Bhttps%3A%2F%2Fpablobernabeu.github.io%2Fmixedcheck%2Fr%2F%7D%2C%0A%7D)

In R, `citation("mixedcheck")` gives the same reference. The source code
is developed in the [GitHub
repository](https://github.com/pablobernabeu/mixedcheck), where GitHub
turns the machine-readable
[`CITATION.cff`](https://github.com/pablobernabeu/mixedcheck/blob/main/CITATION.cff)
into a ready-made citation through the *Cite this repository* button.

## The developer

mixedcheck is developed and maintained by [Pablo
Bernabeu](https://pablobernabeu.github.io), a researcher in the
Department of Education at the University of Oxford. His work spans
cognitive psychology and neuroscience, linguistics, education and
digital technologies, and research methods and open science, with
hands-on experience in behavioural and EEG experiments, corpus analysis,
computational modelling and statistics. He develops open, reproducible
research software in R and Python, and is a Fellow of the Software
Sustainability Institute. His [ORCID
record](https://orcid.org/0000-0003-1083-2460) lists his other work.

This R package has a feature-parity twin written in Python. Its
documentation lives at the [mixedcheck (Python)
site](https://pablobernabeu.github.io/mixedcheck/python/). The two
packages share one registry of checks, one set of schemas and one set of
test fixtures. The parity harness of the repository checks that they
agree on every case of the shared test corpora and every fixture of the
pathology zoo.

## Licence

mixedcheck is released under the MIT licence, a permissive licence that
allows use, modification and redistribution provided the copyright and
licence notices are kept. The full text is reproduced on this site’s
[licence page](https://pablobernabeu.github.io/mixedcheck/r/LICENSE.md).
The one exception is the list of the code points that Unicode 14.0
assigns, which is derived from the Unicode Character Database and keeps
the Unicode License V3. The package’s file
[COPYRIGHTS](https://github.com/pablobernabeu/mixedcheck/blob/main/r/inst/COPYRIGHTS)
gives its notice, and
`system.file("COPYRIGHTS", package = "mixedcheck")` gives its path in an
installed copy.

## Versioning and archival

The package is being submitted to CRAN, which registers a DOI for a
package when it publishes it. That DOI will name the R package across
all its versions, so the version in the citation identifies the release
used. The R and Python packages are released separately, so their
versions can differ, although their first releases share the version
0.1.1. Releases of the repository, which carry the Python twin as well,
are tagged on
[GitHub](https://github.com/pablobernabeu/mixedcheck/releases) and
archived on Zenodo. Zenodo gives each archived release a DOI of its own
and a concept DOI that resolves to the latest release. Neither Zenodo
DOI exists until the first release has been archived. The
[changelog](https://pablobernabeu.github.io/mixedcheck/r/news/index.md)
records what changed in each release.

## Contributing and support

Bugs and feature requests are best reported on the [GitHub issues
page](https://github.com/pablobernabeu/mixedcheck/issues), and the
[contributing
guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md)
explains how to run the checks and how the artefacts shared by the two
packages are vendored. A fixture of the pathology zoo or a small
simulated data set is the safest way to show a problem. Never attach the
data of a study, an internal results document or an internal sidecar to
an issue, and keep in mind that a shareable document, although filtered,
is not anonymous data. A shareable output that reveals what the privacy
filter should have withheld is a security problem, which the [security
policy](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/SECURITY.md)
asks you to report privately.
