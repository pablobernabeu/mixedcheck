# Results, plans and estimates

This document specifies three documents and a companion file: the results document with its access log, the internal sidecar that accompanies a written results document, the Stream B plan and the bring-your-own estimates of the fitted-model contract. It sets out their members and their meaning, the rules that the validators enforce in code, the order in which every check runs and the code that each failure reports. It is normative together with [spec/schemas/results.schema.json](../../spec/schemas/results.schema.json), [spec/schemas/plan.schema.json](../../spec/schemas/plan.schema.json) and [spec/schemas/estimates.schema.json](../../spec/schemas/estimates.schema.json), and where a schema and this document disagree, this document prevails and the schema is corrected. [conventions.md](conventions.md) defines the reader, the two profiles, hashing, keyed commitments and the status fields, [errors.md](errors.md) the error codes, the structural checks and the order of reported issues, and [registry.md](registry.md) the checks whose findings a results document holds.

## Scope

| Document | Schema | Profile | Written in | Validator built in |
|---|---|---|---|---|
| results document, with its access log | results.schema.json | data | M2 (Stream B) and M5 (Stream A) | M2 |
| internal sidecar | results.schema.json, `$defs/sidecar` | data | M2 | M2 |
| plan, version 0.1 | plan.schema.json | hashable | M3 | M3 |
| bring-your-own estimates, contract version 0.1 | estimates.schema.json | data | by the user's own code, read in M5 | M5 |

M1 fixes the formats so that the milestones that write and read them build on one definition. The results document and the sidecar are complete for the Stream B audits of M2. The plan and the estimates are drafts at version 0.1 that M3 and M5 refine, since no package yet applies the stopping rule or fits a rung, and the adapters do not yet exist. After the first release, any change to them raises their MINOR version (conventions.md, Versions).

## Common rules

### Reading and versions

A document is read with the strict reader in its profile (conventions.md, Strict reader), which reports at most one issue and stops there. Each document has a version member, checked before anything else.

| Document | Version member | Supported line |
|---|---|---|
| results document | `results_version` | 0.1.x |
| internal sidecar | `sidecar_version` | 0.1.x |
| plan | `plan_version` | 0.1.x |
| bring-your-own estimates | `contract_version` | 0.1.x |

If the value is an object whose version member is a string, the string must match `^0\.1\.(0|[1-9][0-9]*)$` and have at most 32 characters. Otherwise, E1441 is reported at the version member alone, with the supported version '0.1.x', and nothing else is checked. A missing or non-string version member is left to the structural check.

Documents also record the versions of the package and the shared specification that wrote them, in the member `versions` (`versions` in defs.schema.json): the package version as the package reports it, and the registry, schema and canonicaliser versions of spec/versions.json (03-execution-plan.md, Versions).

### Validation

After the version, a validator checks the value against the document's schema as errors.md (Structural validation) describes, together with the rules that defs.schema.json states in descriptions, such as the day of every `utc_timestamp` (E1406) and characters outside the Basic Multilingual Plane in a `column_name` (E1207). The schema's reference to `hashable_value` or `data_value` is not checked again, because the reader or writer has enforced the profile. When the structure is valid, the validator applies the rules enforced in code, which the sections below list for each document. The issues of each step are sorted by JSON Pointer, then by code and then by message, and capped at 100 with W1490 (errors.md, Reporting rules).

Locations are JSON Pointers into the document as read (RFC 6901). Names of columns, grouping factors, terms and units are compared after NFC normalisation (conventions.md, NFC), and other strings code point by code point. Numbers are compared by value, and values for equality as errors.md (Structural validation) defines it.

### Sections and their hashes

A hash recorded in a document covers the canonical bytes of a section at a JSON Pointer that the schema names, and the section never contains its own hash (conventions.md, Hashes). The sections are these.

| Section | Hash | Recorded at |
|---|---|---|
| `/design` of a plan | design-plan hash | `/design_plan_hash` of the plan, and `/access_log/plan/design_plan_hash` of a results document bound to it |
| `/bindings/i/binding` of a plan | execution binding hash | `/bindings/i/hash` of the plan, and `/inputs/execution_binding_hash` of a Stream A results document |
| `/access_log` of a results document | none | the access log is a section of the results document without a hash of its own (02-decisions.md, Q3) |

A recorded hash that differs from the SHA-256 of the canonical bytes it covers gives E1321.

## Results document

A results document records one run of checks: the Stream B audits of a design, or the Stream A diagnostics of a fitted model. Both packages always return the results as an object, and write it only to a path the caller gives, or to the temporary directory in examples and tests (02-decisions.md, cross-cutting conventions).

### Members

| Member | Content |
|---|---|
| `results_version` | the version of the document, 0.1.x |
| `created` | the UTC time at which the document was written |
| `stream` | 'B' for design audits and 'A' for the diagnostics of a fitted model |
| `versions` | the package, registry, schema and canonicaliser versions |
| `software` | the language, the version of R or Python, the NFC library and other packages used |
| `privacy` | the privacy mode, the parameters of the privacy filter and the disclosure unit |
| `inputs` | the hashes and keyed commitments of the inputs |
| `access_log` | the section that records access to the outcome |
| `findings` | the findings, each with its six status fields, statistics and support |

Every member is required. The schema allows no other member anywhere.

### versions and software

`versions` holds what `spec_versions()` returns, with the version of the package itself, so that a result can be matched with the specification that produced it (03-execution-plan.md, Versions).

`software.language` is 'R' or 'Python' and `software.runtime` the version of R or of Python. `software.unicode` records the library that computes NFC and its version, because NFC agrees across the packages only for code points assigned in Unicode 14.0 (conventions.md, NFC): in R, `library` is 'utf8' and `version` the version of the utf8 package, and in Python, `library` is 'unicodedata' and `version` is `unicodedata.unidata_version`. `software.packages`, when present, maps the name of each other package whose results the findings use, such as an engine, to its version as that package reports it. It names the solver of the separation check whenever the check passes its family filter and its availability rules, also when it solves no program because a class is empty and when the privacy filter suppresses its finding, so that it shows nothing about the outcome ([privacy.md](privacy.md), Guarantees).

### privacy

`privacy.mode` is 'shareable' or 'internal'. A shareable document passed through the privacy filter of the shared view model ([privacy.md](privacy.md)) and meets the invariants under Shareable documents below. An internal document did not pass through it. It is made only when the caller asks for internal mode explicitly, is written to a file whose name ends in '.internal.json' (Writing) and carries a banner in every report built from it, printed results included (02-decisions.md, Q5). The two banners are these, written as they stand in ASCII:

| Mode | Banner |
|---|---|
| shareable | Shareable output: the privacy filter has reduced the risk of disclosure, but this report is not anonymous data. |
| internal | INTERNAL: this report holds values that the privacy filter has not checked, such as small counts and labels. Do not share it. |

`min_count`, `dominance`, `rounding_base` and `zeros_disclosive` are the parameters of the filter, copied from the compiled registry (registry.md, The compiled registry), and stage 5 checks that they equal its values (E7046). The dominance share is copied as its decimal string. Registry 0.1.0 sets `zeros_disclosive` to true, under which E7020 counts 0 as below `min_count`, and E7046 holds a document to the value of its registry. A registry that set it to false would let step 3 of the filter write a count of 0 and E7020 accept one.

`privacy.disclosure_unit` names the unit whose distinct members the filter counts, with `source` 'declared' when the declaration names it in `disclosure_unit` and 'participant' when it is the one declared unit with role 'participant' (conventions.md, Declaration fields). Without it, there is no disclosure unit.

### inputs

`inputs` holds the public hashes and the keyed commitments of 02-decisions.md (cross-cutting conventions).

- `registry_hash` is the registry hash, the SHA-256 of the bytes of the compiled registry the package used.
- `declaration`, present when the run had a declaration, holds the declaration hash, its vocabulary version, whether it is a draft with inferred entries and whether it is a minimal declaration, which `audit()` records by validating it again as one after the ordinary validation has passed (declarations.md and 03-execution-plan.md, M2).
- `model`, present when the run had a model, holds the formula as the caller gave it, with each tab, line feed and carriage return written as a space, the family class (registry.md, Family classes) and the IR hash (ir.md). In a shareable document, the IR hash covers the IR in which each 'mean' centring holds the significant digits of its constant in place of the constant, as before the data are seen, since the constant is a mean over the design sample, which an unkeyed hash would let a reader confirm by a search over candidate values (conventions.md, Hashes, and [privacy.md](privacy.md), Guarantees). The levels of categorical predictors stay, since they come from the declaration or from the whole table and so depend on no sample, and the names that the outcome-blind findings write, which privacy.md (Decisions) accepts, show levels of predictors too.
- `data`, present when the run read data, holds keyed commitments by what they cover: `data_file` to the bytes of the raw data file, when the run read the data from a file, and `analysis_table` to the canonical analysis table (Analysis table commitment below), always (conventions.md, Keyed commitments).
- `execution_binding_hash`, present when Stream A executed a plan, is the hash of the execution binding it ran. It requires `/access_log/plan` (E7004).

The design-plan hash is recorded in the access log, and the commitment to the outcome column in each access log entry that read it. The results file hash, the SHA-256 of the written file, cannot be part of the file it covers, so it is recorded in the internal sidecar and in exports that include the file (02-decisions.md, Q5).

### Access log

The access log, at `/access_log`, records access to the outcome (02-decisions.md, Q3). It records the accesses of the run that produced the document. Earlier accesses enter it only through the frozen plan's stamp and through the attestation.

- `plan` is present when the run is bound to a frozen plan. It holds the plan's design-plan hash and `outcome_access`, the highest tier at which the outcome had been read when the plan was frozen, copied from the plan. The report header shows that tier. Without a plan, it shows the highest tier among the entries.
- `outcome_seen` is the attestation that the outcome had been seen before the run, as for secondary data, taken from `/provenance/outcome_seen` of the declaration or from the caller's argument `outcome_seen`, which must agree with the declaration when both give it. Without it, the report states that there is no attestation. The package cannot verify it.
- `entries` lists, in the order in which the accesses happened, one entry at T0 and, for each tier from T1 to the highest tier that the run reached, one entry for the response and then one for its trials column when the IR's response has one, whether or not a check of the tier reads them, since the entry records the access that the caller authorised.

An entry has the tier, the UTC time and the mode. At T0, the mode is 'outcome_blind', and the entry has no outcome and no reason, because T0 checks read no outcome. At T1 and T2, the mode is 'planned' when the access was bound to the frozen plan and 'exploratory' otherwise, and the entry has the outcome column with a keyed commitment to it (Outcome column commitment) and the reason the caller gave, written as given. A T1 access without a plan runs in the mode labelled exploratory, and a plan created afterwards records it in its `outcome_access` (02-decisions.md, Q3). A package records an access as planned only after it has read the plan file that the caller gives, validated it (Plan, Validation, including E1321 on `/design_plan_hash`) and found that the run's declaration hash equals `/design/declaration_hash`, its IR hash equals the IR hash of a rung and its family is `/design/family/name`, which the run takes when the caller gives none. Otherwise it refuses the access with E7310, naming the member that differs, so that a hash string alone never makes an access planned.

### Outcome column commitment

The commitment of an access log entry covers 'outcome_column' (conventions.md, Keyed commitments). Its message is the canonical bytes (conventions.md, Serialisation) of an object with three members.

- `column`: the name of the outcome column, the response or its trials column.
- `key`: the columns of the declared observation key, in declared order, or an empty array when no key is declared or the key counts as absent (registry.md, Terms).
- `rows`: one array for each row of the table as the table reader returns it ([tables.md](tables.md)), before any row leaves the analysis sample, holding the values of the key columns in order followed by the value of the outcome column. Values are written as a writer in the data profile writes them: a missing value as null, a number as a double, a non-finite double as 'NaN', 'Infinity' or '-Infinity', a string as read and a boolean as true or false. With a key, the rows are ordered by the canonical bytes of the array of their key values, compared byte by byte with a prefix first, and rows with equal key bytes, which keys.duplicates reports, by the canonical bytes of the whole row in the same way, so that the commitment does not depend on the order of the rows in the file. Without a key, they are in the order of the table.

For example, with the key 00 01 02 … 1F of conventions.md (Keyed commitments, Example), whose identifier is `630dcd2966c43366`, an outcome column 'post' with the key columns 'pupil' and 'wave' and four rows gives the 98 bytes

```text
{"column":"post","key":["pupil","wave"],"rows":[["p1",0,12],["p1",1,15],["p2",0,null],["p2",1,9]]}
```

and the commitment `75cc1f029d23f7ee37f8b3e0f1dc93e2d78b113b88d69f62a617346a6edafe7f`.

