# mixedcheck (R)

Design audits and random-effects plans for mixed-effects models, made
before a model is fitted.

This is the feature-parity twin of [the Python
package](https://pablobernabeu.github.io/mixedcheck/python/) of the same
name.

mixedcheck examines the design of a study before a mixed-effects model
is fitted to it. A declaration states what the data alone cannot
establish, such as the units of the study and how they nest or cross. It
can also state what a row of the data is, how the treatments were
assigned and which effects are of interest.
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
reads the declaration together with the formula and the data and runs
the checks of the registry. These checks find problems such as class
labels reused across schools or a randomisation unit missing from the
random part of the model. They also find a grouping factor with fewer
levels than the dimension of its random term, and a crossed design that
falls into disconnected parts. Each finding records its statistics and
its status, with a message that states what the check found, and the
help page of
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
explains each status.

The checks that run by default read the data but never the response, its
trials or a declared outcome column. An audit reads the outcome only
when it is asked to, with a reason, and its access log records every
such read. Before any check runs, it still requires the outcome column,
like every other, to hold numbers, strings or logical values and, when
the declaration lists the column’s categories, only those.

In shareable mode, the default, the privacy filter withholds the values
that could disclose a person’s data, so that the results document can
leave the analyst’s machine. The document commits to the data with
digests under a secret commitment key, which later allow the data to be
checked against the document without being disclosed. That key and the
labels behind the document’s pseudonyms stay in an internal sidecar.

[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
builds a plan for the random effects of a model, also without reading
the outcome and with the same requirements on its column. The plan runs
from the structure that the design implies for each grouping factor down
a ladder of nested, simpler structures.
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md)
states the plan in words,
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md)
describes it in plain language and
[`plot_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/plot_plan.md)
plots its random effects. This version audits designs and writes plans
but does not yet diagnose or report fitted models.

The two packages share one registry of checks, one set of schemas and
one set of test fixtures. Their functions have the same names and
arguments, and for the same input they give the same error codes,
canonical bytes and hashes, apart from the few codes that the [error
catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md)
reserves for one language. For example, when no secure source of random
bytes is available to create a commitment key, the R package gives E1312
and the Python package E1316. Only the Python package gives E7307, since
only the R package accepts the terminal state cluster_robust_cr2 in a
plan. The plans and results documents of the two packages still differ
as files, since each records the language and versions of the software
that wrote it and the time it was made. The page [The R and Python
packages](https://pablobernabeu.github.io/mixedcheck/r/articles/r-and-python.md)
sets out how the agreement of the two packages is tested and the
differences that a user meets between them.

The [Get
started](https://pablobernabeu.github.io/mixedcheck/r/articles/mixedcheck.md)
guide follows one experiment from its layout to a plan and an audit. Two
further guides apply the package to [nested
designs](https://pablobernabeu.github.io/mixedcheck/r/articles/nested-designs.md),
such as cluster-randomised and multisite trials, and to [crossed
designs](https://pablobernabeu.github.io/mixedcheck/r/articles/crossed-designs.md)
of subjects and items. [The checks of an
audit](https://pablobernabeu.github.io/mixedcheck/r/articles/checks.md)
lists every check that an audit can run and explains what its findings
mean. The
[reference](https://pablobernabeu.github.io/mixedcheck/r/reference/index.md)
documents every function, and the
[glossary](https://pablobernabeu.github.io/mixedcheck/r/articles/glossary.md)
defines the terms that the guides and the reference use.

Both packages implement the [shared
specification](https://github.com/pablobernabeu/mixedcheck/tree/main/docs/spec)
of the repository. Its
[registry](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)
lists the 24 checks with their tiers and scopes, its [error
catalogue](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/errors.md)
gives every code and its
[conventions](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md#status-fields)
define the status fields of a finding. Further documents set out
[declarations](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/declarations.md),
[results documents and
plans](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/documents.md),
the [privacy
filter](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md),
the [intermediate
representation](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md)
of a model and the reading of [data
tables](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/tables.md).

## Installation

mixedcheck needs R 4.2.0 or later. It is being submitted to CRAN, and
until it is published there, it installs from the `r/` directory of the
[GitHub repository](https://github.com/pablobernabeu/mixedcheck):

``` r

# install.packages("remotes")
remotes::install_github("pablobernabeu/mixedcheck", subdir = "r")
```

Once the package is on CRAN, `install.packages("mixedcheck")` will
install it. Neither command installs the suggested packages, which add
optional features. Of these, yaml reads declarations written in YAML,
and lpSolve solves the linear programs of the exploratory check
outcome.separation, which is not available without it. On Windows, where
/dev/urandom does not exist, openssl creates commitment keys. Without
it,
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
run without a key and
[`new_commitment_key()`](https://pablobernabeu.github.io/mixedcheck/r/reference/new_commitment_key.md)
stop with the error E1312.

``` r

install.packages(c("yaml", "lpSolve"))
# On Windows, for commitment keys:
install.packages("openssl")
```

A plan carries an execution binding for lme4 and one for brms, each when
its engine is installed, for example after `install.packages("lme4")`. A
binding translates the rungs of the plan into models of its engine, as
the help page of
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md)
sets out.

## A first audit

The package installs the pathology zoo, a set of small simulated data
sets, each of which plants one problem of a study design or is a matched
negative without it. In fixture Z08, classes were randomised within
schools, and the formula leaves the class out. The audit below prints
the one finding that it judges consequential.

The audit takes a fixed commitment key, so that it runs the same way on
every system. This key is public, so a real analysis leaves the key to
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
and keeps it private. On Windows,
[`audit()`](https://pablobernabeu.github.io/mixedcheck/r/reference/audit.md)
needs the suggested package openssl to create a key.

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

## Citation

If mixedcheck contributes to published work, please cite it. R prints
the reference and its BibTeX entry.

``` r

citation("mixedcheck")
```

The [About
page](https://pablobernabeu.github.io/mixedcheck/r/articles/about.md)
gives the same citation with a BibTeX entry, and a short note on the
developer. The repository also includes
[`CITATION.cff`](https://github.com/pablobernabeu/mixedcheck/blob/main/CITATION.cff),
which GitHub’s *Cite this repository* button reads.

## Licence

MIT. The full text is on the [licence
page](https://pablobernabeu.github.io/mixedcheck/r/LICENSE.md). The one
exception is the list of the code points that Unicode 14.0 assigns,
which is derived from the Unicode Character Database and keeps the
Unicode License V3. The package’s file COPYRIGHTS gives its notice.

## Contributing

Issues and pull requests are welcome. The [contributing
guide](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CONTRIBUTING.md)
explains how to run the checks and how the artefacts shared by the two
packages are vendored, and everyone taking part is asked to honour the
[Code of
Conduct](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/CODE_OF_CONDUCT.md).
