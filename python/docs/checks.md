---
description: What each check of an audit reads, when it runs and what the status of its findings means, with the summary, remedies and references of every check.
---

# The checks of an audit

```python exec="1" session="checks"
# Not shown on the page. The Markdown of the checks of one tier, written from
# the registry installed with the package so that the list cannot drift from
# it: a table of their identifiers, scopes and titles, then an entry for each
# check. The R twin of this page prints the same Markdown line for line, so a
# change to one belongs in the other. The dashes of the table's rule give
# pandoc, which builds the R twin, the relative widths of its columns.
import re

import mixedcheck


def checks_markdown(tier):
    """Print the Markdown of the checks of one tier."""
    entries = [entry for entry in mixedcheck.read_registry()["entries"] if entry["tier"] == tier]
    out = ["| Check | Scope | Title |", "|--------|-----|-------|"]
    out += [
        f"| [`{entry['id']}`](#{anchor(entry['id'])}) | {entry['scope']} | {entry['title']} |"
        for entry in entries
    ]
    for entry in entries:
        out += ["", f"### `{entry['id']}` {{#{anchor(entry['id'])}}}", "", entry["summary"]]
        families = [f"'{name}'" for name in entry.get("families", [])]
        if families:
            classes = "class" if len(families) == 1 else "classes"
            out += ["", f"It yields findings only for the family {classes} {and_list(families)}."]
        remedies = [
            f"- `{remedy['id']}`: {remedy['description']}"
            + (" *Reads the outcome.*" if remedy["uses_outcome"] else "")
            + (" *Changes the estimand.*" if remedy["changes_estimand"] else "")
            for remedy in entry["remedies"]
        ]
        references = []
        for reference in entry["references"]:
            # Citations of the design documents can lack the full stop that
            # ends a citation of a publication.
            citation = re.sub(r"([^.])$", r"\1.", reference["citation"])
            locator = f" {reference['locator']}." if "locator" in reference else ""
            link = reference.get("url")
            if "doi" in reference:
                link = "https://doi.org/" + reference["doi"]
            references.append(f"- {citation}{locator}" + (f" <{link}>" if link else ""))
        out += ["", *listed("Remedies", remedies), "", *listed("References", references)]
    print("\n".join(out))


def anchor(check):
    """An explicit anchor for a check, since Python-Markdown and pandoc would
    derive different ones from an identifier with a full stop."""
    return re.sub("[^a-z0-9]+", "-", check)


def and_list(names):
    """Names joined as prose: 'a', 'a and b' or 'a, b and c'."""
    return names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]


def listed(label, items):
    """A list under its label, or the label with 'none' for an empty list."""
    return [f"{label}:", "", *items] if items else [f"{label}: none."]
```

[`audit()`][mixedcheck.audit] runs the checks of the registry, which the R and
Python packages share. This page explains what a check reads, when it runs and
what the status of its findings means. It then lists every check that the
package runs, with its summary, its remedies and its references, from the
registry that [`read_registry()`][mixedcheck.read_registry] returns.

## What a check is

A check examines one property of the design of a model or of its data, such as
whether two grouping factors divide the data into the same groups. Each check
is an entry of the registry, and the
[registry specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/registry.md)
defines the members of an entry. The entry states what the check reads, the
statistics it computes, the thresholds and rules that decide its status, the
messages it can report, the remedies it can suggest and its sources. The two
packages implement each check from the same entry. They compute the same
statistics, which agree exactly or, for real numbers, within a small
tolerance, and they give a finding the same status unless it lies near a
threshold.

A check yields one finding for each element of its scope to which it applies.
The scope of a check is one of these.

| Scope | One finding for |
|------|--------------|
| model | the model as a whole |
| grouping_factor | each grouping factor |
| grouping_factor_or_model | each grouping factor, or the model as a whole when it has no grouping factor |
| grouping_factor_pair | each pair of grouping factors |
| grouping_column_pair | each pair of grouping columns, and each grouping column with the column of the direct parent of its unit when that column is not a grouping column |
| fixed_term | each fixed term other than the intercept |
| fixed_term_by_factor | each fixed term other than the intercept, with each grouping factor |
| random_term | each random term |
| assignment | each entry of the assignment block of the declaration |
| column | each column that the check reads as labels |

A finding records its check, with the version and tier of the check, the part
of the design that it covers and its status. An available finding also records
its statistics and a message that states what the check found. Printing the
[`Results`][mixedcheck.Results] object that `audit()` returns shows one line
for each finding, as in the audits of [Get started](getting-started.md). The
line gives the check and the part of the design, followed by the finding and
its message or by the reason why the finding is not available.

