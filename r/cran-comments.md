## Resubmission

This resubmission, version 0.1.1, replaces mixedcheck 0.1.0, which was
submitted on 5 December 2026 and has not yet been reviewed. It adds:

* three vignettes, built with knitr and rmarkdown, which join Suggests, and
  the package's website in URL;
* describe_plan(), which states the model of a plan in plain language, and
  plot_plan(), which draws its random effects with base graphics and
  restores the graphical parameters that it sets;
* the model family in each plan, and execution bindings that name the lme4
  function and family argument that fit it. When brms is installed, a plan
  also carries a binding with the call of brms::brm(). The package reads
  only brms's version, from its DESCRIPTION file, and never loads or calls
  brms, so brms is not among its dependencies;
* a Title and a Description that say what this version does, with
  references for the two methods that its plans follow.

A Python package of the same name, released on PyPI at the same time,
shares the registry of checks, the schemas and the test fixtures, which the
R package installs under inst/ and reads in its tests.

## R CMD check results

0 errors | 0 warnings | 1 note

* checking CRAN incoming feasibility ... NOTE
  New submission
  Possibly misspelled words in DESCRIPTION:
    Matuschek (14:34)
    al (12:49, 14:47)
    et (12:46, 14:44)
    schemas (15:66)

'Matuschek' is the surname of the first author of a cited article, 'et al.'
abbreviates the other authors of the two cited articles, and 'schemas' is
the plural of 'schema'. Each is spelled as intended.

## Test environments

GitHub Actions, for commit 2659974 on the branch that adds the vignettes. In
the package directory, only this file, which `.Rbuildignore` keeps out of
the tarball, has changed since.

The cran-tarball workflow (run 47706346967) built the tarball and ran
`R CMD check --as-cran` on it with CRAN's remote incoming checks and with
NOT_CRAN unset, as on CRAN:

* ubuntu-24.04 (Ubuntu 24.04.5 LTS), R 4.6.2: 1 NOTE, the one above

The R-CMD-check workflow (run 47706346612) ran `R CMD check --as-cran
--no-manual` in each of these configurations, without the remote incoming
checks:

* ubuntu-latest (Ubuntu 26.04.1 LTS), R 4.6.2: OK
* ubuntu-latest, R-devel (2026-12-05 r91033): OK
* ubuntu-latest, R 4.5.3: OK
* ubuntu-latest, R 4.6.2 with LC_ALL=C: OK
* ubuntu-latest, R 4.6.2, with the examples and tests checked without the
  packages in Suggests: OK
* ubuntu-latest, R 4.6.2 with lme4 1.1-35.1: OK
* ubuntu-latest, R 4.2.3 with Matrix 1.4-1, the oldest versions that
  DESCRIPTION accepts: 1 NOTE, that the suggested packages lme4, lpSolve and
  openssl, which this configuration leaves out, are not available
* windows-latest (Windows Server 2022 x64, build 26100), R 4.6.2: OK
* macos-latest (macOS Tahoe 26.7.2), R 4.6.2: OK

## Tests

On CRAN, the tests run the first case of each file of the audit corpus and
every fifth case after it, which reaches every file, while CI runs every
case. Under CRAN's settings they took 145 s of CPU time on the Ubuntu runner
above, and the vignettes took about 10 s to rebuild. The tests that compare
the package with lme4 skip when lme4 is absent. No example, test or vignette
needs brms, and the tests pass with and without it. The examples, tests and
vignettes write files only to tempdir().
