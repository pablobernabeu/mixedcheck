# mixedcheck <span class="mrd-lang">(Python)</span>

<p class="mrd-tagline">Design audits and random-effects plans for mixed-effects models, made before a model is fitted.</p>

This is the feature-parity twin of [the R package](https://pablobernabeu.github.io/mixedcheck/r/) of the same name.

[Get started](getting-started.md){ .md-button .md-button--primary }
[API reference](api.md){ .md-button }

mixedcheck examines the design of a study before a mixed-effects model is fitted to it. A declaration states what the data alone cannot establish, such as the units of the study and how they nest or cross. It can also state what a row of the data is, how the treatments were assigned and which effects are of interest. [`audit()`][mixedcheck.audit] reads the declaration together with the formula and the data and runs the checks of the registry. These checks find problems such as class labels reused across schools or a randomisation unit missing from the random part of the model. They also find a grouping factor with fewer levels than the dimension of its random term, and a crossed design that falls into disconnected parts. Each finding records its statistics and its status, with a message that states what the check found, and the entry for [`audit()`][mixedcheck.audit] in the API reference explains each status.

The checks that run by default read the data but never the response, its trials or a declared outcome column. An audit reads the outcome only when it is asked to, with a reason, and its access log records every such read. Before any check runs, it still requires the outcome column, like every other, to hold numbers, strings or booleans and, when the declaration lists the column's categories, only those.

In shareable mode, the default, the privacy filter withholds the values that could disclose a person's data, so that the results document can leave the analyst's machine. The document commits to the data with digests under a secret commitment key, which later allow the data to be checked against the document without being disclosed. That key and the labels behind the document's pseudonyms stay in an internal sidecar.

[`design_plan()`][mixedcheck.design_plan] builds a plan for the random effects of a model, also without reading the outcome and with the same requirements on its column. The plan runs from the structure that the design implies for each grouping factor down a ladder of nested, simpler structures. [`preregistration_text()`][mixedcheck.preregistration_text] states the plan in words, [`describe_plan()`][mixedcheck.describe_plan] describes it in plain language and [`plot_plan()`][mixedcheck.plot_plan] plots its random effects. This version audits designs and writes plans but does not yet diagnose or report fitted models.

The two packages share one registry of checks, one set of schemas and one set of test fixtures. Their functions have the same names and arguments, and for the same input they give the same error codes, canonical bytes and hashes, apart from the few codes that the [error catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md) reserves for one language. For example, when no secure source of random bytes is available to create a commitment key, the Python package gives E1316 and the R package E1312. Only the Python package gives E7307, since only the R package accepts the terminal state cluster_robust_cr2 in a plan. The plans and results documents of the two packages still differ as files, since each records the language and versions of the software that wrote it and the time it was made. The page [The R and Python packages](r-and-python.md) sets out how the agreement of the two packages is tested and the differences that a user meets between them.

The [Get started](getting-started.md) guide follows one experiment from its layout to a plan and an audit. Two further guides apply the package to [nested designs](nested-designs.md), such as cluster-randomised and multisite trials, and to [crossed designs](crossed-designs.md) of subjects and items. [The checks of an audit](checks.md) lists every check that an audit can run and explains what its findings mean. The [API reference](api.md) documents every function, and the [glossary](glossary.md) defines the terms that the guides and the reference use.

Both packages implement the [shared specification](https://github.com/pablobernabeu/mixedcheck/tree/main/docs/spec) of the repository. Its [registry](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md) lists the 24 checks with their tiers and scopes, its [error catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md) gives every code and its [conventions](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md#status-fields) define the status fields of a finding. Further documents set out [declarations](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md), [results documents and plans](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md), the [privacy filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md), the [intermediate representation](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md) of a model and the reading of [data tables](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/tables.md).

## Install

<!-- On the day PyPI publishes the package, lead this section with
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

Once the package is on PyPI, `python -m pip install mixedcheck` will install it, and `python -m pip install "mixedcheck[yaml,plot]"` will add both extras. A plan carries an execution binding for MixedLM, the mixed model of statsmodels, when statsmodels is installed, for example with `python -m pip install statsmodels`. A binding translates the rungs of the plan into models of its engine, as the section 'Engines' of the [Get started](getting-started.md#engines) guide shows for MixedLM.

## A first audit

The package installs the pathology zoo, a set of small simulated data sets, each of which plants one problem of a study design or is a matched negative without it. In fixture Z08, classes were randomised within schools, and the formula leaves the class out. The audit below prints the one finding that it judges consequential.

The audit takes a fixed commitment key, so that it runs the same way on every system. This key is public, so a real analysis leaves the key to `audit()` and keeps it private.

```python exec="1" source="block" result="text"
import mixedcheck

fixture = mixedcheck.pathology_zoo("Z08")
key = bytes(range(32)).hex()
results = mixedcheck.audit(
    fixture["data"], fixture["formula"], fixture["declaration"], key=key
)
for finding in results.document["findings"]:
    if finding["status"].get("finding", {}).get("value") == "consequential":
        print(finding["check"])
        print(finding["message"]["text"])
```

<!-- Once the first release has been archived on Zenodo, end the sentence below
with: 'Its citation gives the concept DOI <https://doi.org/10.5281/zenodo.NNN>,
which resolves to the latest release archived on Zenodo.' -->

If mixedcheck contributes to published work, please [cite it](about.md#citing-mixedcheck).
