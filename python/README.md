# mixedcheck (Python)

<!-- On the day PyPI publishes the package, open the block with the PyPI badge
[![PyPI](https://img.shields.io/pypi/v/mixedcheck)](https://pypi.org/project/mixedcheck/)
and the Python versions badge
[![Python versions](https://img.shields.io/pypi/pyversions/mixedcheck)](https://pypi.org/project/mixedcheck/).
Once the first release has been archived on Zenodo, end it with the DOI badge
[![DOI 10.5281/zenodo.NNN](https://zenodo.org/badge/DOI/10.5281/zenodo.NNN.svg)](https://doi.org/10.5281/zenodo.NNN).
Neither record exists before then. -->
<!-- badges: start -->
[![CI](https://github.com/pablobernabeu/mixedcheck/actions/workflows/python-tests.yaml/badge.svg)](https://github.com/pablobernabeu/mixedcheck/actions/workflows/python-tests.yaml)
[![docs](https://github.com/pablobernabeu/mixedcheck/actions/workflows/docs.yml/badge.svg)](https://pablobernabeu.github.io/mixedcheck/python/)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/license/MIT)
<!-- badges: end -->

The Python package of mixedcheck audits the design of a study before a mixed-effects model is fitted to its data. It plans the random effects of the model without reading the outcome, and it writes results documents that record each access to the outcome made in producing them. This version does not yet diagnose or report fitted models.

It is the feature-parity twin of [the R package](https://pablobernabeu.github.io/mixedcheck/r/) of the same name, with which it shares the registry of checks, the schemas and the test fixtures. Each component is ported from the R implementation against shared JSON fixtures. The functions have the same names and arguments as in the R package, and for the same input they give the same error codes, canonical bytes and hashes, apart from the few codes that the [error catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md) reserves for one language. For example, when no secure source of random bytes is available to create a commitment key, the Python package gives E1316 and the R package E1312. Only the Python package gives E7307, since only the R package accepts the terminal state cluster_robust_cr2 in a plan. The plans and results documents of the two packages still differ as files, since each records the language and versions of the software that wrote it and the time it was made.

A problem is raised as `mixedcheck.MixedcheckError`, a subclass of `ValueError`, whose `issues` hold the codes of the shared error catalogue with their messages and locations. `design_matrices()` and `design_samples()` number rows from 0 in Python and from 1 in R, and `design_matrices()` numbers random terms in the same way. Indices inside the intermediate representation (IR) of a model count from 0 in both, and a missing value is `None` in Python and `NA` in R.

## Install

<!-- On the day PyPI publishes the package, open this section with
python -m pip install "mixedcheck[yaml,plot]" and keep the GitHub command for
the development version. -->

mixedcheck needs Python 3.11 or later, with numpy, pandas and scipy. It is not yet on PyPI, and until it is published there, it installs from the `python/` directory of the [GitHub repository](https://github.com/pablobernabeu/mixedcheck):

```bash
python -m pip install "git+https://github.com/pablobernabeu/mixedcheck#subdirectory=python"
```

Two extras add optional features: 'yaml' adds PyYAML, for declarations written in YAML, and 'plot' adds matplotlib, with which `plot_plan()` draws. The double quotes stop zsh, the default shell on macOS, from reading the brackets as a filename pattern.

```bash
python -m pip install "mixedcheck[yaml,plot] @ git+https://github.com/pablobernabeu/mixedcheck#subdirectory=python"
```

Once the package is on PyPI, `python -m pip install mixedcheck` will install it, and `python -m pip install "mixedcheck[yaml,plot]"` will add both extras. A plan carries an execution binding for MixedLM, the mixed model of statsmodels, when statsmodels is installed, for example with `python -m pip install statsmodels`. A binding translates the rungs of the plan into models of its engine, as the section 'Engines' of the [Get started](https://pablobernabeu.github.io/mixedcheck/python/getting-started/#engines) guide shows for MixedLM. For development, a clone of the repository installs with `python -m pip install -e "./python[yaml,plot]"` from its root.

## Quick start

The example below audits fixture Z08 of the pathology zoo, a set of small simulated data sets installed with the package. In fixture Z08, classes were randomised within schools and the formula leaves out the class. The first audit runs in shareable mode, the default, whose privacy filter suppresses the values that could disclose a person's data, and the second in internal mode, which writes every value. Both take a fixed commitment key, so that the example gives the same commitments each time it runs. A real analysis leaves the key to `audit()` and keeps it private, since anyone who knows a key can test guesses about the data against the commitments made under it.

```python
import tempfile
from pathlib import Path

import mixedcheck

fixture = mixedcheck.pathology_zoo("Z08")
data, formula, declaration = fixture["data"], fixture["formula"], fixture["declaration"]
key = bytes(range(32)).hex()
results = mixedcheck.audit(data, formula, declaration, **fixture["arguments"], key=key)
print(results)
directory = Path(tempfile.mkdtemp())
path = directory / "audit.shareable.json"
sidecar = directory / "audit.sidecar.internal.json"
mixedcheck.write_results(results, path, sidecar)
# The document and its sidecar are valid, and the commitments agree with the data.
mixedcheck.validate_results(path, sidecar, data, declaration)
internal = mixedcheck.audit(
    data, formula, declaration, **fixture["arguments"], privacy="internal", key=key
)
mixedcheck.write_results(
    internal, directory / "audit.internal.json", directory / "audit.internal.sidecar.internal.json"
)
```

## Learn more

The documentation site, <https://pablobernabeu.github.io/mixedcheck/python/>, gives the API reference, the changelog, the citation and the three guides 'Get started', 'Nested designs: cluster-randomised and multisite trials' and 'Crossed designs: subjects and items'. Three further pages list every check of the registry ('The checks of an audit'), define the terms that the guides and the reference use ('Terms used by mixedcheck') and set out what the two packages share and where they differ ('The R and Python packages'). Besides `mixedcheck.spec_versions()`, which returns the versions of the shared specification installed with the package, the package provides the functions below. They read and write the shared formats, declare designs, read tables, build the canonical model and its design matrices, plan the random effects, run the audits and write and validate their results:

- `read_json_strict()` reads JSON in the hashable or data profile and reports the first problem with a stable code.
- `canonical_bytes()` writes a value by RFC 8785, with numbers in ECMAScript's shortest form, and `canonical_hash()` returns the SHA-256 hash of those bytes. `hash_bytes()` and `hash_file()` hash bytes and files.
- `new_commitment_key()`, `commitment_key_id()` and `keyed_commitment()` create commitment keys and HMAC-SHA-256 keyed commitments.
- `validate_declaration()` checks a design declaration written in JSON, in YAML (with the extra 'yaml') or in memory, and returns it, so that `canonical_hash()` gives its declaration hash.
- `declaration()` and the helpers `declare_unit()`, `declare_crossing()`, `declare_observation()`, `declare_assignment()`, `declare_variable()` and `declare_estimand()` build a declaration in code, and `draft_design()` drafts one from the grouping columns of the data, with every entry marked as inferred.
- `read_registry()` returns the registry of checks installed with the package.
- `read_table()` reads a CSV file with the strict table reader, under the table block of a declaration or with the types inferred from the values, and returns a pandas DataFrame whose columns have dtype object. A missing value is `None`, so that missing values stay apart from NaN and integers stay exact.
- `formula_ir()` parses an lme4-style formula and builds the canonical IR of the model, whose `canonical_hash()` is its IR hash. `design_matrices()` builds its design and analysis samples, X, the sparse Z as a `scipy.sparse.csc_array` and the response, trials, offset and weight vectors. `design_samples()` returns the two samples alone.
- `design_plan()` plans the random effects of a model without reading the outcome, from the most complex structure that the design supports down a ladder of simpler ones, and `validate_plan()` validates a plan. `preregistration_text()` states the plan in words, `describe_plan()` describes it in plain language and `plot_plan()` plots its random effects (with the extra 'plot').
- `audit()` runs the checks of the registry on the design of a model in 14 fixed steps, set out in a [design document](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/design/03-execution-plan.md) of the repository, and returns a `Results` object, which holds the results document and its internal sidecar. Its printed form shows the banner of its privacy mode and one line for each finding. Given a plan, `audit()` refuses a run that does not belong to it. `write_results()` writes the document as its canonical bytes and the sidecar, which holds the commitment key, under file names that show which file may be shared. Shareable mode, the default, passes the findings through the [privacy filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md), which suppresses the values that could disclose a person's data and replaces labels with pseudonyms that the sidecar maps back to them. Internal mode writes every value, so its documents must stay on the analyst's machine.
- `validate_results()` validates a results document, from a file, in memory or in a `Results` object, and verifies its internal sidecar against it and, given the data of the run, every commitment that it records.
- `pathology_zoo()` lists the fixtures of the [pathology zoo](https://github.com/pablobernabeu/mixedcheck/blob/main/fixtures/zoo/README.md) as a pandas DataFrame and returns one fixture as a dict with its data, declaration, formula, the arguments of its run and the findings that `audit()` is expected to give. Each fixture plants one problem of a study design or is a matched negative without it.

The tests run every case of the 12 shared test corpora, from JSON, numbers and Unicode to plans, results and audits, with the cases of the privacy filter in both modes. They also audit every fixture of the pathology zoo in both modes. The [parity harness](https://github.com/pablobernabeu/mixedcheck/tree/main/parity) of the repository checks that both packages agree on every case of the corpora and the pathology zoo. Its differential test checks that they also agree on the tables that the disclosure-attack tests of the privacy filter generate, on generated designs and on the zoo in both modes.

The [repository](https://github.com/pablobernabeu/mixedcheck) holds the design documents and both packages, and [CHANGELOG.md](https://github.com/pablobernabeu/mixedcheck/blob/main/python/CHANGELOG.md) lists the changes to the Python package.

## Citation

If mixedcheck contributes to published work, please cite it, with the version of the package you used (`mixedcheck.__version__`):

> Bernabeu, P. (2026). mixedcheck: Design audits and random-effects plans for mixed-effects models. <https://pablobernabeu.github.io/mixedcheck/python/>

<!-- Once the first release has been archived on Zenodo, end the reference with
the concept DOI <https://doi.org/10.5281/zenodo.NNN> in place of the site's
address, and add: 'The citation gives the concept DOI of the Zenodo archive,
since PyPI assigns no DOI.' -->

The [About page](https://pablobernabeu.github.io/mixedcheck/python/about/) gives the same citation with the Python package's version and a BibTeX entry, and a short note on the developer. The R and Python packages are released separately, so their version numbers can differ. The repository also includes [`CITATION.cff`](https://github.com/pablobernabeu/mixedcheck/blob/main/CITATION.cff), which GitHub's *Cite this repository* button reads.

## Licence

MIT. The full text is on the [licence page](https://pablobernabeu.github.io/mixedcheck/python/licence/) of the documentation site. The one exception is the list of the code points that Unicode 14.0 assigns, which is derived from the Unicode Character Database and keeps the Unicode License V3. The package's file COPYRIGHTS gives its notice.

## Contributing

Issues and pull requests are welcome. The [contributing guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md) explains how to run the checks and how the artefacts shared by the two packages are vendored, and everyone taking part is asked to honour the [Code of Conduct](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CODE_OF_CONDUCT.md).