### Analysis table commitment

The commitment of `/inputs/data/analysis_table` covers 'analysis_table' (conventions.md, Keyed commitments). Its message is the canonical bytes of an object with three members, in the form of the outcome column commitment above, so that data passed as a data frame have a commitment as data read from a file do.

- `columns`: the names of the columns of the table as the table reader returns them, or of the data frame passed in, in their order, without the outcome columns: the response, its trials column and the columns that the declaration gives the role outcome or outcome_derived.
- `key`: the columns of the declared observation key, in declared order, or an empty array when no key is declared or the key counts as absent (registry.md, Terms).
- `rows`: one array for each row of the table, before any row leaves a sample, with the values of `columns` in order, written as for the outcome column commitment. With a key, the rows are ordered by the canonical bytes of the array of their key values, compared byte by byte with a prefix first, and rows with equal key bytes by the canonical bytes of the whole row, and without a key they are in the order of the table.

The table leaves out the outcome. A T0 run reads no outcome, so it makes no commitment to an outcome column, and each access to the outcome at T1 or T2 records its own commitment to the outcome column in the access log. A run that reads its data from a file still commits in `data_file` to the bytes of the whole file, outcome included (inputs above). The analysis table of a T1 run is then the same as that of the T0 run on the same data, so that the two documents can be matched. Values are those that `audit()` reads, after the declaration's missing values are applied to a data frame in memory (03-execution-plan.md, M2).

For example, with the key 00 01 02 … 1F, the outcome 'post' and the columns 'pupil', 'wave', 'arm' and 'post' in that order, the observation key 'pupil' and 'wave' and four rows give the 118 bytes

```text
{"columns":["pupil","wave","arm"],"key":["pupil","wave"],"rows":[["p1",0,"A"],["p1",1,"A"],["p2",0,"B"],["p2",1,"B"]]}
```

and the commitment `72de9a1b287c8601cdbab959ce1192af4fe02a10030e6bc721928ba52d8b0391`.

### Findings

A finding is the result of one check for one element of its scope (registry.md, Scopes). It has these members.

- `check`, `check_version` and `tier`: the identifier, version and tier of the registry entry.
- `scope`: the parts of the scope element, named as registry.md names them ('factor', 'first', 'second', 'term', 'column' and 'unit'), each the name of a column, grouping factor, term or unit as the IR or the declaration gives it. The scope of 'model' is the empty object.
- `status`: the six status fields (conventions.md, Status fields). When availability is not_available, no other field is present. When it is available, assessability, finding, threshold_proximity and validation are present, and optimisation is present exactly when the entry's `fitted_model` is true (E7044).
- `message`: for an available finding, the message that the decision named, by its name in the entry, and its text as rendered (registry.md, Messages), after the privacy filter in a shareable document.
- `statistics`: for an available finding, the statistics by their names in the entry. A statistic that its definition leaves absent, such as a ratio whose denominator is 0, is left out.
- `support`: for an available finding, the counts behind it that the privacy filter needs.

A check that is not available as a whole yields one finding with an empty scope (registry.md, Availability), and a check of the scope grouping_factor_or_model yields one finding with an empty scope for a model without grouping factors. A check whose families do not include the family class of the run yields no finding (registry.md, Family classes). Checks of a tier at which the run did not read the outcome, such as the T1 checks of an outcome-blind run, yield no finding, and a report lists them as not assessed from the registry and the tiers that the access log records, as every report states what could not be assessed (02-decisions.md, Q5). A finding for one scope element that the privacy filter suppressed as a whole is not_available with the reason privacy_suppressed and the detail 'decision' (privacy.md, Decisions) and keeps its scope. A finding that is not available has no message, statistics or support.

Findings are ordered by `check`, compared code point by code point with a prefix first, and findings of the same check by their scopes. A scope is compared through the list of its parts in ascending order of part name, as pairs of a name and the NFC form of the value: pairs are compared in turn, first by name and then by value, each code point by code point, and a list that is a prefix of the other comes first. Two findings with the same check and equal lists are duplicates.

### Statistics

Each statistic is an object with the kind of its registry entry, its value and, for a count or a ratio, its count class.

| Kind | value |
|---|---|
| count | a non-negative integer |
| ratio | the double a / b of its two counts, which is not negative |
| real | a double, or 'NaN', 'Infinity' or '-Infinity' for a computed non-finite value |
| reals | an array of such doubles |
| category | one of the values that the entry lists |
| boolean | true or false |
| names | an array of names of columns, terms, grouping factors or parameters |
| labels | an array of labels, each as a string as ir.md (Z) writes the levels of a grouping factor, or pseudonyms in a shareable document |

`count_class` is 'person' or 'non_person'. An entry's class by_unit is resolved for each finding from the disclosure unit as registry.md (Statistics and counts) describes, so that the document records the class that the filter applied.

`value` is null exactly when the value was not written, and `availability` is then present with the value not_available and its reason. A value that the privacy filter suppressed has the reason privacy_suppressed, with the detail that names the rule that suppressed it ([privacy.md](privacy.md), Steps): 'internal_only', 'min_count_rule' or 'dominance' for a value of a finding that fails the minimum-count or the dominance rule, 'min_count' for a person count below min_count, 'quantile', 'ratio' or 'secondary'. An `availability` member beside a value that is not null is an error (E1404).

`quantile` records, for a statistic that is the p-quantile of n values, the probability p, from 0 to 1, and n, which the privacy filter needs (02-decisions.md, Q5). It is allowed for statistics of kind count and real. A minimum is the quantile 0 and a maximum the quantile 1, so that the quantile rule also keeps minima and maxima out of shareable output. The registry entry of a statistic that is an order statistic states its p and the count that gives n (registry.md, Statistics and counts), as the level sizes of structure.cluster_sizes and the median minority count of outcome.minority_events do. A finding writes the quantile with the entry's p for every such statistic, whether its value is written or not, and for no other statistic (E7041 and E7045), so that the quantile rule applies to every quantile of a shareable document, and writes n exactly when that count is written in the finding, with its value, so that n never shows a count that the filter suppressed (E7025). The count that gives n is the statistic of the same finding that the entry names in the n of its quantile, such as `levels` for the level sizes of structure.cluster_sizes and for `median_minority` of outcome.minority_events. It is written when the finding has it with a value that is not null.

### Support

`support` holds the counts behind a finding that the privacy rules of 02-decisions.md (Q5) use.

- `rows` is the number of rows of the sample that the check reads, as the `sample` of its registry entry names it: the table, the design sample or the analysis sample (registry.md, Tier and inputs).
- `contributors.basis` says who supplied those rows. It is 'disclosure_unit' when the document has a disclosure unit, and a contributor is then a member of that unit. Without a disclosure unit, it is 'grouping_factors' when the model has grouping factors, and a contributor is then a level of a grouping factor, and 'rows' otherwise, when each row is a contributor (E7006). A row in which a label column of the disclosure unit, or with the basis grouping_factors the grouping column, is missing counts in `rows` but belongs to no contributor.
- `contributors.distinct` is the number of distinct contributors among the rows. With the basis grouping_factors, it is the smallest number of distinct levels over the grouping factors, as the rule 'at least k distinct levels of every grouping factor' requires.
- `contributors.dominated` states whether the finding fails the dominance rule: whether c × 10^d ≥ m × rows in integer arithmetic, where c is the sum of the rows of the `dominance.contributors` largest contributors and m / 10^d is the dominance share, false when there are no rows. With the basis grouping_factors, it is true when the rule fails for some grouping factor. The share itself is not written, since with the rows it would give back c, the rows of the largest contributors.

The assignment checks, structure.label_incidence and structure.id_scope_evidence compute their statistics over the rows of an assignment or of a pair of columns, and their `rows` and `contributors` count the design sample, which their entries name.

`rows` and `distinct` are person counts, each written as an object with `value` and, when the value is not written, `availability`, as for statistics. The filter suppresses them with the detail 'min_count' when they are below min_count, and may suppress them with the detail 'secondary' so that the sizes of two samples cannot give back the rows or members that leave one of them, which for `rows` replaces 'min_count' ([privacy.md](privacy.md), Across findings). The filter compares no sample with the analysis sample when the document does not show it, that is, when every finding on the analysis sample is not available or suppressed as a whole (privacy.md, Across findings).

### Shareable documents

A shareable document meets the invariants below. They are necessary conditions that the filter ([privacy.md](privacy.md)) guarantees and that a validator can check from the document alone. The filter suppresses further values, for example by secondary suppression, and a validator never reports a value that was suppressed. Let k be `privacy.min_count`. An available finding fails the minimum-count rule when its `support.contributors.distinct.value` is below k, or null with a detail other than 'secondary', and fails the dominance rule when its `support.contributors.dominated` is true. The filter decides both from the counts it knows (Support).

1. Every person count that is written is at least k (E7020). The person counts are the values of statistics of kind count with the class person, `support.rows` and `support.contributors.distinct`. A count of 0 is below k and therefore suppressed, which also treats zeros of person attributes as disclosive.
2. When a finding fails the minimum-count rule or the dominance rule, every statistic of kind real, reals or labels and every statistic of kind count or ratio with the class person has the value null (E7021). The issue names the rule as 'minimum-count' when the finding fails that rule, and as 'dominance' otherwise. Counts and ratios with the class non_person, booleans, categories and names stay, because counts of non-person units, parameters and df are shown exactly (02-decisions.md, Q5), apart from the counts of columns that rule 6 of privacy.md (Across findings) suppresses with the levels that they give back.
3. A statistic with `quantile` p is written only when its quantile has n and n × min(m, 10^d − m) ≥ k × 10^d in integer arithmetic, where m / 10^d is the shortest decimal that represents p (conventions.md, Serialisation), and otherwise has the value null (E7022). So with k = 10, the quantile 0.9 of 100 values is written, whereas n × (1 − p) computed in doubles would give 9.999999999999998. Two written quantiles of a finding with the same n and different p that each meet this rule also need n × |m_p − m_q| ≥ k × 10^d, with p and q written as m_p / 10^d and m_q / 10^d to the larger of their numbers of decimals, and both get E7022 when they fail it, the spacing condition of privacy.md (Steps, 4). The filter applies the same rule.
4. Every item of a labels value is a pseudonym: '#' followed by a positive integer without leading zeros, such as '#1' (E7023). The internal sidecar maps each pseudonym to its label.

Each written value gets at most one of these issues, the first that applies in the order E7020, E7021, E7022 and E7023, and the items of a labels value that E7021 reports are not checked for pseudonyms. A fifth invariant needs the registry entry and is checked in stage 5: a statistic of kind ratio whose numerator or denominator, as the entry names them, is suppressed, whatever its class, or is a person count that is not written or is below k, has the value null (E7024), so that a written ratio and a written numerator or denominator cannot give back a suppressed count. A numerator or denominator that the finding leaves out is a person count when its entry gives it the class person, or the class by_unit and the ratio is written with the class person, since a ratio has the class of its numerator and denominator. The third invariant reads the quantile that the document writes, and stage 5 checks that it is the quantile of the entry, with the entry's p, so that a document cannot leave a quantile out of the rule by leaving out or changing its quantile (E7041 and E7045). The document holds no commitment key (E1315), no path, no user name and no host name: the schema has no member for any of them, and the free text it holds, the formula and the reasons in the access log, is written as the caller gave it.

### Writing

A written results document consists of exactly its canonical bytes (conventions.md, Serialisation), so the results file hash is the SHA-256 of the document's canonical bytes. When the document holds a keyed commitment or a pseudonym, which every document of `audit()` does through its analysis table commitment, the writer also writes an internal sidecar beside it, at a path the caller gives. The file of an internal document and the sidecar have names that end in '.internal.json', and the file of a shareable document does not, so that the name shows which files may leave the analyst's machine. `write_results()` refuses a path whose name does not match what the file holds with E7010, and adds no suffix itself, so that the caller always sees the name of the file written.

### Internal sidecar

The internal sidecar holds what must not leave the analyst's machine (02-decisions.md, cross-cutting conventions). It is a data-profile document that `urn:mixedcheck:schema:results#/$defs/sidecar` describes, with these members.

| Member | Content |
|---|---|
| `sidecar_version` | the version of the sidecar, 0.1.x |
| `results_hash` | the SHA-256 of the bytes of the results file that the sidecar accompanies |
| `keys` | the commitment keys of the results document, as `commitment_key` objects (conventions.md, Keys) |
| `pseudonyms` | for each pseudonym of the results document, the pseudonym, the column or grouping factor whose label it replaces and the label as the data give it |