## Tiers and the outcome

The tier of a check states how it reads the outcome, and it decides when the
check runs.

| Tier | What the check reads | When it runs |
|--|----------|--------|
| T0 | the declaration, the formula and the columns that they name, apart from the outcome, its number of trials and the columns derived from the outcome | in every audit |
| T1 | the outcome as well, alone or by grouping factor | when `outcome_access` is 'T1' or 'T2', with a reason |
| T2 | the outcome together with the predictors | when `outcome_access` is 'T2', with a reason, in an exploratory run (`exploratory=True`) |

The checks of tier T0 read the table of data or its design sample, and those
of tiers T1 and T2 read the analysis sample. The design sample leaves out the
rows that lack a value in a column that the model reads or that
`sample_columns` names, other than the outcome and its number of trials. The
analysis sample leaves out, in addition, the rows without an outcome or
without a positive number of trials, and
[`design_samples()`][mixedcheck.design_samples] returns both.

An audit at T1 or T2 records its access to the outcome in the access log of its
results document. The log has an entry for the outcome column at each tier from
T1 to the tier that the audit reached. The column of the number of trials,
where there is one, has an entry at each of those tiers as well. Each entry
holds the reason given and a keyed commitment to its column. The log records
the access as 'planned' when the run belongs to a plan, given with the argument
`plan`, and as 'exploratory' otherwise. Checks of a tier that the run did not
reach yield no finding, so an audit at T0, the default, reports nothing about
the outcome.

Some checks concern one kind of outcome. The family class of an audit follows
its argument `family`. Without one, it follows the plan given with the argument
`plan` or, without a plan, the measurement level that the declaration gives the
outcome, as the entry of `audit()` in the API reference sets out. A check that
does not apply to that class yields no finding at all. The entries below name
the family classes of the checks that apply to some classes only.

## What the status of a finding means

The status of a finding has up to six fields, which the
[conventions](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/conventions.md)
of the specification define under Status fields. `availability` and
`assessability` say whether the check ran and whether it could assess the
design, as the next section explains. `finding` grades what the check found,
and `threshold_proximity` and `validation` qualify the grade. `optimisation`
belongs to checks of fitted models, of which registry 0.1.0 has none. Of these
fields, the printed line shows only `finding`, with spaces between its words,
as in 'detectable inconsequential', or the reason why the finding is not
available. `results.document["findings"]` holds every field of every finding.

Of the three values of `finding`, 'consequential' marks a departure at or above
the threshold of consequence of the check. In registry 0.1.0, every such
finding rests on a rule that compares no statistic with a threshold. The rule
states an exact fact of the design or the data, such as a key value shared by
two rows or a randomisation unit missing from the random part of the model. A
consequential finding needs attention before the model is fitted. Its message
says what is wrong, and the remedies of its check, listed below, give the
usual repairs.

'detectable_inconsequential' marks a departure below that threshold. A rule
that compares a statistic with a threshold that has not been validated grades
a finding 'detectable_inconsequential' at most, however large the departure.
Such a finding therefore calls for judgement. Its message and statistics show
how large the departure is, and whether it matters depends on the study.
'consistent' means that the check found no departure. That is a clean result
only when the check could assess the design, as the next section explains.

`threshold_proximity` is 'near_threshold' when a real-valued statistic lies
within a narrow band around a threshold that a rule of the decision names, and
'clear' otherwise. It is 'near_threshold' as well when a computed value that
the check compares with a tolerance, such as an eigenvalue or the optimum that
a solver finds, lies close to that tolerance. The bands are wide enough that a
decision that differs between R and Python is 'near_threshold' in at least one
of them. The grade of such a finding could have gone either way, so its
statistics say more than its grade.

`validation` is 'descriptive' for every available finding of registry 0.1.0.
No study has yet validated a threshold of the registry, whatever its source,
and a finding whose decision uses no threshold stays descriptive until a
validation study covers it. The values 'validated' and
'outside_validated_range' belong to thresholds and rules that such a study
covers.

## Assessability and availability

`assessability` says whether the check can detect what it looks for in this
design. 'adequate' means that it can, and for the deterministic checks of
registry 0.1.0, that the check is exact. 'not_assessable' means that it cannot,
with the reason 'prerequisite_unmet' and a detail that names the missing
prerequisite, such as 'level_with_two_rows' when no level of a grouping factor
has two or more rows. The value 'weak' and the reason 'low_detection' rest on
the rate of detection that a validation study gives a check, so no check of
registry 0.1.0 gives them. In registry 0.1.0, a check that cannot assess the
design grades its finding 'consistent', and its message says what could not be
assessed. Such a finding says nothing either way, so a consistent finding is a
clean result only when its assessability is 'adequate'.

