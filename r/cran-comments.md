## Resubmission

This resubmission, version 0.1.1, replaces mixedcheck 0.1.0, which was
submitted on 5 December 2026 and has not yet been reviewed. The Title and
Description of 0.1.0 described diagnostics of fitted models, which the
package does not yet provide. This version corrects them, with references
for the most complex random effects that a design allows and for one of the
rules that decide how far to simplify them, and it adds:

* three vignettes, built with knitr and rmarkdown (both join Suggests), and
  the package's website in URL;
* describe_plan(), which states the model of a plan in plain language, and
  plot_plan(), which draws the random effects of a plan with base graphics
  (graphics and grDevices join Imports) and restores the graphical
  parameters that it sets;
* the model family in each plan and, when brms is installed, an execution
  binding that records, as text, how brm() of brms would fit the plan. The
  package finds brms with system.file() and reads its version with
  packageDescription() from utils. It never loads or calls brms, and no
  example, test or vignette needs it, so brms is needed neither to install
  nor to check the package and is not declared in DESCRIPTION;
* a CITATION file, which cites the package by its website until CRAN
  publishes it.

The registry of checks, the schemas and the test fixtures are shared with a
Python package of the same name, which is in the same GitHub repository and
is not yet on PyPI. The R package installs under inst/ the registry, the
schemas and the simulated data sets that pathology_zoo() returns for the
examples and tests, and its tests read the shared conformance cases in
tests/conformance/.

## R CMD check results

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility ... NOTE

      New submission
      Possibly misspelled words in DESCRIPTION:
        Matuschek (14:34)
        al (12:49, 14:47)
        et (12:46, 14:44)
        schemas (15:66)

Besides 'New submission', the NOTE lists four words, each spelled as
intended. 'Matuschek' is the surname of the first author of a cited
article, 'et al.' abbreviates the other authors of the two cited articles,
and 'schemas' is the plural of 'schema'.

## Test environments

The cran-tarball workflow on GitHub Actions (run 47706346967) built the
submitted tarball from commit 2659974 of the GitHub repository and ran
`R CMD check --as-cran` on it with CRAN's remote incoming checks and with
NOT_CRAN unset, as on CRAN:

* ubuntu-24.04 (Ubuntu 24.04.5 LTS), R 4.6.2: 1 NOTE, the one above

The R-CMD-check workflow (run 47706346612) ran `R CMD check --as-cran
--no-manual` on the same commit in each of these configurations, with
NOT_CRAN set to true and without CRAN's incoming checks:

* ubuntu-latest (Ubuntu 26.04.1 LTS), R 4.6.2: OK
* ubuntu-latest, R-devel (2026-12-05 r91033): OK
* ubuntu-latest, R 4.5.3: OK
* ubuntu-latest, R 4.6.2 with LC_ALL=C: OK
* ubuntu-latest, R 4.6.2, with the examples and tests checked with
  _R_CHECK_DEPENDS_ONLY_ set to true: OK
* ubuntu-latest, R 4.6.2 with lme4 1.1-35.1: OK
* ubuntu-latest, R 4.2.3 with Matrix 1.4-1: 1 NOTE, that the suggested
  packages lme4, lpSolve and openssl, which this configuration leaves out,
  are not available
* windows-latest (Windows Server 2025, build 26100), R 4.6.2: OK
* macos-latest (macOS Tahoe 26.7.2), R 4.6.2: OK

DESCRIPTION accepts R 4.2.0 or later and Matrix 1.4-1 or later. R 4.2.3 is
the last release of R 4.2.

## Tests

On CRAN, the tests run the first case of each file of the audit corpus in
tests/conformance/audits/ and every fifth case after it, and they skip the
timing tests, the comparisons with lme4 and other long or
platform-dependent tests. The R-CMD-check configurations above ran every
case and all of these tests, except where the tests could not load lme4,
lpSolve or openssl. Under CRAN's settings, on the ubuntu-24.04 runner of
the cran-tarball workflow, the tests took 145 s of CPU time, and
re-building the vignettes took under 10 s.

The tests build the binding for brms from a version that they supply, or
mock the functions that detect brms and read its version, so that they
cover plans with and without that binding. The code of the examples, tests
and vignettes writes files only to tempdir().
