<!-- index.md is generated from index.Rmd. Please edit that file, and knit it
with the package installed. -->

<!-- The home page of the package's website, which pkgdown reads in place of
README.md. README.md is also the package's README on CRAN, whose checks accept
only addresses that resolve when the package is checked, so it names the Python
twin without the link to the twin's documentation site that this page gives. -->

# mixedcheck <small>(R)</small>

<!-- badges: start -->

[![R-CMD-check](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pablobernabeu/mixedcheck/actions/workflows/R-CMD-check.yaml)
[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![License:
MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/license/MIT)
<!-- badges: end -->

Design audits for mixed-effects models, run before a model is fitted.

This is the feature-parity twin of [the Python
package](https://pablobernabeu.github.io/mixedcheck/python/) of the same
name. The two packages share one registry of checks, one set of schemas
and one set of test fixtures, and they give the same error codes, bytes
and hashes.

mixedcheck examines the design of a study before a mixed-effects model
is fitted to it. A declaration states what the data alone cannot show,
such as the units of the study and how they nest or cross, what a row of
the data is, how the treatments were assigned and which effects are of
interest. `audit()` reads the declaration together with the formula and
the data and runs the checks of the registry, which find problems such
as class labels reused across schools, a randomisation unit missing from
the random part of the model, a grouping factor with fewer levels than
the dimension of its random term, or a crossed design that falls into
disconnected parts. Each finding records its statistics and its status,
with a message that states what the check found.

The checks that run by default read the table and the design sample and
never the outcome. An audit reads the outcome only when it is asked to,
with a reason, and its access log records every such read. In shareable
mode, the default, a privacy filter withholds the values that could
disclose a person’s data, so that the results document can leave the
analyst’s machine while the commitment keys and the labels behind its
pseudonyms stay in an internal sidecar. `design_plan()` builds a plan
for the random effects of a model, also without reading the outcome.
Version 0.1.0, the first release, audits designs and does not yet
diagnose fitted models.

The [Get started](articles/mixedcheck.html) guide introduces the
package, and two further guides apply it to [nested
designs](articles/nested-designs.html), such as cluster-randomised and
multisite trials, and to [crossed
designs](articles/crossed-designs.html) of subjects and items. The
[reference](reference/index.html) documents every function.

## Installation

mixedcheck needs R 4.2.0 or later. It installs from CRAN:

``` r
install.packages("mixedcheck")
```

The development version installs from a clone of the repository:

``` sh
R CMD INSTALL r
```

## A first audit

The package installs the pathology zoo, a set of small simulated data
sets, each of which plants one problem of a study design. In fixture
Z08, classes were randomised within schools, and the formula leaves the
class out. The audit below prints the one finding that it judges
consequential.

``` r
library(mixedcheck)

fixture <- pathology_zoo("Z08")
results <- audit(fixture$data, fixture$formula, fixture$declaration)
for (finding in results$document$findings) {
  if (identical(finding$status$finding$value, "consequential")) {
    cat(finding$check, finding$message$text, sep = "\n")
  }
}
```

``` text
assignment.unit_in_random_part
'arm' was randomised by 'class', at a level between units that is declared, but no random intercept of the model is on a grouping factor that matches the 24 levels of 'class'. Grouping factors at higher levels, which do not account for the dependence between rows of one 'class': 'school'. Add a random intercept for 'class', analyse 'class' means or use cluster-robust inference at that level.
```

If mixedcheck contributes to published work, please [cite
it](articles/about.html#citing-mixedcheck).
