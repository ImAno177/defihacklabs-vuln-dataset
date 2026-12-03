# Spot-check sample

[`SPOT_CHECK.csv`](SPOT_CHECK.csv) is a stratified random sample of **120**
of the 772 labeled rows, drawn with seed `20261126` (the same seed used to
select the secure half of the balanced Kaggle package). Rebuild it with
`python scripts/make_spot_check.py`. The `reviewer_verdict` and
`reviewer_note` columns are empty for a human reviewer to fill.

## How the 120 were chosen

1. **Forced inclusion** (62 rows), so an auditor always sees every row in
   these groups:
   - all 2 `added` rows
   - all 22 `fixed` rows
   - all remaining `label_conflict` rows not already included (25; 29 in
     total once overlap with added/fixed is counted)
   - all remaining rare DASP rows (`bad_randomness`, `front_running`,
     `denial_of_service`)
   - all 3 rows whose two-pass line agreement is `single_pass`
2. **Fill** (58 rows) from what is left. DASP quotas use the Hamilton
   (largest remainder) method on that leftover pool. Inside each DASP,
   rows are drawn from `(subset, chain)` buckets so rarer buckets are not
   skipped when the quota allows. For `access_control`, a floor is applied
   first (`ac_code4rena` 6, `ac_cve_extra` 3, `ac_helayliu` 2) because
   those subsets have few or no forced rows. Finally, if any chain present
   in the 772 is still missing, one fill row from ethereum/bsc is swapped
   for a row of that chain (same DASP when possible).

The resulting 120 contain every `fixed` and `added` row, every
`label_conflict` row, every rare DASP class, every `single_pass` row, and
at least one row from every chain in the dataset (Code4rena rows have no
chain and appear as `none`).

Suggested verdict values and the review steps are in the README section
[How to audit](../README.md#how-to-audit). Dropped v8 rows are not in this
file; they are listed in [`../AUDIT.md`](../AUDIT.md) and
[`audit_log.csv`](audit_log.csv).

`poc_link` is the DeFiHackLabs file at commit
`8a2b37f17377c1c7584cfbe63621dbe01200cfaf`. Rows with no PoC (Code4rena
and CVE) have an empty `poc_link`; use `sources` instead.