02-decisions.md also places observation keys and the labels of predicted random effects in the sidecar. No check of registry 0.1.0 writes key values or labels of rows, since keys.duplicates writes only counts, so the sidecar of M2 holds neither. M5 adds the labels of predicted random effects, and any observation keys that its checks write, as a MINOR version.

The rules enforced in code are these.

| Code | Rule | Location |
|---|---|---|
| E1321 | A key identifier is the first 16 hexadecimal digits of the SHA-256 of the 32 bytes of its key. | `/keys/i/key_id` |
| E7060 | A pseudonym differs from every earlier pseudonym. | `/pseudonyms/i/pseudonym` |
| E7061 | A key identifier differs from every earlier key identifier. | `/keys/i/key_id` |

Verification reads a results file with its sidecar, and runs only when the sidecar has passed its own reading, version, structure and rules. It reports, in this order, E1321 at `/results_hash` when the hash differs from the SHA-256 of the results file, E1313, without a location, once for each key identifier that a commitment of the document names and the sidecar does not hold, in the order in which the commitments first name them, with the data E1321 at `/inputs/declaration/hash` when the caller gives a declaration whose hash is not the one there, or the run had none, and E1314 at each commitment that the data do not match, in the order of the commitments (conventions.md, Keyed commitments). The commitments are taken in the order of their pointers as errors.md (Reporting rules) sorts locations, and a commitment whose key is missing is not recomputed.

### Validation

The validator of a results document works in five stages and stops after the first stage that reports an issue.

1. Reading, in the data profile.
2. Version, at `/results_version`.
3. Structure, against results.schema.json.
4. Document rules, the first step of the rules in code: the rules on findings and the access log, and, in a shareable document, the invariants above.
5. Registry rules, the second step, only when stage 4 found no issue.

Stage 5 compares `/inputs/registry_hash` with the hash of the compiled registry vendored with the package. If they differ, the document was produced with another registry, and the validator reports W7090 at `/inputs/registry_hash` and nothing else. If they are equal, it checks the parameters of the filter against the privacy block of the registry and each finding against the registry entry of its check.

Stage 4 applies these rules.

| Code | Rule | Location |
|---|---|---|
| E7001 | No finding has the same check and scope as an earlier finding. | `/findings/i` of each later finding |
| E7002 | No finding comes before the finding immediately before it in the order of findings. | `/findings/i` |
| E7003 | For each available finding, the access log has an entry of the finding's tier. | `/findings/i/tier` |
| E7004 | An entry with the mode 'planned', and `/inputs/execution_binding_hash`, have `/access_log/plan`. | `/access_log/entries/i/mode` and `/inputs/execution_binding_hash` |
| E7005 | The time of each entry is not earlier than that of the entry before it. | `/access_log/entries/i/time` |
| E7006 | The basis of every support is 'disclosure_unit' when `/privacy/disclosure_unit` is present, and 'grouping_factors' or 'rows' otherwise. | `/findings/i/support/contributors/basis`, with the values allowed |
| E7020 | In a shareable document, every person count that is written is at least min_count. | `/findings/i/statistics/s/value`, `/findings/i/support/rows/value` or `/findings/i/support/contributors/distinct/value` |
| E7021 | In a shareable document, a finding that fails the minimum-count or dominance rule writes no value of kind real, reals or labels and no person count or ratio. | `/findings/i/statistics/s/value` |
| E7022 | In a shareable document, a quantile without n, or one that fails the quantile rule above or its spacing condition, is not written. | `/findings/i/statistics/s/value` |
| E7023 | In a shareable document, every label is a pseudonym. | `/findings/i/statistics/s/value/j` |

Stage 5 applies these rules, E7046 to the document and the others to each finding. A finding whose check is not in the registry gets E7040 alone.

| Code | Rule | Location |
|---|---|---|
| E7040 | The check is an entry of the registry. | `/findings/i/check` |
| E7041 | `check_version` and `tier` equal those of the entry. The kind of each statistic equals the entry's, and so does its count class where the entry's class is person or non_person. Where the entry's class is by_unit, the count class is person in a document without `/privacy/disclosure_unit` (registry.md, Statistics and counts). The p of the quantile of a statistic whose entry gives it one is the number nearest to the entry's p. | `/findings/i/check_version`, `/findings/i/tier`, `/findings/i/statistics/s/kind`, `/findings/i/statistics/s/count_class` or `/findings/i/statistics/s/quantile/p`, with the value the entry requires |
| E7042 | Each statistic, the message and each scope part are defined by the entry. | `/findings/i/statistics/s`, `/findings/i/message/id` or `/findings/i/scope/p`, naming the kind 'statistic', 'message' or 'scope part' |
| E7043 | The scope of an available finding, or of a finding that is not available and has a non-empty scope, has every part of the entry's scope, apart from the part factor of the scope grouping_factor_or_model, which a finding for the model as a whole leaves out. | `/findings/i/scope`, once for each missing part |
| E7044 | The status of an available finding includes optimisation exactly when the entry's `fitted_model` is true. | `/findings/i/status` |
| E7045 | A statistic has a quantile exactly when its entry gives it one, whether its value is written or not. The rule holds in every document, since the entry decides which statistics are quantiles, and with the p of E7041 keeps a shareable document from writing a minimum, a maximum or another quantile outside the quantile rule of E7022. | `/findings/i/statistics/s` |
| E7024 | In a shareable document, a ratio whose numerator or denominator, as the entry names them, is suppressed, or is a person count that is not written or is below min_count, is not written. | `/findings/i/statistics/s/value` |
| E7025 | The quantile of a statistic whose entry gives it one has n only when the count that the entry names as n is written in the finding (Statistics), and n then equals the value of that count. The rule holds in every document, since it defines n, and keeps a shareable document from showing a suppressed count through n. A quantile without n is left to E7022, which keeps its value from being written in a shareable document. | `/findings/i/statistics/s/quantile/n` |
| E7046 | When the registry hash matches, `min_count`, `dominance/contributors`, `dominance/share`, `rounding_base` and `zeros_disclosive` of `/privacy` equal those of the privacy block of the registry, the share as the same decimal string, so that a document cannot lower the k that stage 4 reads from it. | `/privacy/min_count`, `/privacy/dominance/contributors`, `/privacy/dominance/share`, `/privacy/rounding_base` or `/privacy/zeros_disclosive`, with the value of the registry |

### Example

This shareable document records a planned Stream B run on the cluster-randomised trial of declarations.md (Example), with 480 pupils measured twice and 10 outcome values missing. The hashes and the digests of the data file and the analysis table are placeholders of the right form. The outcome commitment is the example above, and the key identifier that of the key 00 01 02 … 1F.

```json
{
  "results_version": "0.1.0",
  "created": "2026-11-08T09:06:00Z",
  "stream": "B",
  "versions": {
    "package": "0.1.0",
    "registry": "0.1.0",
    "schemas": "0.1.0",
    "canonicaliser": "0.1.0"
  },
  "software": {
    "language": "Python",
    "runtime": "3.13.1",
    "unicode": {"library": "unicodedata", "version": "15.1.0"}
  },
  "privacy": {
    "mode": "shareable",
    "min_count": 10,
    "dominance": {"contributors": 2, "share": "0.9"},
    "rounding_base": 5,
    "zeros_disclosive": true,
    "disclosure_unit": {"name": "pupil", "source": "participant"}
  },
  "inputs": {
    "registry_hash": "sha256:872491a30d60d598962de6e7b834ab76b2aa65fbab102c6ebaaae6acdc238822",
    "declaration": {
      "hash": "sha256:abcd0ee1fc2cdf511d8a85bd020c5f2f18468d6c442f5506fec7d859b8fea335",
      "vocabulary": "0.1.0",
      "draft": false,
      "minimal": true
    },
    "model": {
      "formula": "post ~ arm + pre + (1 | school/class)",
      "family_class": "gaussian",
      "ir_hash": "sha256:08c85bd37cdd0ffce8c39ecd7c7f0ff94e6f45af2aa986673b0c9f1a8a2fffea"
    },
    "data": {
      "analysis_table": {
        "algorithm": "hmac-sha256",
        "covers": "analysis_table",
        "digest": "9b0e1d3c5a7f24e6b8d1c0f3a2e5d4c7b6a9f8e1d2c3b4a5968778695a4b3c2d",
        "key_id": "630dcd2966c43366"
      },
      "data_file": {
        "algorithm": "hmac-sha256",
        "covers": "data_file",
        "digest": "3fd4fa71c858aa2220b2c7417504cdea3242c26ef0feadab0714f3a5d70fad51",
        "key_id": "630dcd2966c43366"
      }
    }
  },
  "access_log": {
    "plan": {
      "design_plan_hash": "sha256:a77de8a6daa1129516b14c8ca1e233a51a8414b202eac7c8acfbb9b485046ad4",
      "outcome_access": "T0"
    },
    "outcome_seen": false,
    "entries": [
      {"tier": "T0", "time": "2026-11-08T09:05:00Z", "mode": "outcome_blind"},
      {
        "tier": "T1",
        "time": "2026-11-08T09:05:30Z",
        "mode": "planned",
        "outcome": {
          "column": "post",
          "commitment": {
            "algorithm": "hmac-sha256",
            "covers": "outcome_column",
            "digest": "75cc1f029d23f7ee37f8b3e0f1dc93e2d78b113b88d69f62a617346a6edafe7f",
            "key_id": "630dcd2966c43366"
          }
        },
        "reason": "The T1 checks of the frozen plan."
      }
    ]
  },
  "findings": [
    {
      "check": "keys.duplicates",
      "check_version": 1,
      "tier": "T0",
      "scope": {},
      "status": {
        "availability": {"value": "available"},
        "assessability": {"value": "adequate"},
        "finding": {"value": "consistent"},
        "threshold_proximity": {"value": "clear"},
        "validation": {"value": "descriptive"}
      },
      "message": {
        "id": "unique",
        "text": "Every row has its own value of the observation key 'school', 'class', 'pupil' and 'wave'."
      },
      "statistics": {
        "rows": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "duplicate_rows": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "duplicated_keys": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "min_count"
          }
        },
        "conflicting_keys": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "identical_keys": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "missing_key_rows": {
          "kind": "count",
          "value": null,
          "count_class": "person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "key_columns": {"kind": "names", "value": ["school", "class", "pupil", "wave"]}
      },
      "support": {
        "rows": {
          "value": null,
          "availability": {"value": "not_available", "reason": "privacy_suppressed", "detail": "secondary"}
        },
        "contributors": {
          "basis": "disclosure_unit",
          "distinct": {
            "value": null,
            "availability": {"value": "not_available", "reason": "privacy_suppressed", "detail": "secondary"}
          },
          "dominated": false
        }
      }
    },
    {
      "check": "outcome.constant_clusters",
      "check_version": 1,
      "tier": "T1",
      "scope": {"factor": "school"},
      "status": {
        "availability": {"value": "available"},
        "assessability": {"value": "adequate"},
        "finding": {"value": "consistent"},
        "threshold_proximity": {"value": "clear"},
        "validation": {"value": "descriptive"}
      },
      "message": {
        "id": "none_constant",
        "text": "The outcome varies within every level of 'school' that has two or more rows."
      },
      "statistics": {
        "multi_row_levels": {"kind": "count", "value": 6, "count_class": "non_person"},
        "constant_levels": {"kind": "count", "value": 0, "count_class": "non_person"},
        "constant_share": {"kind": "ratio", "value": 0, "count_class": "non_person"}
      },
      "support": {
        "rows": {"value": 950},
        "contributors": {
          "basis": "disclosure_unit",
          "distinct": {
            "value": null,
            "availability": {"value": "not_available", "reason": "privacy_suppressed", "detail": "secondary"}
          },
          "dominated": false
        }
      }
    },
    {
      "check": "structure.label_incidence",
      "check_version": 1,
      "tier": "T0",
      "scope": {"first": "class", "second": "school"},
      "status": {
        "availability": {"value": "available"},
        "assessability": {"value": "adequate"},
        "finding": {"value": "consistent"},
        "threshold_proximity": {"value": "clear"},
        "validation": {"value": "descriptive"}
      },
      "message": {
        "id": "relation",
        "text": "In the design sample, the relation of 'class' and 'school' from the labels is: crossed."
      },
      "statistics": {
        "combinations": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "composite": {"kind": "boolean", "value": true},
        "declared": {"kind": "category", "value": "nested_within_parent"},
        "first_in_several": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "inner": {"kind": "names", "value": ["class"]},
        "inner_alone": {"kind": "boolean", "value": false},
        "inner_in_several": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "levels_first": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "levels_second": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        },
        "outer": {"kind": "names", "value": ["school"]},
        "relation": {"kind": "category", "value": "crossed"},
        "second_in_several": {
          "kind": "count",
          "value": null,
          "count_class": "non_person",
          "availability": {
            "value": "not_available",
            "reason": "privacy_suppressed",
            "detail": "secondary"
          }
        }
      },
      "support": {
        "rows": {"value": 960},
        "contributors": {
          "basis": "disclosure_unit",
          "distinct": {
            "value": null,
            "availability": {"value": "not_available", "reason": "privacy_suppressed", "detail": "secondary"}
          },
          "dominated": false
        }
      }
    }
  ]
}
```

