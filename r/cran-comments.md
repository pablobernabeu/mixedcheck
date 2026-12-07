## Resubmission

This resubmission, version 0.1.1, replaces mixedcheck 0.1.0, which was
submitted on 5 December 2026 and which CRAN cancelled at my request on
7 December 2026, before it was reviewed. The Title and Description of 0.1.0
described diagnostics of fitted models, which the package does not yet
provide. This version corrects them, and its Description now cites the
two articles that the package's random-effects plans draw on, Barr et al.
(2013) and Matuschek et al. (2017). It also adds:

* three vignettes, built with knitr and rmarkdown (both join Suggests);
* the package's website, in the URL field;
* describe_plan(), which states a plan in plain language, and plot_plan(),
  which draws the random effects of a plan with base graphics (graphics
  and grDevices join Imports) and restores the graphical parameters that
  it sets;
* the family of the model in each plan and, when brms is installed, an
  execution binding that records as text how brm() of brms would fit the
  plan;
* a CITATION file, which cites the package by its website until CRAN
  publishes it.

The package never loads or calls brms. It detects brms with system.file()
and reads its version with packageDescription() from utils. No example,
test or vignette needs brms, so neither installing nor checking the
package needs it. DESCRIPTION therefore does not declare brms.

The registry of checks, the schemas and the test fixtures are shared with a
Python package of the same name, which is in the same GitHub repository and
is not yet on PyPI. The R package holds in inst/ the registry, the schemas
and the simulated data sets that pathology_zoo() returns for the examples
and tests. Its tests also read the shared conformance cases in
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
* ubuntu-latest, R 4.6.2 with _R_CHECK_DEPENDS_ONLY_ set to true for the
  examples and tests: OK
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
tests/conformance/audits/ and every fifth case after it. They audit the
fixtures of pathology_zoo() in one of the two privacy modes, and they skip
the timing tests, the comparisons with lme4 and other long or
platform-dependent tests. The R-CMD-check configurations above ran every
case, both privacy modes and all of these tests, except where lme4,
lpSolve or openssl was not available. With NOT_CRAN unset, on the
ubuntu-24.04 runner of the cran-tarball workflow, the tests took 145 s of
CPU time (131 s elapsed), and re-building the vignettes took under 10 s.

The tests build the binding for brms from a version that they supply, or
mock both the function that detects brms and the one that reads its
version, so that they cover plans with and without that binding. The code
of the examples, tests and vignettes writes files only to tempdir().
