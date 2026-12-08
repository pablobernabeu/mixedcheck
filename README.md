# mixedcheck

<img src="r/man/figures/logo.png" align="right" height="150" alt="mixedcheck hex logo" />

<!-- On release day, add the CRAN status badge
[![CRAN status](https://www.r-pkg.org/badges/version/mixedcheck)](https://CRAN.R-project.org/package=mixedcheck)
and the PyPI badge
[![PyPI](https://img.shields.io/pypi/v/mixedcheck.svg)](https://pypi.org/project/mixedcheck/)
after python-tests, and end the block with the Zenodo DOI badge
[![DOI 10.5281/zenodo.NNN](https://zenodo.org/badge/DOI/10.5281/zenodo.NNN.svg)](https://doi.org/10.5281/zenodo.NNN).
None of these records exists before then. -->
<!-- badges: start -->
[![R-CMD-check](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml)
[![python-tests](https://github.com/pablobernabeu/mixedcheck/actions/workflows/python-tests.yaml/badge.svg)](https://github.com/pablobernabeu/mixedcheck/actions/workflows/python-tests.yaml)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/license/MIT)
<!-- badges: end -->

<!-- On release day, replace the last two sentences of the paragraph below
with the CRAN and PyPI links of the release:
https://CRAN.R-project.org/package=mixedcheck and
https://pypi.org/project/mixedcheck/. -->

A pair of packages, one for R and one for Python, that audit the design of a study before a mixed-effects model is fitted. Diagnosing and reporting fitted models are planned for later releases. The repository holds the design, the specifications and the two packages, which share one registry of checks and one results schema. Both packages read, write and hash the shared JSON documents, validate declarations, read data tables and build the canonical intermediate representation (IR) and the design matrices of a model. On that basis, they audit the design of a model, plan its random effects without reading the outcome, and write and validate results documents, which in shareable mode, the default, pass through the privacy filter. Neither package has been released yet. Version 0.1.1 of the R package is being submitted to CRAN, and the Python package is not yet on PyPI.

## Documentation

The documentation of both packages starts at [pablobernabeu.github.io/mixedcheck](https://pablobernabeu.github.io/mixedcheck/), which leads to the [R site](https://pablobernabeu.github.io/mixedcheck/r/) and the [Python site](https://pablobernabeu.github.io/mixedcheck/python/). Each site holds the reference of the package's functions, its changelog and the same three guides, 'Get started', 'Nested designs: cluster-randomised and multisite trials' and 'Crossed designs: subjects and items'. Both sites also have three further pages, which list every check of the registry, define the terms that the documentation uses and set out what the two packages share and where they differ. In the repository, [r/NEWS.md](r/NEWS.md) and [python/CHANGELOG.md](python/CHANGELOG.md) list the changes to each package, and the [changelog](CHANGELOG.md) at the root lists those to the design and the shared specification.

## Design

- [Design review](docs/design/01-design-review.md): critical review of the architecture, edge cases and additional features
- [Decision record](docs/design/02-decisions.md): resolved design questions, with evidence and the choices left to the maintainer
- [Execution plan](docs/design/03-execution-plan.md): milestones and gates, validation on the HPC, risks and open checks
- [Review catalogue](docs/design/evidence/review-catalogue.md): the 152 verified review items behind the design review
- [Evidence for the decisions](docs/design/evidence/decisions/README.md): benchmark, simulations, schemas, prototypes, research reports and verification verdicts behind the decision record
- [Specifications](docs/spec/conventions.md): the conventions, [error codes](docs/spec/errors.md), [declarations](docs/spec/declarations.md), [registry](docs/spec/registry.md), [results, plans and estimates](docs/spec/documents.md), [privacy filter](docs/spec/privacy.md), [canonical IR and formula grammar](docs/spec/ir.md) and [data tables](docs/spec/tables.md)
- [Provenance log](docs/provenance.md): the sources of each algorithm and any AI assistance in writing the code

## Layout

| Directory | Contents |
|---|---|
| [r/](r/README.md) | the R package |
| [python/](python/README.md) | the Python package |
| [spec/](spec/README.md) | the shared specification, with the script that vendors it into both packages |
| [fixtures/](fixtures/README.md) | the shared test fixtures |
| [parity/](parity/README.md) | the cross-language harness |
| [sim/](sim/README.md) | the disclosure-attack tests of the privacy filter, the generators of the pathology zoo and the validation studies to run on the HPC |
| [paper/](paper/README.md) | the JOSS paper |
| docs/ | the design documents in docs/design/, the specifications in docs/spec/ and the provenance log |

## Citation

Each package's citation, with a BibTeX entry, is on the About page of its site, for [R](https://pablobernabeu.github.io/mixedcheck/r/articles/about.html) and for [Python](https://pablobernabeu.github.io/mixedcheck/python/about/). In R, `citation("mixedcheck")` gives the same reference, and GitHub builds a ready-made citation from [`CITATION.cff`](CITATION.cff) through its *Cite this repository* button.

<!-- On release day, add: 'The R package's citation gives the DOI that CRAN
assigned, <https://doi.org/10.32614/CRAN.package.mixedcheck>, and the Python
package's gives the concept DOI of the Zenodo archive,
<https://doi.org/10.5281/zenodo.NNN>, since PyPI assigns no DOI.' -->

## Licence

The repository is MIT-licensed, with two exceptions. Third-party material in the evidence for the decisions is identified there. The list of the code points that Unicode 14.0 assigns (spec/unicode/ and its copies in the two packages) is derived from the Unicode Character Database and keeps the Unicode License V3, whose notice the packages' COPYRIGHTS files give.

## Contributing

[CONTRIBUTING.md](.github/CONTRIBUTING.md) explains how to run the checks and how shared artefacts are vendored. Decisions are taken as described in [GOVERNANCE.md](.github/GOVERNANCE.md), participation follows the [Code of Conduct](.github/CODE_OF_CONDUCT.md) and security problems are reported as described in [SECURITY.md](.github/SECURITY.md).