`availability` says whether the check ran. A check that did not run yields one
finding for the whole check, with an empty scope. A finding that the privacy
filter withholds as a whole is not available either, and it keeps its scope.
Such findings have no message and no statistics, and their status holds the
availability alone, with a reason and a detail. Printing shows them as 'not
available', with the reason and detail in brackets. With registry 0.1.0, an
audit can give these reasons.

- 'declaration_missing': the check needs a field of the declaration that is
  absent, or that counts as absent because `/provenance/inferred` lists it, as
  it lists every entry of a draft from
  [`draft_design()`][mixedcheck.draft_design] until the analyst accepts the
  entry by removing its pointer. The detail locates the field, such as
  `/observation/key` for keys.duplicates, and declaring or accepting the field
  lets the check run.
- 'package_missing': a package that the check needs is not installed, and the
  detail names it. In R, outcome.separation needs the suggested package
  lpSolve, and installing it lets the check run. In Python, the check uses the
  HiGHS solver of scipy, which the package requires, so this reason does not
  arise.
- 'too_large': the problem exceeds a size limit of the registry, and the
  detail names the parameter that holds the limit, such as max_z_columns of
  identifiability.gram_rank.
- 'privacy_suppressed': the privacy filter of shareable mode, the default,
  withheld the finding as a whole. It does so only for a finding of a check of
  tier T1 or T2, with the detail 'decision', when its status or message would
  disclose a value that the filter protects, such as a count of persons that
  it suppresses. The
  [privacy specification](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/privacy.md)
  sets out these cases under Decisions. The filter also withholds single
  statistics of available findings with the same reason, and their messages
  then leave those statistics out. Internal mode, with `privacy="internal"`,
  withholds nothing, and its documents must stay on the analyst's machine.

## Remedies and references

The remedies of a check are the responses to its findings that the registry
suggests, from correcting the data or the declaration to changing the model or
what is reported. Neither package applies a remedy by itself. Two marks in the
entries below matter for an analysis planned before the outcome is seen. A
remedy marked as reading the outcome cannot be applied without looking at the
outcome. A remedy marked as changing the estimand changes what the focal
coefficients estimate, so it departs from estimands stated beforehand.

The references of a check are its sources. Publications are cited in full,
with a link where one exists. Other references name a section of the design
documents or of the specification, such as Q4 of
[02-decisions.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/design/02-decisions.md)
or a rule of [ir.md](https://github.com/pablobernabeu/mixedcheck/blob/main/docs/spec/ir.md).
The rest give the argument behind the check, in the citation or in the
documents it names, such as an item of the review catalogue with the
corrections made when it was checked. The summaries cite the design documents
and the specification in the same way.

## The registry installed with the package

`read_registry()` returns the copy of the registry that comes with the
package. Its entries, in ascending order of identifier, hold every member of
each check, among them the statistics, thresholds, decision rules and messages
that this page leaves out.

```python exec="1" source="block" result="text" session="checks"
from collections import Counter

import mixedcheck

registry = mixedcheck.read_registry()
print(registry["registry_version"])
print(dict(Counter(entry["tier"] for entry in registry["entries"])))
```

The sections below list the checks of each tier from these entries. The table
of a tier gives the identifier, scope and title of each check. A section for
each check then gives its summary, its family classes where it has some, its
remedies and its references.

The summaries use the terms of the specification. Stream B is the audit that
`audit()` runs. The IR is the canonical intermediate representation of a
model, a description that both packages build identically from the formula,
the declaration and the data. The ID scope of a unit, `id_scope` in the
declaration, says whether a label of the unit denotes the same member wherever
it appears or only within a member of its parent unit. REML stands for
restricted maximum likelihood, and NFC for the Unicode normalisation form in
which labels are compared.

## Checks of tier T0

Every audit runs the checks of tier T0, which read no outcome.

```python exec="1" idprefix="" session="checks"
checks_markdown("T0")
```

## Checks of tier T1

An audit runs the checks of tier T1 when its argument `outcome_access` is 'T1'
or 'T2'. They read the outcome alone or by grouping factor.

```python exec="1" idprefix="" session="checks"
checks_markdown("T1")
```

## Checks of tier T2

Only an exploratory audit at T2 runs the checks of tier T2, which relate the
outcome to the predictors.

```python exec="1" idprefix="" session="checks"
checks_markdown("T2")
```