The counts of levels of 'class' and 'school' are non-person counts, because both units are coarser than the disclosure unit 'pupil'. The duplicate counts of keys.duplicates are person counts of 0, below k = 10, so they are suppressed, those that are parts of a total with the detail 'secondary' (privacy.md, Within a finding), whereas the message that the decision chose quotes none of them. The table and the design sample have the same 960 rows and the same 480 pupils, so the size of the table and its contributors are suppressed wherever the document writes them, and 476 of the 480 pupils keep a row in the analysis sample, so the contributors of the design-sample finding are suppressed too, since the two counts would give back the 4 pupils whose outcome is missing in both rows (privacy.md, Across findings). outcome.constant_clusters shows the analysis sample, which holds the 6 schools, the 4 labels of 'class' and the 24 classes of the design sample, so the design sample loses its counts of their levels beside it, whatever their class, and the message of structure.label_incidence falls back to the relation. The 950 analysed rows are fewer than twice the 476 analysed pupils, so beside them the contributors of outcome.constant_clusters, the levels of the disclosure unit, would show that a pupil has one analysed row, and they are suppressed too (privacy.md, Across findings, rule 3). The canonical bytes of the document are 6,335 bytes long, and its results file hash is `sha256:2be42c9598e82bd70f5c3fecacbdc2123831131b674224c2c9e86388ed21af8b`, which the sidecar records:

```json
{
  "sidecar_version": "0.1.0",
  "results_hash": "sha256:2be42c9598e82bd70f5c3fecacbdc2123831131b674224c2c9e86388ed21af8b",
  "keys": [
    {
      "created": "2026-11-08T09:05:30Z",
      "key": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f",
      "key_id": "630dcd2966c43366"
    }
  ],
  "pseudonyms": []
}
```

A check that cannot run gives a finding such as this one, for keys.duplicates without a declared observation key:

```json
{
  "check": "keys.duplicates",
  "check_version": 1,
  "tier": "T0",
  "scope": {},
  "status": {
    "availability": {
      "value": "not_available",
      "reason": "declaration_missing",
      "detail": "/observation/key"
    }
  }
}
```

## Plan, version 0.1

A plan is the Stream B output of 02-decisions.md (Q3): the design-implied ceiling, identifiability verdicts, an outcome-free ladder of nested rungs with a protected set, a stopping rule from the menu, a terminal state and two hashes. It is a document in the hashable profile, so that a plan deposited with a third party can be read and hashed by any later release that supports its version. Version 0.1 fixes the parts and the hashes, and M3 the builder (The plan builder).

### Members

| Member | Content |
|---|---|
| `plan_version` | the version of the plan, 0.1.x |
| `created` | the UTC time at which the plan was frozen |
| `language` | the language of the package that wrote the plan |
| `versions` | the package, registry, schema and canonicaliser versions |
| `outcome_access` | the highest tier at which the outcome had been read when the plan was frozen |
| `for_preregistration` | false in every plan of version 0.1 |
| `rule_evidence` | 'simulated_conditions_only', exactly when the design has a stopping rule |
| `design` | the language-neutral section, which the design-plan hash covers |
| `design_plan_hash` | the design-plan hash |
| `ceiling` | the design-implied ceiling with its counts and verdict |
| `verdicts` | the identifiability verdict of each rung |
| `bindings` | the execution bindings, each with its hash |

`outcome_access` is T0 for a plan made outcome-blind, and T1 or T2 stamps the plan as planned after outcome inspection (02-decisions.md, Q3). Plans written by 0.x releases are not for preregistration until the plan schema and the canonicaliser carry versions that later releases can verify, so `for_preregistration` is false. `rule_evidence` states that the rule's operating characteristics are known only for the simulated conditions until study H1 has run, which the report repeats.

### The design section

`/design` holds exactly what the design-plan hash covers (conventions.md, Hashes): the declaration hash, the family and its link, the IR of every rung, the protected set, the stopping rule with its version and the terminal state. Every value in it must be computed identically in both languages, so that the design-plan hash matches across languages (03-execution-plan.md, M3). The ceiling, the verdicts and the bindings lie outside it, because 02-decisions.md (Q3) names exactly what the hash covers and the bindings depend on the engine.

- `declaration_hash` is the hash of the declaration the plan was built from, absent when there was none.
- `family` holds the `name` of the model's family, its `link` and its `source`. The name is the `family` argument of `design_plan()` when it is given, with the source 'argument'. Otherwise it is the family that a declared measurement of the response implies, as the family class does (registry.md, Family classes), with the source 'declaration': binomial for 'binary' and 'binomial', poisson for 'count' and cumulative for 'ordinal'. For any other measurement, an inferred one, a response without a declared measurement or a plan without a declaration, it is gaussian with the source 'default'. The link is the family's default: identity for gaussian, logit for binomial, beta and cumulative, log for poisson and negative_binomial, inverse for gamma and 1/mu^2 for inverse_gaussian. Two plans that differ only in their family, or in where it came from, therefore have different design-plan hashes.
- `ladder` is 'protected' when the declaration names at least one focal estimand that does not count as absent (declarations.md, estimands and inferred) and that counts for the model (registry.md, Terms), so that the protected set is defined. It is 'exploratory' otherwise, as when the declaration names no estimand, none of its estimands is focal or all of its focal estimands concern another outcome, which gives a warning, and the plan then has no protected set, no rule and no terminal state, so no rule is executed.
- `rungs` lists the rungs in order. Each holds the IR of the rung (ir.md), with the coding of every categorical predictor frozen as numeric contrast columns (ir.md, Coding argument), the centring frozen and the columns that the ceiling reads as its sample columns, so that every rung has the design sample of the ceiling and its centring constants (ir.md, Samples, and 01-design-review.md). A plan written before the data are seen stores the centring rule rather than a constant (conventions.md, Decimal strings and centring constants). Rung 0 is the ceiling restricted to identifiable terms and has no step. Every later rung has a `step`: its kind, the grouping factor and the random terms of the rung before that the step changes or removes.
- `protected` lists the protected components, each with its grouping factor, the variables of the term of the random part that it protects (an empty list for the random intercept) and the reason it is protected: replication_unit and randomisation_unit for random intercepts, focal_slope for the by-unit slope of a focal within-unit effect, focal_interaction_slope for the slope of the highest-order combination of within-unit factors in a focal interaction and cross_level_interaction_slope for the lower-level slope of a focal cross-level interaction.
- `rule` names the stopping rule, its version and the values it uses as decimal strings, such as `"alpha": "0.2"` for protected_lrt. Version 0.1 offers the rules of the first 0.x release: localised_backoff, the default, protected_lrt and no_reduction. Protected AIC and the unprotected back-off are not offered.
- `terminal` is the declared terminal state for when the protected rung fails: no_confirmatory_model in both languages, or cluster_robust_cr2, CR2 inference for nested designs through clubSandwich in R only, labelled engine-specific.

The kinds of step follow the order of reduction of 02-decisions.md (Q3). decorrelate replaces a correlated block of numeric slopes, among them the contrast columns of frozen factors, by separate uncorrelated terms, as '||' writes them (ir.md, Random terms). complex_intercepts replaces the unstructured block of a factor slope with three or more levels by (1 | g) + (1 | g:f), whose restriction to non-negative correlation the report states. drop_terms removes the variances of the terms listed.

### Ceiling, verdicts and counts

`ceiling` holds the IR of the design-implied ceiling, its identifiability verdict, the random terms left out of rung 0 as not identifiable and, for each grouping factor, its number of levels, its level-specific df budget and the number of informative groups behind each of its random terms.

A verdict is 'identified' or 'not_identified' from the exact test for Gaussian LMMs whose covariance parameters enter linearly. For GLMMs, only a necessary condition is tested, giving 'necessary_condition_met' or 'not_identified'. These are the values of the statistic verdict of identifiability.gram_rank. When that check is not available for the ceiling or a rung, as when Z has more columns than its parameter max_z_columns, the package builds no plan and reports the check's availability instead. `verdicts` holds one verdict for each rung, and since a rung that is not identified is removed from the ladder, none of them is 'not_identified'.

The hashable profile has no null, so a count in a plan is a non-negative integer, `{"below": k}` when the privacy filter suppressed a person count below k with the detail 'min_count', or `{"suppressed": detail}` when it suppressed the count with the detail 'min_count_rule', 'dominance' or 'secondary' ([privacy.md](privacy.md), Steps), whose value may be k or more. The levels and informative groups of a grouping factor are counts of its levels, classified as registry.md (Statistics and counts) classifies by_unit counts. A df budget is the statistic budget of identifiability.df_budget, which is never negative and takes the class of the levels of its factor, so that the filter suppresses it with them, and with the levels of a fixed factor that it gives back (privacy.md, Across findings, rule 6).

### Execution bindings

Each entry of `bindings` holds an execution binding and its hash. A binding records how one engine in one language runs the plan (02-decisions.md, Q3): the design-plan hash it refers to, the language, the engine and its version, the `function` of the engine that fits the plan's family, absent when the engine fits no model of the family, the `family_call`, the family argument of that function as R code, present when the function takes one, `priors` 'engine_defaults' for an engine that takes priors and is left with its default ones, the optimisers in order of use, the second serving as the restart for large q, or for a sampling engine its sampler, each with its settings by name, and one entry for each rung of the design. A rung's entry is available, with its encoding for the engine, such as an lme4 formula, or not_available with the reason not_expressible and the engine's name as detail. A rung is never skipped. The binding hash covers the binding, and with it the design-plan hash, so that it identifies one plan run by one engine.

### The plan builder

`design_plan()` builds a plan in both packages from the data, a formula, an optional declaration and the arguments of `audit()` for the family, coding, weights and sample columns, together with the stopping rule, the terminal state and the tier at which the outcome had been read. It never reads the outcome, so a plan made before the data are collected can use a response column of missing values. M3 fixes the following, and every step below is deterministic, so that both packages give the same design section.

The formula gives the fixed part and the grouping factors, and the left-hand sides of its random terms are ignored once the formula has been checked, together with the variables that they alone hold and the entries of the coding argument for these. Every categorical predictor is frozen with the contrast and reference level of the coding argument (ir.md, Coding argument), and every rung names the columns that the ceiling reads, other than the response and its trials, as sample columns. Each rung is built by the IR builder from a formula that repeats the fixed part and the offsets as the caller wrote them, cut from the formula between its summands, so that the variables of every term keep their order (ir.md, Order of terms and variables).

A frozen predictor keeps its contrast in every term, so a fixed part that needs its indicators would lose columns: `0 + cond` would fix the mean of the reference level at 0, and `group/cond` the effect of 'cond' at the reference level of 'group'. The builder refuses such a formula with E7320, for the first term in term order that contains a categorical predictor whose removal leaves a set of variables that is not a term of the fixed part, the empty set standing for the intercept, when the rules of ir.md (Contrasts or indicators) code that predictor by indicators there. A predictor that the caller froze has its contrast there already, so the plan keeps the columns that the caller asked for. A formula such as `0 + x + cond:x` passes, since its contrasts span the same columns.

When the sequential rule drops columns of X in the design sample (ir.md, Sequential rule for aliased columns), the engines fit every rung without them, and the builder gives a warning that names them. The order of the formula decides which columns the rule drops, so a focal term is judged apart from it: the rule is applied to the columns of the intercept and of every fixed term that does not hold all variables of the focal term, in their order, followed by those of the focal term. The builder reports E7322, after E7314 and E7316, for the first focal estimand that counts for the model and none of whose term's columns is then kept, since the other fixed effects determine it. The warning names the focal terms of which some columns are then dropped. The terms that hold all variables of the focal one are left out, so that an incomplete factorial does not refuse its main effects.

