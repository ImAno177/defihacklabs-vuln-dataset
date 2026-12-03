# Spot-check sample

[`SPOT_CHECK.csv`](SPOT_CHECK.csv) is a stratified random sample of 120 of the 772 labeled rows, seed `20261126` (the same seed used for the secure half of the balanced Kaggle package). Rebuild with `python scripts/make_spot_check.py`. Fill `reviewer_verdict` and `reviewer_note`. Verdict values and review steps: [How to audit](../README.md#how-to-audit).

| part | rows | what is included |
|---|---:|---|
| Forced | 62 | all 2 `added`; all 22 `fixed`; remaining `label_conflict` rows not already included (25; 29 in total once overlap with added/fixed is counted); remaining rare DASP (`bad_randomness`, `front_running`, `denial_of_service`); all 3 `single_pass` rows |
| Fill | 58 | leftover rows; DASP quotas by the Hamilton (largest remainder) method; `(subset, chain)` buckets so rarer buckets are not skipped when the quota allows; `access_control` floors first (`ac_code4rena` 6, `ac_cve_extra` 3, `ac_helayliu` 2); if a chain in the 772 is still missing, one ethereum/bsc fill row is swapped for a row of that chain, same DASP when possible |

The 120 contain every `fixed` and `added` row, every `label_conflict` row, every rare DASP class, every `single_pass` row, and at least one row from every chain. Code4rena rows have no chain and appear as `none`.

Dropped v8 rows are not in this file. See [`../AUDIT.md`](../AUDIT.md) and [`audit_log.csv`](audit_log.csv). `poc_link` is the DeFiHackLabs file at commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`. Code4rena and CVE rows have an empty `poc_link`; use `sources`.
