# Bradley (1978)

**Reference as checked.** Bradley, J. V. (1978). Robustness? *British Journal of Mathematical and Statistical Psychology, 31*(2), 144–152. https://doi.org/10.1111/j.2044-8317.1978.tb00581.x

**Match.** Crossref (queried 5 December 2026) gives the author, title, journal, volume 31, issue 2 (November 1978), pages 144–152 and the DOI. The printed article agrees on the author, title, journal, volume and pages, and prints no issue number or DOI. It is not open access. Not retracted or corrected.

**Platform and pages read.** The publisher's PDF of the version of record, a scan of the printed article obtained through the maintainer's institutional access and kept outside the repository, read in full from the page images on 5 December 2026: the abstract and sections 1 to 4 (pp. 144–151), the references (pp. 151–152) and the appendix that lists the 18 textbooks surveyed (p. 152). The scan's text layer misreads several numbers and symbols, so wording and numbers were taken from the images.

## Claims checked

1. 02-decisions.md, Q9: the acceptable band of .025 to .075 is Bradley's liberal criterion of 0.5 to 1.5 times the nominal level.
   **Confirmed.** The liberal criterion bounds the true probability of a Type I error, ρ, by 0.5α ≤ ρ ≤ 1.5α, both limits included (p. 146), restated as |ρ − α| ≤ α/2 (p. 147). At α = .05 that is .025 to .075, bounds the paper does not print. Bradley calls it the most liberal criterion he could take seriously and sets beside it a stringent one, 0.9α ≤ ρ ≤ 1.1α (p. 146).
2. 02-decisions.md, Q9, until 6 December 2026: the band 'labelled as a convention (Bradley, 1978)'.
   **Not supported.** Bradley proposes both criteria as his own, since on his account no standard quantitative definition of robustness existed (pp. 144–146), and p. 150 calls robustness quantitatively undefined. The label seems to follow a request of the verification in reports.json (verify:paper-hpc, Q9-protocol), which named the limit Bradley's liberal criterion but marked that as not verified. Q9 no longer uses it.
3. 02-decisions.md, Q9: both limits of the band bind.
   **Confirmed.** A rate below half the nominal level fails the criterion, and Bradley rejects a tolerance twice as wide because it would call every conservative test robust (p. 146). F/tables/validation_protocol.csv (V5) uses the upper limit only, cell by cell, whereas the two-sided band of Q9 follows the paper.
4. 02-decisions.md, Q9: the band applied to a rate predicted by a metamodel, with simultaneous bands over the design region.
   **Partly supported.** Bradley states the criteria for the true rate and applies them, condition by condition, to the rates that sampling studies found, without a procedure for their sampling error (pp. 146–148). A verdict holds only for the conditions investigated, stated with its qualifying conditions such as the level and the tail of the test (pp. 144, 146, 147, 150). The paper gives no basis for a verdict at conditions that were not run.
5. 02-decisions.md, Q9: harm as Type I error above .075 or coverage below .925.
   **Partly supported.** The limit of .075 is the liberal upper limit at α = .05 (p. 146). The paper concerns significance tests and never mentions intervals or coverage, so the flag at .925 applies the criterion to the non-coverage of 95% intervals, a step that the paper does not take.
6. The paper as evidence about mixed models.
   **Not addressed.** Bradley's own findings concern the classical tests with L-shaped and bell-shaped populations, from studies that he says appeared in technical reports and in brief in his 1968 book (p. 151).
7. What the paper is.
   **Recorded.** A critique, without new data, of claims that the classical tests on means (the one- and two-sample Z and t tests and the K-sample F test) are robust to non-normality and unequal variances (p. 145). Bradley argues that such claims had no quantitative definition of robustness, left out the interacting conditions on which the true Type I error rate depends, and drew on sources biased in favour of robustness (pp. 144–151).

## Fields that differ from the repository's records

- reports.json, B/tables/reference_verification.tsv and B-verify/out/reference_verdicts.tsv give no issue number or DOI; Crossref gives issue 2 and the DOI above. reference_verification.tsv also leaves the wording of the liberal criterion unverified, which claim 1 settles. These files are frozen evidence and are not edited. The reference in 02-decisions.md matches Crossref.