- Ceiling. For each grouping factor, in IR order, the ceiling has one correlated random term with the intercept and every fixed term, in term order, all of whose variables vary within the factor (Barr et al., 2013). A declared level decides whether a predictor varies within a factor: an assignment that does not count as absent and declares the predictor's level for a unit that the factor is, as the protected set below matches them, makes it vary for 'within_unit' and not for 'between_unit', since the declaration states what the data cannot (02-decisions.md, Q4) and assignment.constant_within_unit reports data that contradict it. Otherwise the predictor varies unless it is constant within the levels of the factor in the design sample with the parameter agreement of structure.within_between (registry.md, Terms), pooled over the levels with two rows or more.
- Rung 0. The random intercepts are added to an empty random part one at a time in IR order, and then the slopes of each factor whose intercept was kept, in term order, and each is kept when identifiability.gram_rank gives a verdict other than not_identified for the model with it. `/ceiling/excluded` lists the rest, a slope as the random term '0 + t | g' and an intercept with its slopes as the ceiling's random term, and E7317 is reported when no random intercept is kept and no protected component gives E7311 first. When the check is not available, the builder reports E7313 with the limit.
- Protected set. A grouping factor is a declared unit when its columns are the label columns of the unit (registry.md, Terms), or those together with the columns of the units it is nested in, as `(1 | school/class)` writes a class declared with id_scope 'global'. Such a factor has its random intercept protected, with the reason randomisation_unit when the unit is the unit of a randomised assignment and replication_unit otherwise. The declared observation unit has no random intercept when no two rows of the data belong to one member of it, so its randomised assignment then protects nothing, and any other randomisation unit that is not a grouping factor gives E7316. For each focal estimand that counts for the model (registry.md, Terms), in order, whose term must be a fixed term (E7314), and each grouping factor that is a declared unit, since Q3 protects by-unit slopes, the variables of the term that vary within the factor give a protected slope, which must be a fixed term (E7311): focal_slope for a term of one variable, focal_interaction_slope when every variable varies within the factor and cross_level_interaction_slope when some do not. A component equal to an earlier one is left out. Without any component the builder reports E7312, and a component that rung 0 lacks gives E7311, whose reason names the first category of its categorical variables without rows in the design sample, if there is one, or else the first combination of their levels without rows, or else the first grouping factor of rung 0, in IR order, without whose random effects the design would identify the component beside those kept.
- Ladder. Correlations are simplified before variances are removed, one grouping factor at a time in IR order. Each slope of one categorical variable of three or more levels becomes complex random intercepts, one step each, and then the block becomes uncorrelated in one step decorrelate when it has two columns or more. Variances are then dropped one step at a time: among the unprotected slopes and complex random intercepts, the one of most variables first, then by factor in IR order and from the last term back, and, once a factor has nothing else left, its unprotected random intercept, by factor. A step whose rung is not identified is skipped, and the next candidate is tried. The last rung is the protected rung. An exploratory ladder protects nothing and drops no random intercept.

Every IR in a plan holds a 'mean' centring as its rule and significant digits, as before the data are seen, because a plan is a public document and an unkeyed hash of the constant would let a reader confirm a mean over the design sample by search (inputs). The counts of `/ceiling/factors` are those that a shareable audit of the ceiling writes: levels and budget of identifiability.df_budget and informative_levels of identifiability.levels_vs_dimension. A count that the privacy filter suppresses with the detail 'min_count' is written as `{"below": k}`, and one that it suppresses with another detail, or with the whole finding, as `{"suppressed": detail}`, with 'min_count_rule' for a finding suppressed below the minimum count and 'secondary' for a detail that the schema does not list.

The rules of the menu have version 1. localised_backoff and no_reduction have no parameters, and protected_lrt has alpha '0.2'. The terminal state cluster_robust_cr2 needs nested grouping factors in rung 0 (E7309) and, in the builder, the family gaussian (E7321), since it rests on methods for linear mixed models (02-decisions.md, Q3). The Python package reports E7307 for it.

`audit()` takes a plan, validates it and refuses with E7310 a run whose declaration hash differs from `/design/declaration_hash`, whose IR, with each 'mean' centring as its rule, is not the IR of a rung or whose family is not the plan's. The run takes the coding of the ceiling, with the members that the caller's coding argument gives in place of its own other than `frozen`, a centring of the caller's replacing the plan's with its significant digits or value, and, without sample columns, the sample columns of the ceiling, so that the formula of a rung that `preregistration_text()` prints gives the IR of that rung, together with the weights that its line 'Weights:' names. `preregistration_text()` writes the same text in both packages for the same plan, writes for each binding the line name + ' ' + version + ' (' + language + ')', followed by ', ' + function when the binding has one, ' with the family ' + family_call when it has one and ', with the default priors of ' + name for `priors` 'engine_defaults', then ': ' + hash, states the family in the line 'Family: ' + name + ', with the link ' + link, followed by '.' for the source 'argument', ', which the declared measurement of the response implies.' for 'declaration' and ', the default when no family is given.' for 'default', after the line of the declaration hash, then, for a response with trials, the line 'Response: ' + q(response) + ' counts the events out of the trials in ' + q(trials) + ', which no formula below writes.' and, for one with an event level, the line 'Response: ' + q(event level) + ' is the modelled event of ' + q(response) + ', which no formula below writes.', then, when the IR of rung 0 has weights, the line 'Weights: each observation is weighted by ' + q(variable) + ', which no formula below writes.', and then, for each predictor of the IR of rung 0 whose coding is frozen or whose centring rule is not 'none', in the order of the predictors, the line 'Coding of ' + q(predictor) + ': ' + contrast + ' contrasts against the reference level ' + q(reference) + ', one numeric column for each other level in every formula below.' or the line 'Centring of ' + q(predictor) + ': at ' + centre + ', in every formula below.', where centre is the constant for the rule 'value' and 'its mean over the design sample, rounded to ' + digits + ' significant digits' for 'mean', and then, when the IR of rung 0 has sample columns, the line 'Sample: every rung leaves out the rows with a missing value in ' + join(q(column), …) + ', which rung 0 does not read.', so that two plans whose rungs hold different models have different texts, and states for each step complex_intercepts the factor whose slope it replaces, with its restriction to non-negative correlations between the levels. For a protected ladder of one rung, it says that the stopping rule has no other rung to select and names no sensitivity analyses.

The R package writes a binding for lme4 when lme4 is installed. Its `function` is the lme4 function that fits the family: lmer for gaussian, glmer for binomial, poisson, gamma and inverse_gaussian, with the `family_call` binomial(link = "logit"), poisson(link = "log"), Gamma(link = "inverse") or inverse.gaussian(link = "1/mu^2"), and glmer.nb for negative_binomial, which takes no family argument. lme4 fits neither beta nor cumulative, so for these the binding has no `function` and every rung is not_available with the reason not_expressible and the detail 'lme4'. A response with trials enters lme4 as events and failures, which it refuses for every family other than binomial, so every rung is then not_available with the same reason and detail, while the binding keeps the `function` of the family. Its optimisers are nloptwrap, the default of lmer, and Nelder_Mead, a derivative-free method of another kind, as the restart. For the Gaussian family, each has lme4's default settings written out by name, so that a later lme4 with other defaults runs the plan as it was bound: for nloptwrap the algorithm NLOPT_LN_BOBYQA, ftol_abs and xtol_abs '0.00000001' and maxeval 100000, for Nelder_Mead FtolAbs '0.00001', FtolRel '0.000000000000001', XtolRel '0.0000001' and maxfun 10000, and for both boundary_tol '0.00001' and restart_edge true, the arguments of lme4's optimizeLmer(). For the other families, whose plans no version runs before 1.1, the settings stay empty. The encoding of a rung is an lme4 formula over columns named as the IR names the columns of X and of each random term, which hold their values, with the grouping variables as they are. Its left-hand side is the response, written log(response) for the transform 'log', cbind(response, trials - response) for a response with trials and I(response == level) for a response with an event level, the level written as an R literal, and is absent for a formula without a response. The formula does not write the weights of a rung with weights, which lme4 takes as the argument `weights` of the function that the binding names. The R package also writes a binding for brms when brms is installed, after the binding for lme4. Its `function` is brm, and its `family_call` is the brms family of the plan's family with the plan's link: gaussian(link = "identity"), bernoulli(link = "logit") for binomial without trials and binomial(link = "logit") with trials, poisson(link = "log"), negbinomial(link = "log"), Beta(link = "logit"), Gamma(link = "inverse"), inverse.gaussian(link = "1/mu^2") or cumulative(link = "logit"). Its `priors` are 'engine_defaults': the plan records no priors, so the binding states that brms's default priors apply. Its one entry under `optimisers` is NUTS, the sampler of Stan, with empty settings for brms's defaults. The encoding of a rung is a brms formula, written as the lme4 encoding is, except that a response with trials is written response | trials(trials) and weights add the term weights(weights) after '|', joined to trials() by ' + ' when both are present. brms accepts only names that R's make.names() leaves unchanged, without two underscores in a row or an underscore at the end, and other than 'Intercept', which it uses itself, so the encoding renames every other name it writes, in the order of first appearance in the encoding: each character other than an ASCII letter, an ASCII digit, '.' or '_' becomes '.', each '_' followed by another '_' or at the end becomes '.', 'X' is prefixed when the result starts with neither an ASCII letter nor a '.' that is not followed by a digit, '.' is appended to a reserved word of R and to 'Intercept', and then '.1', '.2' and so on, the first that makes the name differ from every name of the encoding and every earlier new name. A name is kept as it is when brms accepts it. The binding records each renamed name in `names`, an object from the name of the IR to the name of the encoding, so that the columns are given to brm() under the new names, and has no `names` when nothing is renamed. brms can express every rung of a plan, with two exceptions, for which every rung is not_available with the reason not_expressible and the detail 'brms'. The weights of brms multiply the log-likelihood of a row, as w copies of the row do, so for the families gaussian, gamma and inverse_gaussian, whose dispersion the data estimate, they are not the precision weights of ir.md (Response, offsets and weights), and a plan with weights has no available rung. For the other families, the weights of glmer multiply the log-likelihood too. brms also refuses trials, and an event level, whose indicator is not a number, for every family other than binomial. The binding then keeps its `function` and `family_call` and has no `names`. brms keeps the fixed-effects columns that depend on others and gives them flat priors, where lme4 drops them, so the encoding leaves out the columns that the sequential rule drops from X in the design sample (ir.md, Sequential rule for aliased columns). The Python package writes a binding for statsmodels when statsmodels is installed, with the optimisers lbfgs and nm. MixedLM fits the gaussian family alone, so the binding's `function` is MixedLM for gaussian, and for any other family the binding has no `function` and every rung is not_available with the reason not_expressible and the detail 'statsmodels'. MixedLM can express a rung without weights, whose response has neither trials nor an event level, and with at most one random term of several columns, all of whose other random terms have grouping factors that include the variables of its grouping factor (02-decisions.md, Q1), and the encoding is the canonical JSON text of an object with the members engine, fixed, groups, offsets, re, response, use_sparse and vc, and response_transform 'log' for a response with the transform 'log'. fixed holds the columns of X other than those that the sequential rule drops in the design sample, since MixedLM stops at columns that depend on others. groups holds the grouping variables of the term of several columns, or none for one group of all rows, re its columns and vc each other random term with its grouping variables and its one column. Any other rung is not_available with the reason not_expressible and the detail 'statsmodels'.

### The description and the plots of a plan

`describe_plan()` states a plan in plain words for a reader with little or moderate statistical training, and `plot_plan()` draws its random effects. Both validate the plan as `preregistration_text()` does and then read the plan alone, never the data, so neither can read the outcome. Neither states anything about the study that the plan does not record: they name each variable as the formula does and each grouping by its grouping variables, never infer the kind of study, and mention an assignment or a focal estimand only as the declared reason for a protected component. Both packages write the same text for the same plan and compute the same cells for each plot.

The description uses these phrases.

- q(x) is x between single quotation marks. join(items) is one item as it is, two as 'a and b' and more as 'a, b and c', and orjoin(items) is the same with 'or' in place of 'and'. words(n) is 'one' to 'nine' for 1 to 9 and n in decimal digits from 10.
- count(n) is '1 group' or 'n groups' for an integer, 'fewer than k groups' for `{"below": k}` and 'a withheld number of groups' for `{"suppressed": detail}`.
- outcome() is 'the outcome' without a response, q(variable) for the transform 'identity' and 'the natural logarithm of ' + q(variable) for 'log'.
- term(t) is q(variable) for a term of one variable and 'the interaction of ' + join(q(variable), …) for a term of several, each variable followed by ' at level ' + q(label) when it carries a level. The variables stand in the order of the fixed term with the same set of variables, so that a later rung that writes 'freq:block' for the fixed term 'block:freq' names it as the fixed term does, and otherwise in the order in which the term writes them.
- group(f) is q(v1) for a grouping factor with one grouping variable and 'the combinations of ' + join(q(v1), …, q(vk)) for the grouping variables v1 … vk with k ≥ 2. The description never calls one grouping nested in another or crossed with it, which the plan does not record. It states only what follows from the grouping variables themselves.
- A component is a grouping factor with a term of one of its random terms, the intercept counting as the term '(Intercept)'. A complex factor is one whose last grouping variable is a predictor of the IR, as complex_intercepts gives, and its parent is the factor with its other grouping variables. A factor of rung 0 is a factor of the ceiling of which rung 0 has a component.
- A fixed term other than the intercept is constant within a grouping factor of the ceiling when the ceiling has no component of that factor with that term (Ceiling, under The plan builder).
- The scale of the family, scale(), is 'the log-odds of the event' for binomial, 'the logarithm of the expected count' for poisson and negative_binomial, 'the log-odds of the expected proportion' for beta, 'the reciprocal of the expected outcome' for gamma, 'the reciprocal of the square of the expected outcome' for inverse_gaussian and 'the log-odds of the outcome lying above each threshold' for cumulative. level() is 'the average level of ' + outcome() for gaussian and scale() otherwise.

