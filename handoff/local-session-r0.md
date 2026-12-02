# Local session R0: submit mixedcheck 0.1.0 to CRAN and prepare PyPI

Not for merging. This file sits on the branch `ccr-48a6a874-3shvqm` only so that a local session can read it, and the branch is deleted once that session has finished.

I am the maintainer of mixedcheck (https://github.com/pablobernabeu/mixedcheck). In this local session, with a terminal, my GitHub credentials and Claude in Chrome, bring the first release, 0.1.0, to the point where CRAN has the R package and PyPI is ready for the Python package. Work on your own, record each step in a log at ~/mixedcheck-r0/PROGRESS.md (outside every repository, never committed) and ask me only where this file says so.

## State on 2 December 2026

- #4, the H0 results and the reading of the Open checks, is ready for review, passes every check and merges cleanly into main.
- #5, the release (branch `release-0.1.0`), is a draft whose base is #4's branch. Its description lists what it changes and the checks run on it.
- The tarball for CRAN is the artifact `mixedcheck_0.1.0-tarball` of the cran-tarball run 45114883852 on commit 1a7b03c, with SHA-256 d963a7e83a0ea6c096f4487a59dc9cd93d7d9c5523b09014623a06aa8eea47a4 and 'Status: 1 NOTE' (a new submission, and 'schemas' as a possible misspelling). Since 1a7b03c, only r/cran-comments.md has changed (e898f69), and `.Rbuildignore` keeps it out of the tarball. The artifact expires on 21 February 2027.
- PyPI has no project named mixedcheck yet.
- CRAN stops taking submissions for its winter break, usually from about 20 December to early January, so submit soon enough to leave time for a resubmission.

## Steps

1. Ask me once whether to merge #4. After my yes, merge it with a merge commit (`gh pr merge 4 --repo pablobernabeu/mixedcheck --merge`), then set #5's base to main (`gh api -X PATCH repos/pablobernabeu/mixedcheck/pulls/5 -f base=main`). Check that #5 then shows only its own nine commits and that its checks pass. Leave #5 a draft and do not merge it: it merges on the release day, after CRAN has published the package.
2. Download the tarball with `gh run download 45114883852 --repo pablobernabeu/mixedcheck -n mixedcheck_0.1.0-tarball` into a new folder, check its SHA-256 against the value above and check that it holds `mixedcheck/DESCRIPTION` with Version 0.1.0 and no cran-comments.md. If anything differs, stop and tell me.
3. In Claude in Chrome, with me signed in to PyPI, open https://pypi.org/manage/account/publishing/ and fill in a pending trusted publisher for GitHub: PyPI project name `mixedcheck`, owner `pablobernabeu`, repository `mixedcheck`, workflow `publish.yml`, environment `pypi`. I press the button that adds it. Then open the repository's Settings, Environments, and tell me whether an environment `pypi` exists. If it does not, I create it there, since the publish job names it.
4. In Claude in Chrome, open https://cran.r-project.org/submit.html and fill in the form: maintainer 'Pablo Bernabeu', the maintainer's address as DESCRIPTION gives it, the tarball of step 2 and, as the optional comment, the text of r/cran-comments.md from #5's head. I press the upload and submit buttons, and I confirm the submission through the link that CRAN emails to the maintainer's address. The session never presses a final submit button and never opens my email.
5. Read the confirmation page and record the time of submission in the log.

## Rules

- I type every password and two-factor code and press every button that signs in, submits, creates, merges outside step 1 or accepts terms. Claude in Chrome reads pages, fills in fields and keeps only necessary cookies. It sends no message and contacts no one.
- Change no file of the repository and push nothing, apart from the merge and the base change of step 1.

## What comes back

Give me this message for the cloud session, filled in:

```text
mixedcheck 0.1.0 is submitted to CRAN and confirmed. Tarball SHA-256 d963a7e8…, built from 1a7b03c in run 45114883852. #4 merged as [commit], #5 based on main. PyPI pending publisher: [added or not]. GitHub environment pypi: [exists or created].
```

If CRAN emails asking for changes, forward the email to the cloud session, which makes the changes on `release-0.1.0` and gives a new head for a new cran-tarball run. On the day CRAN publishes the package, the cloud session dates the release (python/CHANGELOG.md and CITATION.cff), merges #5 with a merge commit and pushes the tag v0.1.0, and I publish the GitHub release, which starts `publish.yml` and so the upload to PyPI.
