# mixedcheck <small>(R)</small> <img src="man/figures/logo.png" align="right" height="139" alt="mixedcheck hex logo" />

<!-- On the day CRAN publishes the package, add the CRAN status badge
[![CRAN status](https://www.r-pkg.org/badges/version/mixedcheck)](https://CRAN.R-project.org/package=mixedcheck)
before R-CMD-check, and end the block with the DOI badge
[![DOI 10.32614/CRAN.package.mixedcheck](https://img.shields.io/badge/DOI-10.32614%2FCRAN.package.mixedcheck-blue.svg)](https://doi.org/10.32614/CRAN.package.mixedcheck),
as on the home page of the website, pkgdown/index.Rmd. Both point at records
that do not exist before publication, and CRAN's checks test every link of
this file. -->
<!-- badges: start -->
[![R-CMD-check](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/license/MIT)
<!-- badges: end -->

Design audits and random-effects plans for mixed-effects models, made before a
model is fitted.

mixedcheck audits the design of a study before a mixed-effects model is
fitted to its data. It plans the random effects of the model without reading
the outcome, and it writes results documents that record each access to the
outcome made in producing them. This version does not yet diagnose or report
fitted models.

This is the feature-parity twin of
[the Python package](https://pablobernabeu.github.io/mixedcheck/python/) of the
same name, which offers the same workflow in Python. The two packages share
the registry of checks, the schemas and the test fixtures, and their functions
have the same names and arguments. `design_matrices()` and `design_samples()`
number rows from 1 in R and from 0 in Python, and `design_matrices()` numbers
random terms in the same way. Indices inside the intermediate representation
(IR) of a model count from 0 in both, and a missing value is `NA` in R and
`None` in Python.

## Installation

<!-- On the day CRAN publishes the package, open this section with
'mixedcheck is on [CRAN](https://CRAN.R-project.org/package=mixedcheck):' and
install.packages("mixedcheck"), and keep the GitHub command for the
development version. -->

mixedcheck needs R 4.2.0 or later. Once CRAN has published it,
`install.packages("mixedcheck")` installs the released version. The
development version, and the package before CRAN publishes it, install from
the `r/` directory of the
[GitHub repository](https://github.com/pablobernabeu/mixedcheck):

``` r
# install.packages("remotes")
remotes::install_github("pablobernabeu/mixedcheck", subdir = "r")
```

Neither command installs the suggested packages, which add optional features.
Of these, yaml reads declarations written in YAML, and lpSolve solves the linear
programs of the exploratory check outcome.separation, which is not available
without it. On Windows, where /dev/urandom does not exist, openssl creates
commitment keys. Without it, `audit()` run without a key and
`new_commitment_key()` stop with the error E1312.

``` r
install.packages(c("yaml", "lpSolve"))
# On Windows, for commitment keys:
install.packages("openssl")
```

A plan carries an execution binding for lme4 and one for brms, each when its
engine is installed, for example after `install.packages("lme4")`. A binding
translates the rungs of the plan into models of its engine, as the help page of
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.html)
sets out.

## Quick start

The package installs the pathology zoo, a set of small simulated data sets,
each of which plants one problem of a study design or is a matched negative
without it. In fixture Z08, classes were randomised within schools, and the
formula leaves the class out. The audit below prints the one finding that it
judges consequential.

The audit takes a fixed commitment key, so that it runs the same way on every
system. This key is public, so a real analysis leaves the key to `audit()` and
keeps it private. On Windows, `audit()` needs the suggested package openssl to
create a key.

``` r
library(mixedcheck)

fixture <- pathology_zoo("Z08")
key <- paste(sprintf("%02x", 0:31), collapse = "")
results <- audit(fixture$data, fixture$formula, fixture$declaration, key = key)
for (finding in results$document$findings) {
  if (identical(finding$status$finding$value, "consequential")) {
    cat(finding$check, finding$message$text, sep = "\n")
  }
}
```

``` text
assignment.unit_in_random_part
'arm' was randomised by 'class', at a level between units that is declared, but no random term on a grouping factor that matches the 24 levels of 'class' has an intercept or equivalent columns. Grouping factors at higher levels, which do not account for the dependence between rows of one 'class': 'school'. Add a random intercept for 'class', analyse 'class' means or use cluster-robust inference at that level.
```

## Learn more

The [website](https://pablobernabeu.github.io/mixedcheck/r/) gives the
reference of every function, grouped by task, and the changelog. It also gives
three guides, which are installed as vignettes with the package from CRAN.
[Get started](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.html)
follows one experiment from its layout to a plan and an audit. The two further
guides apply the package to
[nested designs](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.html),
such as cluster-randomised and multisite trials, and to
[crossed designs](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.html)
of subjects and items. Three further articles on the website, which are not
installed with the package, list
[every check of the registry](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.html),
define [the terms](https://pablobernabeu.github.io/mixedcheck/r/articles/glossary.html)
that the guides and the help pages use and set out
[what the R and Python packages share](https://pablobernabeu.github.io/mixedcheck/r/articles/r-and-python.html)
and where they differ.

A declaration states what the data alone cannot establish about a design. It is
built in code with `declaration()` and its helpers, drafted from the grouping
columns of the data with `draft_design()` or read from a JSON or YAML file
with `validate_declaration()`. `design_plan()` plans the random effects
without reading the outcome and `validate_plan()` validates a plan.
`preregistration_text()`, `describe_plan()` and `plot_plan()` state the plan
in words, describe it in plain language and plot its random effects. `audit()`
runs the checks of the registry on the design and returns a results object,
with a log of every access to the outcome. `write_results()` writes its
results document and internal sidecar, and `validate_results()` validates
them. `formula_ir()` and `design_matrices()` build the canonical
representation of a model and its design matrices, and further functions
read, write and hash the shared JSON formats.

Off CRAN, the tests run every case of the 12 shared test corpora, from
JSON, numbers and Unicode to plans, results and audits, with the cases of the
privacy filter in both modes. They also audit every fixture of the pathology
zoo in both modes. The
[parity harness](https://github.com/pablobernabeu/mixedcheck/tree/main/parity)
of the repository checks that both packages agree on every case of the
corpora and the pathology zoo. Its differential test checks that they also
agree on the tables that the disclosure-attack tests of the privacy filter
generate, on generated designs and on the zoo in both modes.

The [repository](https://github.com/pablobernabeu/mixedcheck) holds the design
documents and both packages, and
[NEWS.md](https://github.com/pablobernabeu/mixedcheck/blob/main/r/NEWS.md)
lists the changes to the R package.

## Citation

If mixedcheck contributes to published work, please cite it. R prints the
reference and its BibTeX entry.

``` r
citation("mixedcheck")
```

<!-- On the day CRAN publishes the package, add here: 'The DOI that CRAN
assigned to the package is
<https://doi.org/10.32614/CRAN.package.mixedcheck>, and it covers every
version.' -->

The [About page](https://pablobernabeu.github.io/mixedcheck/r/articles/about.html)
gives the same citation with a BibTeX entry, and a short note on the
developer. The repository also includes
[`CITATION.cff`](https://github.com/pablobernabeu/mixedcheck/blob/main/CITATION.cff),
which GitHub's *Cite this repository* button reads.

## Licence

MIT. The full text is on the
[licence page](https://pablobernabeu.github.io/mixedcheck/r/LICENSE.html) of
the website. The one exception is the list of the code points that Unicode
14.0 assigns, which is derived from the Unicode Character Database and keeps
the Unicode License V3. The package's file COPYRIGHTS gives its notice.

## Contributing

Issues and pull requests are welcome. The
[contributing guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md)
explains how to run the checks and how the artefacts shared by the two packages
are vendored, and everyone taking part is asked to honour the
[Code of Conduct](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CODE_OF_CONDUCT.md).