The text is a sequence of blocks: the title, headings, paragraphs and lists. Each block is wrapped at spaces into lines of at most 72 code points, a word longer than that standing on a line of its own. An item of a list starts with '- ', and its continuation lines with two spaces. One empty line separates blocks, the items of one list form a single block, and every line, the last included, ends with a line feed. The blocks are, in order:

1. The title 'The plan in plain language'.
2. A paragraph: 'This description is written from the plan alone, and it says nothing about the study that the plan does not record.', then 'The plan sets out a sequence of models, called rungs, that share the fixed effects and differ only in their random effects. Rung 0 has the most random effects, and each later rung is a little simpler.', or 'The plan sets out one model, called rung 0.' with one rung, then 'The plan is marked as not for preregistration, as every plan written by a 0.x release of mixedcheck is.' when `for_preregistration` is false, and then, for the outcome access, 'The plan records that the outcome had not been read when the plan was made.' for T0, 'The plan records that the outcome had been read on its own or by group (tier T1) when the plan was made, so its choices may reflect the outcome.' for T1 and 'The plan records that the outcome had been related to the predictors (tier T2) when the plan was made, so its choices may reflect the outcome.' for T2.
3. The heading 'Fixed effects' and a paragraph. It opens with the sentences of the family: 'The model is a linear mixed-effects model of the Gaussian family, which treats the outcome as normally distributed around its prediction.' for gaussian; 'The model is a cumulative link mixed-effects model for an ordered outcome. With the logit link, its effects act on the log-odds of the outcome lying above each threshold between two adjacent categories, so a positive effect makes higher categories more likely.' for cumulative; and otherwise 'The model is a generalised linear mixed-effects model of the ' + label + ' family, which suits ' + use + '. With the ' + link + ' link, its effects act on ' + scale() + ', so a positive effect ' + direction + '.', where label is binomial, Poisson, negative binomial, beta, gamma or inverse Gaussian; use is 'an outcome of events out of a number of trials or of two categories' for binomial, 'a count' for poisson and negative_binomial, 'a proportion between 0 and 1' for beta and 'a positive continuous outcome' for gamma and inverse_gaussian; the binomial scale() is followed by ', the logarithm of the odds that it occurs'; and direction is 'makes the event more likely' for binomial, 'raises the expected count' for poisson and negative_binomial, 'raises the expected proportion' for beta and 'lowers the expected outcome' for gamma and inverse_gaussian. For the source 'declaration' it adds 'No family was given, so the plan takes it from the measurement that the declaration gives ' + q(response variable) + '.', and for 'default' it adds 'No family was given, so the plan uses the Gaussian family, the default.' It continues with 'The formula names no outcome.' without a response, and otherwise with 'The outcome is ' + outcome(), followed by ', a number of events out of the trials in ' + q(trials) when the response has trials or ', with ' + q(event level) + ' counted as the event' when it has an event level, and a full stop. For the fixed terms T other than the intercept, where effects() is 'the effect of ' + term(t) when T is one term of one column and 'the effects of ' + join(term(t), …) otherwise, it continues for cumulative with 'The model estimates a threshold between each pair of adjacent categories of the outcome and ' + effects() + '.', or '… and no other fixed effect.' without such terms, and otherwise with 'The model estimates an intercept and ' + effects() + '.', 'The model has no intercept and estimates ' + effects() + '.', 'The model estimates an intercept and no other fixed effect.' or 'The model has no fixed effects.' For each predictor of the IR of rung 0 whose coding is frozen, in the order in which the predictors first appear in the fixed terms, with any predictor that appears in none after them in the order of the IR, it adds 'The categorical predictor ' + q(predictor) + ', with the levels ' + join(q(level), …) + ', enters the model as ' followed by a phrase of its n + 1 levels and its contrast. With an intercept, the phrase is 'one column that compares ' + q(other level) + ' with its reference level ' + q(reference) + ', by ' + name + ' coding.' for two levels and words(n) + ' columns that compare each of its other levels with its reference level ' + q(reference) + ', by ' + name + ' coding.' for more, for the contrasts 'treatment' and 'simple', and 'one column that compares ' + q(other level) + ' with the average of its two levels, by sum (effect) coding, the reference level ' + q(reference) + ' taking -1.' for two levels and words(n) + ' columns that compare each of its levels other than ' + q(reference) + ' with the average of all its levels, by sum (effect) coding, the reference level taking -1 in every column.' for more, for 'sum', where name is 'treatment (dummy)' or 'simple'. Without an intercept, the phrase is 'one column' or words(n) + ' columns', followed by ' of ' + name + ' coding with the reference level ' + q(reference) + '.', with name 'treatment (dummy)', 'sum (effect)' or 'simple'. For each predictor whose centring rule is not 'none', in the same order, it adds 'The numeric predictor ' + q(predictor) + ' is centred at ' + centre + ', so that 0 stands for that value.', with the centre of the line 'Centring of' of `preregistration_text()`. Offsets add 'It also adds ' + join(…) + ' to its prediction as an offset, with a coefficient fixed at 1.' for gaussian, or ' to ' + scale() + ' as an offset, …' for the other families, and '… as offsets, each with a coefficient fixed at 1.' for two or more, each offset written q(variable) or 'the natural logarithm of ' + q(variable), the offsets with the transform 'identity' before those with 'log', each in IR order. Weights add 'Each observation is weighted by ' + q(variable) + '.' When the IR of rung 0 has sample columns, it ends with 'Every model of the plan leaves out the observations with a missing value in ' + join(q(column), …) + ', which rung 0 does not use.'
4. The heading 'Groups' and a paragraph: 'The observations are grouped by ' + join(…) + '.', over the factors of the ceiling in IR order, each written group(f) + ' (' + count(levels) + ')', or group(f) + ' (' + q(v1 + ':' + … + ':' + vk) + ', ' + count(levels) + ')' for a factor of two or more grouping variables. Then, for each factor f of the ceiling with two or more grouping variables and the set C, in IR order, of the other factors of the ceiling whose grouping variables are all among those of f, when C is not empty, 'Each combination of ' + join(q(v), …) + ' belongs to ' + join(…) + '.', over the factors g of C, each written 'one group of ' + q(v) for one grouping variable and 'one combination of ' + join(q(v), …) for several. Then 'The privacy filter withholds the numbers of groups marked as withheld.' when a count is written `{"suppressed": detail}`, a count `{"below": k}` adding no sentence, 'Observations in the same group may be more alike than observations in different groups, and random effects can allow for this.', and, unless the model has no fixed effects, the thresholds of a cumulative model counting as fixed effects, 'The fixed effects describe a typical group, one whose random effects are all zero.', followed for a family other than gaussian by ' For this family, the effects in a typical group can differ from the average effects over all groups.' Then, for each factor f of rung 0 in IR order whose df budget is an integer D, a paragraph: 'For ' + group(f) + ', ' + D + ' degrees of freedom remain between the groups: the number of groups less one for each independent combination of the fixed-effects columns' + ', the intercept included,' when the IR has an intercept, or ', the thresholds counted as one,' for the cumulative family, + ' that does not vary within them.', with '1 degree of freedom remains' for D = 1. It continues, for the single-variable fixed terms T that are constant within f and within none of the smaller factors, those of the ceiling whose grouping variables are a proper subset of those of f. When rung 0 holds any of these smaller factors, S, those terms vary within the groups of S, and the paragraph continues with ' The effect of ' + term(t) + ', which does not vary within these groups but varies within those of ' + join(group(s), …) + ', has fewer degrees of freedom than these.' for one term, or ' The effects of ' + join(term(t), …) + ', which do not vary within these groups but vary within those of ' + join(group(s), …) + ', have fewer degrees of freedom than these.' for several. Otherwise it continues with ' The effect of a predictor that does not vary within these groups, such as ' + term(t) + ', can be estimated only from the differences between the groups, so these degrees of freedom limit its precision.' for one term, or ' The effects of predictors that do not vary within these groups, such as ' + join(term(t), …) + ', can be estimated only from the differences between the groups, so these degrees of freedom limit their precision.' for several. After either sentence, let H be the other factors of rung 0, in IR order, whose level count is not known to be at least that of f, so that the groups of f may lie within theirs. When H is not empty, the paragraph then ends with ' If these groups lie within those of ' + orjoin(group(h), …) + ', it has fewer degrees of freedom than these.' for one term, or '…, they have fewer degrees of freedom than these.' for several.
5. The heading 'Random effects of rung 0' and a paragraph: 'The plan starts from the most complex random effects that the design implies: for each grouping, a random intercept and a random slope of each fixed effect whose variables all vary within its groups. A random intercept lets ' + level() + ' differ between the groups, and a random slope lets the effect of a predictor differ between them.', then, when a random term of rung 0 has two or more columns, ' Where a grouping has several random effects, the model also estimates the correlations between them, that is, whether groups that differ in one tend to differ in the others.', and then ' Rung 0 keeps those that the design holds enough information to estimate:' when the verdict of rung 0 is 'identified', or ' For this family, the check of the design can show that it holds too little information to estimate a random effect, but not that it holds enough, so rung 0 keeps those that the check does not rule out:' otherwise. Then a list with one item for each grouping factor of rung 0 in IR order: 'For ' + group(f) + ': ' followed by join of 'a random intercept' when it has one and 'a random slope of ' + term(t) for one slope or 'random slopes of ' + join(term(t), …) for several, then, when the widest random term of the factor in rung 0 has two columns, ', and the correlation between them', or ', and the correlations between them' when it has more, and a full stop. A paragraph follows when any of its sentences applies:
   - When rung 0 lacks components of the ceiling: 'Rung 0 leaves out ' + join(items) + ', because this design cannot determine every parameter of rung 0 with it added.', with 'any of them' for two or more items, where the item of a factor whose intercept rung 0 lacks is 'any random effect for ' + group(f), and the other factors give 'the random slope of ' + term(t) + ' for ' + group(f) for each slope that rung 0 lacks.
   - For each set of single-variable fixed terms that are constant within the same factors G of the ceiling, leaving out the factors whose intercept rung 0 lacks, in the order of their first term: 'There is no random slope of ' + term(t) + ' ' + orjoin('for ' + group(g), …) + ', because the plan treats ' + term(t) + ' as constant within these groups, so the data cannot show whether its effect differs between them.', or for several terms 'There are no random slopes of ' + join(…) + ' ' + orjoin(…) + ', because the plan treats them as constant within these groups, so the data cannot show whether their effects differ between them.'
   - For each set of fixed terms of two or more variables that are constant within the same factors G, with the same factors left out: 'There is no random slope of ' + term(t) + ' ' + orjoin(…) + ', because the plan gives a random slope only to a term whose variables all vary within the groups.', or 'There are no random slopes of ' + join(…) + ' ' + orjoin(…) + ', …' for several.
