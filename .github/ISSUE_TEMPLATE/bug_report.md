---
name: Bug report
about: Report something that is not working as expected
title: ''
labels: bug
assignees: ''
---

**Describe the bug**
A clear description of what went wrong and what you expected instead.

**Which package?**
R (`r/`), Python (`python/`) or both.

**Reproducible example**
A small, self-contained example helps a great deal. A fixture of the pathology zoo, which `pathology_zoo()` lists and returns, or a small simulated data set is the safest way to show a problem. Where the example needs a commitment key, use a fixed one, as the examples in the reference do.

Never attach the data of a study, an internal results document or an internal sidecar to an issue, and never paste the commitment key of a study's run into one. The names of internal files end in '.internal.json'. Keep in mind that a shareable document, although filtered, is not anonymous data. A shareable output that reveals what the privacy filter should have withheld is a security problem, which the [security policy](https://github.com/pablobernabeu/mixedcheck/blob/main/.github/SECURITY.md) asks you to report privately.

```
# your example here (R reprex or Python snippet)
```

**Environment**
<details>

```
# R: output of sessionInfo() and mixedcheck::spec_versions()
# Python: Python version, mixedcheck.__version__, mixedcheck.spec_versions()
# and operating system
```

</details>

**Anything else**
Any other context that might help.
