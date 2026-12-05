# Audit (v10)

v10 keeps the v9 audit and adds thầy-reference alignment.

| change | detail |
|---|---|
| Samples | 772 → 780 (`added_v10` 8) |
| Professor CSV rows restored | OrbitChain `0x1bf68a9d…`, TIME Forwarder `0xc82bbe41…`, landNFT `0x1a62fe08…`, LaunchZone `0x0ccee62e…` |
| From ref266 | Audius Governance, Omni NFT NToken, OnyxProtocol, Thunder Brawl |
| Not added from ref266 (14) | reasons in `labels/excluded.csv` and `eval/thay_refs_summary.md` (vuln not in this contract, proxy impl unverified, source mismatch, covered by twin) |
| Provenance columns | `label_provenance`, `human_corroborated`, `ref72_match`, `ref148_match`, `ref266_match`, `ccb_match` (+ function-agree flags) |
| Gold id lists | `gold/ref72_ids.csv` (67), `gold/human_corroborated_ids.csv` (377) — ids only |
| Exclusion log | `labels/excluded.csv` (994 rows) |
| DASP Notion tags | filled on 777/780; `dasp_category=other` 491 → 392 |
| Review sheet | `audit/V10_REVIEW.csv` (21 category disagreements with thầy refs, empty verdict columns for human) |
| Agreement (counts) | see `eval/thay_refs_summary.md` and `eval/ccb_overlap_summary.md` |

Blind labels for the 8 new rows: Antigravity `gemini-4-hydrogen-medium`, two passes. Root-cause rule unchanged. Kaggle not updated.

---

# Audit (v9)

v9 is a full audit of the 800 v8 vulnerable rows. Every row has a status, reason, detail, and automated-check flags in [`audit/audit_log.csv`](audit/audit_log.csv). Remaining `label_conflict` rows, including `conflict_resolution`, `vuln_type_notion`, and `vuln_type_rootcause`, are in [`labels/metadata.csv`](labels/metadata.csv). Labels changed only on evidence. No category or function-set change was made by a single agent; those changes went through two blind passes.

| status | rows |
|---|---|
| ok | 748 |
| dropped | 30 |
| fixed | 22 |
| added | 2 |

1. **Integrity checks on all rows.** Source present and non-trivial; every labeled file exists; every labeled line is in range, is code (not a comment or blank, from the tree-sitter-solidity parse), and lies inside a named function, modifier, constructor or fallback; every `vulnerable_functions` name is defined in the source; DASP class valid; no duplicate chain+address; no two rows share the same labeled file (whitespace-normalized) and the same lines; the row address or its implementation appears in the PoC file(s), and the PoC fork chain matches `chain`. Line numbers count `\n` only. One v8 file, PumpToken.sol, had been counted with CR-only breaks and was renumbered. After the audit: 0 failing rows. Remaining warnings: 12 `address_not_in_poc` (the PoC reaches the contract through a router, proxy or oracle; each confirmed by review), 1 Yul function inside a fallback, and the 29 `label_conflict` flags.