6. The heading 'Simpler models'. With one rung, the paragraph 'The plan has no simpler model than rung 0.' Otherwise the paragraph 'Each later rung is a simpler model that makes one change to the rung before it, in an order that the plan fixes before any model is fitted:' and a list with one item for each later rung k: 'Rung ' + k + ': ' followed by 'the model no longer estimates the correlations between the random effects for ' + group(f) + ', and treats them as unrelated.' for decorrelate; 'the random slope of ' + q(v) + ' for ' + group(f) + ' takes a simpler form, a random intercept for each level of ' + q(v) + ' within each group. The effect of ' + q(v) + ' can still differ between the groups, but a group that lies above the average at one level of ' + q(v) + ' can no longer tend to lie below it at another.' for complex_intercepts, where v is the last grouping variable of the complex factor that the rung adds and f its parent; and join(…) + ' is removed.' for one item other than the intercepts of a complex factor, or ' are removed.' otherwise, for drop_terms, over the components of rung k − 1 that rung k lacks, each 'the random intercepts for the levels of ' + q(v) + ' within the groups of ' + group(parent) for the intercept of a complex factor, 'the random intercept for ' + group(f) for another intercept and 'the random slope of ' + term(t) + ' for ' + group(f) for a slope. Then:
   - For a protected ladder, the paragraph 'Rung ' + K + ', the simplest model that the plan allows, is the protected rung.', followed by ' A focal estimand is a quantity that the study sets out to estimate.' when a protected component has a focal reason, and ' No rung removes these random effects:', or ' No rung removes this random effect:' for one, and a list with one item for each protected component in order: 'The random intercept for ' + group(f) + ', because the declaration names these groups as the units of a randomised assignment.' for randomisation_unit or '…, because the declaration names these groups as one of the study's units.' for replication_unit; 'The random slope of ' + term(t) + ' for ' + group(f) + ', because the declaration names a focal estimand for ' + term(t) + ', and ' + term(t) + ' varies within these groups.' for focal_slope; '…, because the declaration names a focal estimand for this interaction, and all of its variables vary within these groups.' for focal_interaction_slope; and '…, because the declaration names as a focal estimand an interaction of ' + term(t) + ' with one or more variables that do not vary within these groups.' for cross_level_interaction_slope, where t is the term of the component's variables. In a slope's item, when a rung k replaces the slope by a complex factor whose last grouping variable is v, ', which rung ' + k + ' and the later rungs hold as random intercepts for the levels of ' + q(v) + ' within each group' follows group(f). Then the paragraph 'A rule fixed in advance, ' + q(rule) + ' (version ' + version + '), chooses the rung for the confirmatory analysis.', with ' with ' + join(name + ' ' + value, …) after the version when the rule has parameters, followed by the sentence of the rule: ' It starts at rung 0 and moves to the next rung when a fit does not converge. When a fit finds no variation between the groups in random effects that the plan does not protect, it moves to the next rung that removes them, and otherwise it keeps the rung.' for localised_backoff, ' It starts at rung 0 and moves to the next rung for as long as the likelihood-ratio test of a rung against the next is not significant at the level alpha.' for protected_lrt and ' It keeps rung 0.' for no_reduction; then ' It never moves past the protected rung.' unless the rule is no_reduction, ' How well the rule works is known only from simulations until its validation study has run.', and ' If even the protected rung cannot be estimated, no confirmatory model is reported.' or ' If even the protected rung cannot be estimated, the analysis instead uses cluster-robust standard errors with the small-sample correction called CR2, clustered on ' + q(c) + ', which allow for observations in the same group being alike, and which the R package clubSandwich computes.' With one rung, the paragraph is instead 'The confirmatory analysis uses rung 0.' followed by ' If it cannot be estimated, no confirmatory model is reported.' or the CR2 sentence with 'If it cannot be estimated' in place of 'If even the protected rung cannot be estimated'.
   - For an exploratory ladder, the paragraph 'The plan was built without a declaration, so no random effect is protected and no rule chooses between the rungs.', or 'The declaration names no focal estimand for this model, so …' when the plan has a declaration hash, followed by ' The rungs are simpler models to compare, and every rung keeps the random intercept of each grouping of rung 0.' With one rung, the paragraph ends at '…, so no random effect is protected.'
7. The heading 'Engines' and a paragraph. Without bindings: 'The plan records no engine, so it does not say which software can express each rung.' Otherwise it opens with 'An engine is the software that fits the models, and it can express a rung when it can fit that model as the plan writes it.', and continues for each binding in order with the sentence name + ' ' + version + ' (' + language + ') can express every rung.', '… can express ' + rungs(A) + ', but not ' + rungs(B) + '.' or '… cannot express any rung.', where rungs() is 'rung n' or 'rungs ' + join(n, …), or, for a binding without `function`, name + ' ' + version + ' (' + language + ') has no function for the ' + label + ' family, so it cannot express any rung.', with the label of block 3 ('Gaussian' for gaussian and 'cumulative' for cumulative); and, for a binding with `priors` 'engine_defaults', the sentence name + ' fits models by Bayesian estimation, which needs prior distributions for the parameters. The plan records none, so ' + name + ' would use its default priors.' The paragraph ends with 'Whether the data can estimate a model is known only when it is fitted.'
8. A paragraph: 'This description belongs to the plan with the design-plan hash ' + design_plan_hash + ', whose formal text, written by preregistration_text(), gives the formula of every rung.'

`plot_plan()` draws one of two plots, chosen by `which`, and computes its cells first. For 'random_effects', the default, there is one cell for each factor of the ceiling in IR order and each row, '(Intercept)' and then every fixed term other than the intercept in term order, and its state is 'rung_0' when rung 0 has the component, 'excluded' when the ceiling has it and rung 0 does not, and otherwise 'constant' for a term of one variable and 'not_all_vary' for a term of several. For 'ladder', there is one cell for each rung and each component of any rung, the components ordered by factor, those of the ceiling in IR order with each complex factor after its parent, and within a factor by term, the intercept first and the others in the order in which they first appear. Two components are the same when they have the same factor and their terms the same set of variables, each with its level, whatever the order in which the terms write them, and a component's term is named as the fixed term with that set is named. Its state is 'correlated' when the rung holds the component in a random term with two or more terms, 'uncorrelated' when it holds it in a random term with one, and 'absent' otherwise. Each binding adds, for each rung, whether the rung is available. A cell that is not absent is protected when a protected component has its factor and the set of variables of its term, or, for the intercept of a complex factor, has its parent and its last grouping variable. Each factor is labelled with its grouping variables joined by ':', without backquotes, and its number of groups in short form, n + ' groups' ('1 group'), 'fewer than ' + k + ' groups' or 'groups withheld', between brackets, and the text of a plot is ASCII, each character outside ASCII written as <U+XXXX>. The R package draws with the base graphics and returns the cells invisibly as a data frame. The Python package draws with matplotlib, which the extra 'plot' installs, and returns the figure. The drawing follows the rules for figures of 02-decisions.md (Q5), so that no state is told by colour alone. Each cell is a rectangle separated from its neighbours by a white gap and labelled in words: 'in rung 0' on blue #0072B2 in white text and 'excluded' on vermillion #D55E00 in black text, so that both reach a contrast of 4.5:1, and 'constant' and 'not all vary' in black on white with a grey outline, for 'random_effects'; 'correlated' on blue #0072B2 in white text, 'uncorrelated' on bluish green #009E73 in black text and no label on white with a grey outline for 'absent', for 'ladder', whose availability cells read 'yes' or 'no' in black on white with a grey outline. Protected cells are framed in a thick black line. A legend explains the fills. Its key for a protected cell is a blue box with the thick frame. Since only their words tell white cells apart, the keys for the states 'constant' and 'not_all_vary' are white boxes that read 'constant' and 'not all vary', and the key for the availability cells is a white box that reads 'yes'.

### Executing a plan in R

The R package runs every step of the stopping rule for a protected plan whose design section records the Gaussian family and which has a binding for lme4 (02-decisions.md, Q3). A plan of another family, or whose response has trials, which lmer does not fit, is refused. The walk is internal to the package until M5 executes plans through a public interface, and it writes no document. The IR of each rung is built again from the data with the coding and sample columns of the plan and must be the IR of the rung (E7310). Each rung is fitted by lme4 over the analysis sample from the binding's encoding of the rung, which the IR built again must give, with every column renamed, the levels of each grouping variable given by their positions in the order of Z (ir.md, Z), a response with an event level given as the indicator of the event, and every column of a random term divided by its largest absolute value in the analysis sample, which leaves the REML criterion unchanged at the corresponding covariance parameters and makes the parameters that the optimisers see independent of the units of the predictors. lme4's checks of the numbers of observations and levels are turned off, since the plan has established that every rung is identified, and its own convergence checks are not computed, since the rule never reads engine flags.

The triage of a rung reads lme4's REML deviance function of the rung, so that the reported objective is the suite's evaluation and the statuses objective_offset_registered and contract_mismatch do not arise until the reference evaluator of M5. Its settings are provisional until study V3 settles them (02-decisions.md, Q9), after which they move to the registry with its next MINOR version.

1. The first optimiser of the binding fits the rung from lme4's start. When the deviance function cannot be built, or the optimiser fails or returns a point whose objective is not finite, no objective of a fit can be evaluated, and the rung is objective_unavailable and has not converged.
2. The probe evaluates the objective at forward differences of step 1e-4 on the scale of the covariance parameters θ, which never cross the lower bounds, for a fit of at most 9 covariance parameters, as lme4 2.1-0 skips its own derivative-based convergence checks from a threshold of 10 (check.conv.nparmax of lmerControl()). A parameter within one step of its lower bound is at the bound. The Newton step is taken over the other parameters and those at a bound whose forward derivative is negative, projected on the bounds and halved up to five times until it lowers the objective. The fit is certified when every value is finite, those of the Newton steps included, and the Hessian of the parameters of the step is positive definite. An evaluation that fails counts as a value that is not finite. A fit of more parameters is not certified.
3. When the fit is not certified, the second optimiser of the binding restarts from the fit's θ.
4. The best objective found is the lowest of the fit, every point of the probe and the restart, and the gap is the fit's objective minus it. The tolerance of an objective f is max(1e-4, 1e-9 |f|), the absolute tolerance that the H0 benchmark fixed together with the relative tolerance of its comparison. A certified fit is at_optimum when the gap is within the tolerance, near_optimum when it is within 1e-2, the bound of the benchmark's class 'near', and not_converged otherwise. A fit that is not certified is not_certified.
5. A fit has converged when it is at_optimum or near_optimum, or when it is not_certified and the restart reached the fit's objective within the tolerance.
6. For a converged fit, at the point of the best objective found, the relative covariance ΛΛ' of each block of random effects, in the divided columns, has its null space spanned by the eigenvectors whose eigenvalues are at or below 1e-8, the square of 1e-4, the standard deviation relative to the residual one at which lme4's isSingular() compares θ. A component of the block, the columns of one term of a random term with its grouping factor, is loaded when its columns hold more than 0.01 of the null space, the sum of the diagonal elements of its projector over them. The direction involves protected terms when a loaded component is protected, or is the random intercept of g:f that replaced a protected slope of f by g (E7306).

The rules read only these statuses and directions and use the best objective found, and every rung visited is logged with both objectives and the walk with the versions of lme4 that bound the plan and that ran it.

- localised_backoff starts at rung 0. A rung that has not converged gives way to the next. A converged rung is selected unless some block has a null space that involves no protected term. The walk then moves to the first later rung whose step is drop_terms and removes a component loaded in such a block, carried through any step complex_intercepts between them, and a rung without such a later rung is selected with its directions named.
- protected_lrt starts at rung 0 and compares each converged rung with the next converged rung by the likelihood-ratio statistic of their REML criteria, against a χ² distribution with as many degrees of freedom as covariance parameters differ, and selects the earlier rung when p < alpha. Rungs that have not converged are passed over, and the last converged rung is selected when every test gives p ≥ alpha.
- no_reduction selects rung 0 when it has converged.

When no rung is selected, the walk ends in the plan's terminal state, whose inference M5 runs.

### Validation

The validator of a plan works in four stages: reading in the hashable profile, the version at `/plan_version`, the structure against plan.schema.json and the rules in code below. The structure of each IR, of the ceiling and of every rung, is checked against ir.schema.json as part of the plan's, and the rules in code include the rule of ir.md (Validation) for each IR, reported as E6101 at its JSON Pointer in the plan, the deepest member that differs. The issues of the rules in code are sorted and capped as errors.md (Reporting rules) describes, and the corpus fixtures/conformance/plans/ tests them.

| Code | Rule | Location |
|---|---|---|
| E1321 | `/design_plan_hash` is the SHA-256 of the canonical bytes of `/design`, and each `/bindings/i/hash` that of `/bindings/i/binding`. | `/design_plan_hash`, `/bindings/i/hash` |
| E7301 | A binding has as many rungs as the design. | `/bindings/i/binding/rungs` |
| E7302 | A binding's design-plan hash equals `/design_plan_hash`. | `/bindings/i/binding/design_plan_hash` |
| E7303 | There are as many verdicts as rungs. | `/verdicts` |
| E7304 | No verdict of a rung is 'not_identified'. | `/verdicts/i` |
| E7305 | No protected component has the grouping factor and set of variables of an earlier one. | `/design/protected/i` |
| E7306 | Every protected component appears in every rung: a random term of its grouping factor has a term whose set of variables equals the component's, the intercept for an empty list, or, for a component with one categorical variable f after a step complex_intercepts on it, the rung has the random intercept of the grouping factor of the component's factor joined with f, which replaces the component. | `/design/protected/i`, once for each rung that lacks it, numbered from 0 |
| E7307 | The package accepts the terminal state in a plan. The Python package does not accept cluster_robust_cr2. | `/design/terminal/state` |
| E7309 | The terminal state cluster_robust_cr2 has nested grouping factors, so that CR2 inference can cluster on one of them: one grouping factor of rung 0 whose columns every other grouping factor of rung 0 includes, as `(1 \| school/class)` gives. | `/design/terminal/state` |
| E7308 | No grouping factor of the ceiling repeats an earlier one. | `/ceiling/factors/i/factor` |
| E7318 | The grouping factors of `/ceiling/factors` are those of the random terms of `/ceiling/ir`, each once, in IR order. | `/ceiling/factors` |
| E7319 | A family with the source 'declaration' belongs to a design whose rung 0 has a response. | `/design/family/source` |

