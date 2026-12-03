# DeFiHackLabs vulnerable-contract dataset (v9, vulnerable samples only)

Line-level labels for **772 vulnerable Solidity contracts**: 637 victim contracts of real DeFi incidents reproduced in [DeFiHackLabs](https://github.com/SunWeb3Sec/DeFiHackLabs), plus 42 + 20 + 73 access-control samples from the HelayLiu/ACToolBench collection (DeFiHackLabs, CVE and Code4rena rows). Every sample has the verified source text, the vulnerable function(s), the root-cause line(s), a DASP category, the official incident tag, and the evidence used. This repository holds the vulnerable side only; the balanced Kaggle package (same vulnerable rows + 772 secure contracts) is `chdngnice/defihacklabs-labeled-vuln-dataset` (private), version v9.

This release is the result of a full audit of v8 (800 rows -> 772). See [AUDIT.md](AUDIT.md) for what was checked, every change, and why.

- DeFiHackLabs incidents with their own sample: 654 of 915 (661 counting incidents whose identical code is kept once under another incident).
- DASP (main label): other 491, access_control 188, reentrancy 50, arithmetic 32, bad_randomness 7, front_running 3, denial_of_service 1.
- 87 samples are proxies; for each, the implementation code live at the PoC fork block was verified (`impl_verified_at_fork`).
- 29 rows carry `label_conflict` (official tag and root cause disagree; the root cause is the main label there).

## Layout

```
contracts/<chain>/<incident>/<address>_<ContractName>.sol          single-file sample (+ .config.json)
contracts/<chain>/<incident>/<address>_<ContractName>/...          multi-file sample: verified source tree + config.json
contracts/code4rena/<contest>/<finding>_<ContractName>[.sol|/]     Code4rena access-control findings (no chain/address)
contracts/<chain>/cve_access_control/<address>_<ContractName>...   CVE access-control rows
labels/vulnerabilities.json   SmartBugs-style labels (one entry per sample)
labels/metadata.csv           all columns, one row per sample
audit/                        audit log, checker output, RPC proxy check, agent records, prompts
AUDIT.md                      audit method and every fixed / dropped / added row
eval/                         agreement with external label sets (counts only)
scripts/                      validate.py, eval scripts, build_repo.py, and the exact audit pipeline scripts
stats.md                      distributions
```

328 samples are a single file and 444 are multi-file trees (imports kept as verified on the explorer; proxies keep the proxy file and the implementation under `implementation_source/`). Paths in the labels are relative to the repository root. Line numbers are 1-based and count `\n` only.

## Label schema

`labels/vulnerabilities.json` follows the [SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated) shape:

```json
{
 "name": "GymRouter",
 "path": "contracts/bsc/20230731_GYMNET/0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b_GymRouter/implementation_source/contracts/GymRouter.sol",
 "source": "https://github.com/SunWeb3Sec/DeFiHackLabs/tree/8a2b37f17377c1c7584cfbe63621dbe01200cfaf",
 "vulnerabilities": [
  {
   "lines": [
    341
   ],
   "category": "other",
   "path": "contracts/bsc/20230731_GYMNET/0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b_GymRouter/implementation_source/contracts/GymRouter.sol"
  }
 ],
 "sample_id": "defihacklabs/bsc@0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b",
 "subset": "defihacklabs",
 "chain": "bsc",
 "address": "0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b",
 "incident": "20230731_GYMNET",
 "date": "20230731",
 "dasp_category": "other",
 "vuln_category": "other",
 "vuln_type": "incorrect_logic",
 "vulnerable_functions": [
  "swapExactTokensForTokensSupportingFeeOnTransferTokens"
 ],
 "is_proxy": true,
 "implementation_at_hack": "0x177dd7202eb9ae5154fdf3006f8ae93dcb3b45e9",
 "label_conflict": false,
 "audit_status": "fixed"
}
```

A sample can have labeled lines in more than one file (one `vulnerabilities[]` entry per file). Main columns of `labels/metadata.csv`:

| column | meaning |
|---|---|
| `sample_id` | `<subset>/<chain>@<address>` (or `ac_code4rena/<contest>__<finding>`) |
| `repo_path`, `main_file`, `lines` | where the sample is; labeled lines as `file:l1,l2; file2:l3` |
| `vulnerable_functions` | functions that contain the root cause (pipe-joined) |
| `dasp_category` | main DASP class (SmartBugs set: access_control, arithmetic, bad_randomness, denial_of_service, front_running, reentrancy, short_addresses, time_manipulation, unchecked_low_level_calls, other) |
| `vuln_category`, `vuln_type` | finer bucket (price_manipulation, business_logic, input_validation, oracle, flash_loan, signature, arbitrary_call ...) and slug |
| `vuln_type_raw`, `vuln_type_notion`, `vuln_type_readme` | official tag text: Notion classification of the incident, DeFiHackLabs README heading, or the professor's CSV type |
| `dasp_notion_tag`, `dasp_notion_tag_source` | DASP classes implied by the Notion/README tag text (coarse tag-to-DASP convention), for comparison with tag-based datasets |
| `vuln_type_rootcause`, `vuln_category_rootcause`, `dasp_rootcause` | the two-pass root-cause label |
| `label_conflict`, `conflict_resolution`, `main_label_source` | official vs root-cause family conflict; review outcome; which one is the main label |
| `poc_path`, `poc_trace_status`, `poc_trace_check`, `trace_entry_functions`, `poc_trace_note` | DeFiHackLabs PoC file(s) and, for samples re-run with Foundry, what the trace showed |
| `is_proxy`, `implementation`, `implementation_at_hack`, `impl_verified_at_fork` | proxy handling |
| `duplicate_addresses`, `also_incidents` | identical code that was deduplicated into this sample |
| `audit_status`, `audit_reason` | v9 audit outcome for the row |
| `rationale`, `evidence_quote`, `sources`, `confidence`, `line_agreement` | evidence (PoC URL at the pinned DeFiHackLabs commit, post-mortems, reports) |

## Method

1. **Contracts.** For each DeFiHackLabs incident the victim contract was taken from the PoC header / PoC address literals and fetched as verified source (Sourcify, Etherscan API V2, explorer scrapes). Proxies use the implementation live at the PoC fork block. Only Solidity text is kept; Vyper and bytecode-only contracts are excluded. A contract that only holds the funds, only forwards calls, or is unmodified library code is not labeled.
2. **Labels.** Two independent blind passes (an LLM agent per pass, fresh session per batch; pass 2 never saw pass 1) read the PoC, README, post-mortem links and source, and marked the functions and root-cause statement lines. Lines are the intersection of the two passes when they overlap; disagreements were re-adjudicated or excluded. A subset of samples was cross-checked by running the PoCs with Foundry (`forge test -vvvv` at the fork block) and reading the traces.
3. **Main label rule.** The official tag (Notion classification of the incident, else the README heading, else the professor's CSV) is the main label, mapped to DASP; when its family conflicts with the two-pass root cause (`label_conflict`), the root cause is the main label. Both are always kept.
4. **Audit (v9).** Automated integrity checks on every row, RPC verification of every proxy implementation at the fork block, agent review of every flagged row and every conflict, deduplication of identical code, and blind two-pass relabeling for every category or function-set change. See [AUDIT.md](AUDIT.md).

## Validate

```
pip install tree-sitter tree-sitter-solidity   # optional, enables the function-scope checks
python scripts/validate.py
```

Checks that every labeled file exists, every line is in range, is code and lies inside a function, every labeled function is defined, categories are valid, and the label and metadata tables agree. Current result: 0 errors.

## Limitations

- Labels were produced by LLM agents under scripted checks, PoC evidence and blind double-labeling; they are not a human-verified gold standard. A human spot-check is the next step.
- The root cause is marked at statement level; tools that report only the entry point (external function) will look partially wrong against these lines. `trace_entry_functions` helps there.
- DASP has no class for price manipulation, oracle, flash-loan or business-logic bugs, so 491 rows are `other`; use `vuln_category` for finer buckets.
- `dasp_notion_tag` is a naming convention derived from tag text (e.g. Notion "Miscalculation" maps to arithmetic), not a root-cause judgment.
- Code4rena rows are contest findings, not exploits, and have no chain/address. CVE rows come from the HelayLiu sheet.
- Explorer-verified source can still differ from what a human would call the vulnerable component in cross-contract exploits; each sample is the contract whose code contains the flaw, not every contract involved.
- 12 samples are not named in their PoC file (the PoC reaches them through a router, proxy or oracle); each was checked by review.

## Sources, citations and licences

- DeFiHackLabs, commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`, Apache-2.0: https://github.com/SunWeb3Sec/DeFiHackLabs . The PoC exploits are not included; incident names and PoC paths/links are referenced.
- HelayLiu AccessControlVulnerabilities (ACToolBench), commit `a96ad42a1a974b635f9ddecc9025c74f8a9a566f`, MIT: https://github.com/HelayLiu/AccessControlVulnerabilities
- Notion incident classification (thầy Trung): https://web3sec.notion.site/c582b99cd7a84be48d972ca2126a2a1f?v=4671590619bd4b2ab16a15256e4fbba1
- SmartBugs Curated label shape: https://github.com/smartbugs/smartbugs-curated . DASP: https://dasp.co
- External label sets used only for evaluation (not bundled): CyberChainBench (Huang et al., Findings of EMNLP 2026; case data AGPL-3.0), phuclam1908/DeFiHackLabs-dataset `vulnerabilities_notion_marked.json` (no licence file, so not redistributed). See `eval/`.
- Contract source files keep the SPDX licence written in each file and are **not** relicensed here. See [LICENSE](LICENSE).