2. **Proxy implementations, 93 v8 proxy rows.** The implementation live at the PoC fork block was read over public archive RPC (EIP-1967, beacon, legacy OZ, EIP-1822, EIP-1167, `implementation()`). 75 matched the recorded implementation. An agent with RPC calls resolved 14 (diamonds, Safe, Euler module proxy, custom slots, and two PoCs without a literal fork block): 13 confirmed, 1 dropped (Bybit: the recorded source was the attacker's Sweeper contract; the exploit was a signer/UI compromise). 4 rows had a later implementation than the one live at the fork block. The hack-time source was re-fetched (Etherscan V2) and relabeled by two blind passes: GYMNET GymRouter and PresaleV5 were relabeled; Palmswap LiquidityEvent and UsualMoney Usd0PP were dropped because both passes found the flaw elsewhere. The contracts both passes pointed to were fetched at the fork block and labeled: Palmswap Vault and UsualMoney VaultRouter were added; Palmswap PlpManager was not added, because the passes disagreed. `impl_verified_at_fork` records how each proxy was checked. RPC reads are in [`audit/proxy_check_rpc.csv`](audit/proxy_check_rpc.csv).

3. **Review of flagged rows and conflicts.** 76 rows (integrity flags, the 33 v8 `label_conflict` rows, unresolved proxies) were reviewed against the PoC, traces and source. Conflict outcome (`conflict_resolution`): root-cause label right 22, both compatible 10, Notion right 1 (Visor: `deposit` trusts any `from` contract, access control rather than reentrancy, confirmed by two blind passes). Line and function fixes: Predy, Platypus PoolSAvax, PancakeBunny, LAURA/PumpToken, AlkemiEarn, Xave DaoModule, Laundromat, NovaBox, Citadel.

4. **Duplicates.** 16 groups (42 rows) had a byte-identical main contract (same code at several addresses, or reused by several incidents). One canonical row per group is kept (the address the PoC attacks, earliest incident first). 26 rows were dropped, plus the PresaleV5 implementation-address row, which duplicated the relabeled proxy row. `duplicate_addresses` and `also_incidents` on the kept row list what it stands for. 6 canonical rows whose members disagreed (Bebop, TIME, BankrollStack, Gangsterfinance, RWAVault, PerpetualProtocol) were relabeled by two blind passes.

5. **PoC paths.** 5 `poc_path` values were fixed (a renamed file in DeFiHackLabs, non-existent alternates removed, separators unified to ` | `).

The main-label rule is unchanged from v4-v8: the official Notion, README, or professor type, except rows where the official family and the two-pass root cause conflict (`label_conflict`), which use the root cause. After drops and the Visor fix, 29 `label_conflict` rows remain (resolution: rootcause 19, both_compatible 10).

Audit agents: Antigravity `gemini-4-hydrogen-medium` (stream-json, a fresh process per batch, never `-p`, 4-6 sessions in parallel). Blind pass 2 never saw pass 1, the v8 package, or the review. All merges and checks were scripted and re-run after merge.

## Files

- [`audit/audit_log.csv`](audit/audit_log.csv): one row per v8 vulnerable row, plus the added rows: status, reason, detail, automated-check flags.
- [`audit/integrity_v8_before.json`](audit/integrity_v8_before.json), [`audit/integrity_v9_after.json`](audit/integrity_v9_after.json): per-row output of `scripts/audit_pipeline/integrity.py`.
- [`audit/proxy_check_rpc.csv`](audit/proxy_check_rpc.csv): implementation live at the fork block for the 93 v8 proxy rows, plus 18 EIP-1167 clones found in RES-20 (`rpc_state=eip1167`, read with `eth_getCode` at the fork block; earlier checks read storage slots only, which are empty for a clone).
- [`audit/res20_diamond_facets.csv`](audit/res20_diamond_facets.csv): RES-20 EIP-2535 loupe reads (`facets()` at the fork block) that pin `implementation` to the facet routing the labeled function.
- [`audit/res20_dasp_arbitrary_call_policy.md`](audit/res20_dasp_arbitrary_call_policy.md): the rule behind the `unchecked_low_level_calls` / `access_control` split for arbitrary-call bugs, with the open taxonomy question.
- [`audit/agent_records/review_records.jsonl`](audit/agent_records/review_records.jsonl), [`audit/agent_records/dedup_records.jsonl`](audit/agent_records/dedup_records.jsonl): review-agent records.
- [`audit/two_pass/`](audit/two_pass/): blind relabeling batches and records. [`audit/prompts/`](audit/prompts/): the exact prompts.
- [`audit/audit_decisions.json`](audit/audit_decisions.json): the merged decision per item, as applied by `scripts/audit_pipeline/apply_audit.py`.
