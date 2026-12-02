# Local session P1: the Stage 1 Registered Report on the ladder study

Not for merging. This file sits on the branch `ccr-48a6a874-3shvqm` only so that a local session can read it, and the branch is deleted once that session has finished.

I am the maintainer of mixedcheck (https://github.com/pablobernabeu/mixedcheck), R and Python packages for auditing mixed-model designs. In this local session, with the University VPN for full texts and Claude in Chrome for journal pages, draft P1: the Stage 1 Registered Report on the ladder and stopping-rule study (V5, with the V3 criteria it depends on), as docs/design/02-decisions.md (Q3 and Q9) and docs/design/03-execution-plan.md ('R0 and P1') describe. The report is submitted only once M3b, the convergence-triage core, exists, so this session drafts it and lists what it still needs from M3b. It runs no part of the main study. Work on your own: make routine decisions yourself, record them in the progress log and ask me only where this prompt says so.

## Start

1. Use my clone at ~/mixedcheck if there is one, or clone the repository there, and fetch. Until pull requests #4 and #5 are merged, the latest record is on the branch `release-0.1.0`, which contains `local-session-2026-11`. Read from that branch (from main once both are merged) with `git show` or a worktree, and leave my clone's working tree as it is.
2. Read in 02-decisions.md: Q3 (the ladder, the protected set and the stopping rules), Q9 (the validation programme, the decision rules, the Monte Carlo SE targets and the paper route) and 'Decisions for the maintainer'. Read in 03-execution-plan.md: 'M3 and M3b', 'R0 and P1' and 'Open checks'. Then read docs/design/evidence/H0/ (README.md and results/) and docs/design/evidence/reading/, above all gap-ladder-study.md and venues/.
3. Keep a progress log at ~/mixedcheck-p1/PROGRESS.md, outside every repository, and never commit it.

## The one decision for me

Before drafting, ask me once, in one message, to confirm the route. The recommended default in 02 (Q9) is the registered-report special issue of Psychological Methods, whose Stage 1 deadline is 1 April 2027, with Advances in Methods and Practices in Psychological Science, directly or through PCI RR, as the fallback. Give me in a few lines the facts that decide it, from venues/ and from the journals' current pages: the deadline, what a Stage 1 report of a simulation study must contain, the article charges and Oxford's open-access coverage. Draft for the route I choose.

## Rules

- I type every password and two-factor code. Claude in Chrome reads pages and keeps only necessary cookies. It never presses a control that starts or completes a sign-in, never accepts terms, never submits a form, sends no message and creates no account. Submitting the manuscript, registering on OSF or PCI RR and writing to editors are mine.
- Read the chosen journal's Stage 1 guidelines and the special issue's call on their current pages before drafting, and record each requirement in the log with its address and the date read.
- For every reference, check the authors, year, title, journal, volume, issue, pages and DOI against Crossref (https://api.crossref.org/works/DOI) or the publisher's page. Read in full every source on which a claim rests, through the VPN where needed. A source read only in its abstract carries no claim. No PDF, full text or long extract goes into any repository.
- Keep the draft private, in a local git repository at ~/mixedcheck-p1/manuscript with no remote unless I create a private one. Nothing of the manuscript goes into mixedcheck before submission.
- Write the manuscript as a Quarto document (.qmd) with a .bib file and the journal's citation style. Every number in the text, tables and figures is computed when the document renders, from files of the mixedcheck repository at a recorded commit (the H0 results, the registry, the cost model) or from scripts in the manuscript repository, and never typed by hand.
- Write in British English with single quotation marks unless the journal's instructions require otherwise.
- The main study is not run before in-principle acceptance. A pilot that the Stage 1 report needs is labelled as pilot data. Any pilot that could take more than two hours runs on ARC's htc cluster (`--clusters=htc`) with the H0 image and library under /data/educ-intract/educ1242/mixedcheck-h0, with no computation on a login node, and I approve any running total above 200 CPU-hours. A pilot that needs the convergence-triage core waits for M3b.
- Check each section once with a sceptical reviewer subagent that looks for claims the cited sources do not support, numbers that do not come from the data, and gaps against the journal's Stage 1 requirements and the ADEMP-PreReg template (Siepe et al., 2024). Fix what holds up, without repeated rounds.
- Do not write my email address into any file, commit or request. Commit as 'Pablo Bernabeu' with 20436359+pablobernabeu@users.noreply.github.com.

## What the Stage 1 report covers

Follow the journal's structure. Within it, take the substance from 02 (Q3 and Q9), in your own words and with its sources:

- the aims, and the claim that gap-ladder-study.md supports: the first systematic comparison of these rules, not the first study of convergence-driven reduction
- the ADEMP plan (Morris et al., 2019): the data-generating mechanisms across crossed and nested designs, the estimands, the methods compared and the performance measures, with failed and non-converged fits counted as outcomes and never dropped
- as methods, the rules that Q3 registers (the localised protected back-off, protected likelihood-ratio selection at α = .2, protected AIC, no reduction and the unprotected back-off) and the comparators that gap-ladder-study.md recommends (Scandola and Tidoni's CRI pipeline for crossed designs, and a maximal-feasible search in the manner of buildmer, with and without its `include` list)
- the decision rules of Q9, the Monte Carlo SE targets and replicate counts, and the declaration that the study is not neutral
- the H2 question on the order of nuisance terms, and which analyses are confirmatory and which exploratory
- the computing plan from H0 (image digest, package snapshot, timings and memory), with the caveat that H1 has not yet been re-costed
- availability: the mixedcheck version and commit, the image digest and the deposits of code and results

Also draft the ADEMP-PreReg form for the same study, so that a later OSF registration can copy it.

## What comes back

At the end, tell me where the manuscript is and its commit, the route and the requirements read, how many references the manuscript has and how each was checked, and what the Stage 1 report still needs from M3b (the convergence-triage core, the timing of the stopping-rule walk with a second optimiser and the suite's derivatives, and any pilot that depends on them). Then give me this message for the cloud session, filled in:

```text
P1 draft done. Route: [route]. Manuscript: private, commit [commit]. Needs from M3b: [list]. To record in 02 (Decisions for the maintainer) and 03 (R0 and P1): [list].
```
