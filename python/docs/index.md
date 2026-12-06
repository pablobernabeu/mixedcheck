# mixedcheck <span class="mrd-lang">(Python)</span>

<p class="mrd-tagline">Design audits for mixed-effects models, run before a model is fitted.</p>

This is the feature-parity twin of [the R package](https://pablobernabeu.github.io/mixedcheck/r/) of the same name. The two packages share one registry of checks, one set of schemas and one set of test fixtures. Their functions have the same names and arguments and give the same error codes, bytes and hashes. The exceptions are the few codes that the error catalogue reserves for one language. When no secure source of random bytes is available to create a commitment key, the Python package gives E1316 and the R package E1312. Only the Python package gives E7307, since only the R package can run the terminal state cluster_robust_cr2.

[Get started](getting-started.md){ .md-button .md-button--primary }
[API reference](api.md){ .md-button }

mixedcheck examines the design of a study before a mixed-effects model is fitted to it. A declaration states what the data alone cannot show, such as the units of the study and how they nest or cross. It can also state what a row of the data is, how the treatments were assigned and which effects are of interest. `audit()` reads the declaration together with the formula and the data and runs the checks of the registry. These checks find problems such as class labels reused across schools or a randomisation unit missing from the random part of the model. They also find a grouping factor with fewer levels than the dimension of its random term, and a crossed design that falls into disconnected parts. Each finding records its statistics and its status, with a message that states what the check found.

The checks that run by default read the table and the design sample and never the outcome. An audit reads the outcome only when it is asked to, with a reason, and its access log records every such read. In shareable mode, the default, the privacy filter withholds or coarsens the values that could disclose a person's data, so that the results document can leave the analyst's machine. The commitment key of the run and the labels behind the document's pseudonyms stay in an internal sidecar.

`design_plan()` builds a plan for the random effects of a model, also without reading the outcome. The plan runs from the structure that the design implies for each grouping factor down a ladder of nested, simpler structures. `preregistration_text()` states the plan in words, `describe_plan()` describes it in plain language and `plot_plan()` plots its random effects. This version audits designs and writes plans but does not yet diagnose or report fitted models.

The [Get started](getting-started.md) guide follows one experiment from its layout to a plan and an audit. Two further guides apply the package to [nested designs](nested-designs.md), such as cluster-randomised and multisite trials, and to [crossed designs](crossed-designs.md) of subjects and items. The [API reference](api.md) documents every function.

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

Once the package is on PyPI, `pip install mixedcheck` will install it, and `pip install "mixedcheck[yaml,plot]"` will add both extras. A plan carries an execution binding for MixedLM, the mixed model of statsmodels, when statsmodels is installed, for example with `python -m pip install statsmodels`.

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
