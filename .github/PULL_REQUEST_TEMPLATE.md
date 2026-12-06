<!-- Thank you for contributing to mixedcheck. -->

### Change

A short description, and a link to the issue it addresses if there is one.

### Checklist

The [contributing guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md) gives the full commands of the package checks, the parity harness, the vendoring check and the documentation sites.

R package (`r/`):

- [ ] `roxygen2::roxygenise("r")` has been run if the roxygen comments changed.
- [ ] `R CMD check --as-cran` of the built tarball is clean, and new behaviour has tests.
- [ ] The pkgdown site builds (`pkgdown::build_site("r")`).

Python package (`python/`):

- [ ] `python -m pytest python` passes, and new behaviour has tests.
- [ ] `ruff check` and `mypy` are clean.
- [ ] The mkdocs site builds (`mkdocs build --strict` in `python/`).

Both:

- [ ] Behaviour changes land in both packages, and the parity harness passes.
- [ ] Shared artefacts are edited only in `spec/` or `fixtures/`, and both `spec/tools/compile_registry.py --check` and `spec/tools/vendor.py check` pass.
- [ ] Every new algorithm has its entry in `docs/provenance.md`, and no code is copied or translated from a GPL or AGPL package.
- [ ] `CHANGELOG.md`, `r/NEWS.md` and `python/CHANGELOG.md` are updated where the change affects them.
- [ ] No data of a study, and no results document, sidecar or commitment key from one, appears anywhere in the diff.