### Example

The plan below is abbreviated: each IR and the settings of each optimiser are shown as `{…}`, and the hashes as `sha256:…`. It belongs to a crossed design of 48 subjects with a focal within-subject factor 'cond' and a nuisance covariate 'freq_c'.

```text
{
  "plan_version": "0.1.0",
  "created": "2026-11-08T09:00:00Z",
  "language": "R",
  "versions": {"package": "0.1.0", "registry": "0.1.0", "schemas": "0.1.0", "canonicaliser": "0.1.0"},
  "outcome_access": "T0",
  "for_preregistration": false,
  "rule_evidence": "simulated_conditions_only",
  "design": {
    "declaration_hash": "sha256:…",
    "family": {"name": "gaussian", "link": "identity", "source": "default"},
    "ladder": "protected",
    "rungs": [
      {"ir": {…}},
      {"ir": {…}, "step": {"kind": "decorrelate", "factor": "subject", "terms": ["1 + cond + freq_c | subject"]}},
      {"ir": {…}, "step": {"kind": "drop_terms", "factor": "subject", "terms": ["0 + freq_c | subject"]}}
    ],
    "protected": [
      {"factor": "subject", "variables": [], "reason": "replication_unit"},
      {"factor": "subject", "variables": ["cond"], "reason": "focal_slope"}
    ],
    "rule": {"id": "localised_backoff", "version": 1, "parameters": {}},
    "terminal": {"state": "no_confirmatory_model"}
  },
  "design_plan_hash": "sha256:…",
  "ceiling": {
    "ir": {…},
    "verdict": {"value": "identified"},
    "factors": [
      {
        "factor": "subject",
        "levels": 48,
        "df_budget": 47,
        "terms": [{"term": "1 + cond + freq_c | subject", "informative_groups": 48}]
      }
    ]
  },
  "verdicts": [{"value": "identified"}, {"value": "identified"}, {"value": "identified"}],
  "bindings": [
    {
      "binding": {
        "design_plan_hash": "sha256:…",
        "language": "R",
        "engine": {"name": "lme4", "version": "2.1-0"},
        "function": "lmer",
        "optimisers": [{"name": "nloptwrap", "settings": {…}}, {"name": "Nelder_Mead", "settings": {…}}],
        "rungs": [
          {"availability": {"value": "available"}, "encoding": "`y` ~ 1 + `cond[B]` + `freq_c` + (1 + `cond[B]` + `freq_c` | `subject`)"},
          {"availability": {"value": "available"}, "encoding": "`y` ~ 1 + `cond[B]` + `freq_c` + (1 | `subject`) + (0 + `cond[B]` | `subject`) + (0 + `freq_c` | `subject`)"},
          {"availability": {"value": "available"}, "encoding": "`y` ~ 1 + `cond[B]` + `freq_c` + (1 | `subject`) + (0 + `cond[B]` | `subject`)"}
        ]
      },
      "hash": "sha256:…"
    }
  ]
}
```

The names of random terms are those of the IR (ir.md, Names). Every IR codes 'cond', a factor with two levels, with simple contrasts and its coding frozen, so that its slope is one numeric column of ±0.5 and the decorrelate step splits it from the intercept as `(1 + cond + freq_c || subject)` does. Rung 1 holds '1 | subject', '0 + cond | subject' and '0 + freq_c | subject', and each rung holds the protected intercept and slope of 'subject' as terms of its random terms.

## Bring-your-own estimates, contract version 0.1

The fitted-model contract is the set of fields that every adapter supplies to Stream A (02-decisions.md, Q1). A bring-your-own estimates file writes the contract as a data-profile document, so that estimates from any engine can be diagnosed. The file holds the observation keys of the analysis sample, which identify rows of person-level data, so it is an internal input: the packages read it and never copy it into shareable output. Version 0.1 holds the required fields of Q1 for Gaussian LMMs, the models that Stream A diagnoses in 1.0. M5, which builds the adapters, refines it.

### Members

| Field of Q1 | Member |
|---|---|
| engine, engine version, adapter version and contract version | `engine` and `adapter`, each with a name and a version, and `contract_version` |
| the IR hash and the analysis-sample observation keys | `ir_hash` and `analysis_sample` |
| the map from engine coefficients to canonical IR columns, with aliasing flags | `coefficients` |
| the criterion and whether the reported likelihood is exact | `criterion` |
| the semantics of the weights | `weights` |
| the fixed effects | `coefficients`, the `estimate` of each column that is not aliased |
| the absolute covariance matrix of each random-effects block, with its packing order | `random_effects` |
| the residual variance or dispersion | `residual` |
| the reported objective, with its constant convention | `objective` |
| the covariance matrix of the fixed effects, with a method label | `fixed_effects_covariance` |
| the raw convergence output | `convergence` |
| the flags of the optional capabilities | `capabilities` |

- `analysis_sample.columns` lists the columns of the declared observation key, in declared order, and each item of `analysis_sample.keys` holds the values of those columns, strings or integers, for one row the engine used. Rows are identified by these values, never by position, because R and Python index rows differently (02-decisions.md, cross-cutting conventions).
- `coefficients` has one entry for each column of the fixed part of the IR, in the IR's column order: the IR column, the engine's name for its coefficient, which is absent when the engine reports none, whether the engine treated the column as aliased and, for a column that is not aliased, the estimate. The map is built by matching design columns numerically, never by parsing names (02-decisions.md, Q1).
- `criterion.name` is reml, ml, laplace, agq with its number of `nodes`, nagq0, variational_bayes or map, and `exact_likelihood` states whether the reported likelihood is exact rather than approximated.
- `weights` is none for a model without weights, or precision, frequency or log_likelihood_multiplier.
- `residual` holds the residual variance of a Gaussian model. The dispersion of other families follows with GLMMs in 1.1 (02-decisions.md, Q2).
- `objective` holds the reported value, its scale, minus_two_log_likelihood or log_likelihood, and whether it includes every normalising constant. A value without some constants, such as lme4's AGQ log-likelihood before 2.1-0, is marked 'omitted' and matched through the offsets that the registry records for the engine and version.
- `fixed_effects_covariance.method` is conditional_on_theta, joint_observed_hessian, finite_difference_hessian, expected_information or posterior, because standard-error conventions differ by up to 2.4% between engines (02-decisions.md, Q1).
- `convergence` holds the optimiser, the engine's messages in order and any other values by name, as the engine gave them. The suite computes its own optimisation status and never takes it from these values.
- `capabilities` flags X, Z, labelled predicted random effects, an objective function, refit, simulate and df. A file cannot carry a function, so objective_function, refit and simulate are false in every version. Contract 0.1 has no members that carry X, Z, predicted random effects or df, so they are false too until a later version adds them. A missing capability makes the checks that need it not_available with the reason capability_missing.

### Packing of covariance matrices

A symmetric matrix of q columns, in the order that `columns` gives, is listed in one of three packing orders. full_row_major lists all q × q values row by row. lower_column_major lists the q(q + 1)/2 values on and below the diagonal column by column, which is the half-vectorisation vech and the order in which R's `x[lower.tri(x, diag = TRUE)]` returns them. lower_row_major lists the same values row by row. Reading glmm's covariance in the wrong order shifted the REML criterion by 2.3 units, yet still gave a positive-definite matrix (02-decisions.md, Q1), so the order is always stated.

### Validation

The validator of an estimates file works in four stages: reading in the data profile, the version at `/contract_version`, the structure against estimates.schema.json and the rules in code below. Checks against the IR whose hash the file records, such as whether every column of the fixed part has an entry, belong to the adapter of M5.

| Code | Rule | Location |
|---|---|---|
| E7601 | No coefficient has the column of an earlier coefficient. | `/coefficients/i/column` |
| E7602 | No coefficient has the engine name of an earlier coefficient. | `/coefficients/i/engine_name` |
| E7603 | A matrix has q × q values packed in full and q(q + 1)/2 values packed as a lower triangle, for its q columns. | `/random_effects/i/covariance`, `/fixed_effects_covariance/values` |
| E7604 | A matrix packed in full, with the right number of values, has equal values at (r, c) and (c, r). | as for E7603 |
| E7605 | The columns of the fixed-effects covariance are the columns of the coefficients that are not aliased, in the same order. | `/fixed_effects_covariance/columns` |
| E7606 | Every key of the analysis sample has as many values as the observation key has columns. | `/analysis_sample/keys/i` |
| E7607 | No column belongs to two blocks of the same grouping factor. | `/random_effects/i/columns/j` of the later block |

### Example

This file reports a Gaussian model with a random intercept and slope by subject, fitted by REML. The values are illustrative, and the analysis sample is shortened to two rows.

```json
{
  "contract_version": "0.1.0",
  "engine": {"name": "glmm", "version": "0.8.0"},
  "adapter": {"name": "my_export", "version": "1.0"},
  "ir_hash": "sha256:08c85bd37cdd0ffce8c39ecd7c7f0ff94e6f45af2aa986673b0c9f1a8a2fffea",
  "analysis_sample": {"columns": ["Subject", "Days"], "keys": [["308", 0], ["308", 1]]},
  "coefficients": [
    {"column": "(Intercept)", "engine_name": "Intercept", "aliased": false, "estimate": 251.4},
    {"column": "Days", "engine_name": "Days", "aliased": false, "estimate": 10.47}
  ],
  "criterion": {"name": "reml", "exact_likelihood": true},
  "weights": "none",
  "random_effects": [
    {
      "factor": "Subject",
      "columns": ["(Intercept)", "Days"],
      "packing": "lower_column_major",
      "covariance": [612.1, 9.6, 35.07]
    }
  ],
  "residual": {"parameterisation": "residual_variance", "value": 654.9},
  "objective": {"value": 1743.6, "scale": "minus_two_log_likelihood", "constants": "included"},
  "fixed_effects_covariance": {
    "method": "conditional_on_theta",
    "columns": ["(Intercept)", "Days"],
    "packing": "lower_column_major",
    "values": [46.57, -1.46, 2.39]
  },
  "convergence": {"optimiser": "lbfgs", "messages": ["converged"], "values": {"iterations": 21}},
  "capabilities": {
    "x": false,
    "z": false,
    "predicted_random_effects": false,
    "objective_function": false,
    "refit": false,
    "simulate": false,
    "df": false
  }
}
```

## Left to later milestones

- M5 adds the execution of a plan through a public interface, with the results of the walk in the results document, the inference of the terminal states and the reference evaluator, which brings the statuses objective_offset_registered and contract_mismatch.
- M4 adds the figures and their aggregated tables to the results document, with the support of each bin, and extends the privacy filter ([privacy.md](privacy.md)) to them, with rounding and the secondary suppression of tables.
- M5 adds the Stream A sections of the results document, the labels of predicted random effects in the sidecar, the optional capabilities of the contract and the checks of an estimates file against its IR.

## References

Barr, D. J., Levy, R., Scheepers, C., & Tily, H. J. (2013). Random effects structure for confirmatory hypothesis testing: Keep it maximal. *Journal of Memory and Language, 68*(3), 255–278. https://doi.org/10.1016/j.jml.2012.11.001

Bryan, P., Zyp, K., & Nottingham, M. (Eds.). (2013). JavaScript Object Notation (JSON) Pointer (RFC 6901). Internet Engineering Task Force. https://doi.org/10.17487/RFC6901

Krawczyk, H., Bellare, M., & Canetti, R. (1997). HMAC: Keyed-hashing for message authentication (RFC 2104). Internet Engineering Task Force. https://doi.org/10.17487/RFC2104

Rundgren, A., Jordan, B., & Erdtman, S. (2020). JSON Canonicalization Scheme (JCS) (RFC 8785). Internet Engineering Task Force. https://doi.org/10.17487/RFC8785

Wright, A., Andrews, H., Hutton, B., & Dennis, G. (2022). JSON Schema: A media type for describing JSON documents (draft 2020-12). https://json-schema.org/draft/2020-12/json-schema-core
