# DeFiHackLabs vulnerable-contract dataset (v9, vulnerable samples only)

Line-level labels for 772 vulnerable Solidity contracts: 637 DeFiHackLabs victim contracts plus 42 + 20 + 73 HelayLiu/ACToolBench access-control samples (DeFiHackLabs, CVE, Code4rena). Each sample has verified source, vulnerable function(s), root-cause line(s), a DASP category, the official incident tag, and evidence.

This repository is private and holds the vulnerable side only. The balanced Kaggle package (same 772 vulnerable rows + 772 secure contracts) is `chdngnice/defihacklabs-labeled-vuln-dataset` (private), v9. v9 audits v8 (800 rows became 772): [AUDIT.md](AUDIT.md). Review sheet: [`audit/SPOT_CHECK.csv`](audit/SPOT_CHECK.csv) (seed `20261126`).

## Counts

Tables: [stats.md](stats.md).

| | |
|---|---|
| Samples | 772 |
| Subsets | defihacklabs 637, ac_code4rena 73, ac_helayliu 42, ac_cve_extra 20 |
| DASP (main) | other 491, access_control 188, reentrancy 50, arithmetic 32, bad_randomness 7, front_running 3, denial_of_service 1 |
| DASP (root cause) | other 439, access_control 226, reentrancy 57, arithmetic 42, bad_randomness 5, front_running 2, denial_of_service 1 |
| Fine category | access_control 188, other 123, price_manipulation 114, business_logic 97, input_validation 71, reentrancy 50, flash_loan 50, arithmetic 26, oracle 19, arbitrary_call 16, signature 7, bad_randomness 7, front_running 3, denial_of_service 1 |
| Audit status | ok 748, fixed 22, added 2 (30 v8 rows dropped; [AUDIT.md](AUDIT.md)) |
| `label_conflict` | 29 (resolution: rootcause 19, both_compatible 10). Official tag and root cause disagree; the root cause is the main label. |
| Proxies | 87, each checked at the PoC fork block (`impl_verified_at_fork`: rpc_match 71, agy_rpc:match 13, rpc_refetched_at_fork 2, fetched_at_fork 1) |
| Line agreement (p1 vs p2) | intersection 547, exact 187, adjudicated 35, single_pass 3 |
| Agent confidence | high 709, medium 63 (agent-assigned) |
| Coverage | 654 of 915 DeFiHackLabs incidents have their own sample (661 counting incidents whose identical code is kept under another incident) |
| Size | Solidity lines per sample min / median / max = 78 / 1,678 / 261,876; `.sol` files 1 / 2 / 2,090; labeled lines 1 / 2 / 10; 32 samples have labels in more than one file |

DASP has no class for price manipulation, oracle, flash-loan or business-logic bugs, so 491 rows are `other`. Use `vuln_category`.

External agreement, counts only (files not bundled; [eval/](eval/)):

- CyberChainBench: 386 of 541 cases overlap by address (71.3%); of those, the function name matches 322 (83.4%).
- ref72 Notion-marked set: 63 of 72 matched; function overlap 60/63; main `dasp_category` is one of the reference categories in 43/63. DASP disagreement notes: [eval/](eval/).

## Quickstart

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt    # optional; enables function-scope checks
python scripts/validate.py
```

`scripts/validate.py` finds the repository root itself. With tree-sitter checks on: 0 errors. See [CONTRIBUTING.md](CONTRIBUTING.md).

Load labels and print marked lines (1-based, count `\n` only; do not use `str.splitlines()`):

```python
import csv, json

labels = json.load(open("labels/vulnerabilities.json"))
meta = {r["sample_id"]: r for r in csv.DictReader(open("labels/metadata.csv", encoding="utf-8"))}

sample = labels[0]
info = meta[sample["sample_id"]]
print(sample["sample_id"], sample["dasp_category"], sample["vulnerable_functions"])
print("audit_status:", info["audit_status"], "conflict:", info["label_conflict"])

for vuln in sample["vulnerabilities"]:
    text = open(vuln["path"], encoding="utf-8", errors="replace").read().split("\n")
    print(vuln["path"], vuln["category"])
    for n in vuln["lines"]:
        print(f"  {n}: {text[n - 1]}")
```

## Layout

```
contracts/<chain>/<incident>/<address>_<Name>.sol   single-file sample (+ .config.json)
contracts/<chain>/<incident>/<address>_<Name>/      multi-file tree + config.json
contracts/code4rena/<contest>/<finding>_<Name>      Code4rena (no chain/address)
contracts/<chain>/cve_access_control/               CVE access-control rows
labels/vulnerabilities.json   SmartBugs-style labels
labels/metadata.csv           all columns
audit/SPOT_CHECK.csv          120-row review sheet (seed 20261126)
audit/                        audit log, RPC proxy check, agent records, prompts
poc/<incident>/               DeFiHackLabs Foundry PoC used by the sample (Apache-2.0)
poc/traces/                   Foundry re-run summaries (no raw -vvvv logs)
eval/                         external-set agreement (counts only)
scripts/                      validate.py, spot-check sampler, eval and audit scripts
AUDIT.md  stats.md  CITATION.cff
```

328 single-file samples, 444 multi-file trees (imports as verified on the explorer). Proxies keep the proxy file and implementation under `implementation_source/`. Paths are relative to the repository root.

## Label schema

`labels/vulnerabilities.json` follows the [SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated) shape. Example (GYMNET GymRouter; implementation re-fetched at the fork block and relabeled in v9):

```json
{
 "name": "GymRouter",
 "path": "contracts/bsc/20230731_GYMNET/0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b_GymRouter/implementation_source/contracts/GymRouter.sol",
 "source": "https://github.com/SunWeb3Sec/DeFiHackLabs/tree/8a2b37f17377c1c7584cfbe63621dbe01200cfaf",
 "vulnerabilities": [
  {
   "lines": [341],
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
 "vulnerable_functions": ["swapExactTokensForTokensSupportingFeeOnTransferTokens"],
 "is_proxy": true,
 "implementation_at_hack": "0x177dd7202eb9ae5154fdf3006f8ae93dcb3b45e9",
 "label_conflict": false,
 "audit_status": "fixed"
}
```

Labeled lines may span files (one `vulnerabilities[]` entry per file). `labels/metadata.csv` columns:

| column | meaning |
|---|---|
| `sample_id` | `<subset>/<chain>@<address>` (or `ac_code4rena/<contest>__<finding>`) |
| `repo_path`, `main_file`, `lines` | where the sample is; labeled lines as `file:l1,l2 \| file2:l3` |
| `vulnerable_functions` | functions that contain the root cause (pipe-joined) |
| `dasp_category` | main DASP class (SmartBugs: access_control, arithmetic, bad_randomness, denial_of_service, front_running, reentrancy, short_addresses, time_manipulation, unchecked_low_level_calls, other) |
| `vuln_category`, `vuln_type` | finer bucket (price_manipulation, business_logic, input_validation, oracle, flash_loan, signature, arbitrary_call ...) and slug |
| `vuln_type_raw`, `vuln_type_notion`, `vuln_type_readme` | official tag: Notion, DeFiHackLabs README heading, or professor CSV |
| `dasp_notion_tag`, `dasp_notion_tag_source` | DASP implied by Notion/README tag text (coarse convention) |
| `vuln_type_rootcause`, `vuln_category_rootcause`, `dasp_rootcause` | the two-pass root-cause label |
| `label_conflict`, `conflict_resolution`, `main_label_source` | official vs root-cause conflict; review outcome; which is the main label |
| `poc_path`, `repo_poc_path`, `poc_trace_status`, `poc_trace_check`, `trace_entry_functions`, `poc_trace_note` | DeFiHackLabs PoC path and the copy under `poc/`; Foundry trace fields when a PoC was re-run |
| `is_proxy`, `implementation`, `implementation_at_hack`, `impl_verified_at_fork` | proxy handling |
| `duplicate_addresses`, `also_incidents` | identical code that was deduplicated into this sample |
| `audit_status`, `audit_reason` | v9 audit outcome (`ok`, `fixed`, or `added`) |
| `rationale`, `evidence_quote`, `sources`, `confidence`, `line_agreement` | evidence (PoC URL at the pinned DeFiHackLabs commit, post-mortems) |

## Method

```mermaid
flowchart TD
  A["DeFiHackLabs PoC at 8a2b37f"] --> B["Identify victim address"]
  B --> C["Fetch verified Solidity"]
  C --> D{"Proxy?"}
  D -->|yes| E["Implementation at the PoC fork block"]
  D -->|no| F["Verified source"]
  E --> G["Two blind labeling passes"]
  F --> G
  G --> H["Merge: intersection when they overlap"]
  H --> I{"Official tag vs root-cause conflict?"}
  I -->|no| J["Main label = official tag"]
  I -->|yes| K["Main label = root cause, label_conflict"]
  J --> L["v9 audit"]
  K --> L
  L --> M["Integrity checks"]
  L --> N["RPC check of each proxy at the fork block"]
  L --> O["Review of flags and conflicts"]
  L --> P["Dedup identical code"]
  M --> Q["772 labeled samples"]
  N --> Q
  O --> Q
  P --> Q
```

Addresses come from DeFiHackLabs PoC headers or address literals (commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`) and the HelayLiu list. Source was fetched from Sourcify, Etherscan API V2, and explorer scrapes. Proxies use the implementation at the PoC fork block. Only Solidity is kept. Vyper, bytecode-only contracts, fund-holding wrappers, forwarders, and unmodified library code are excluded.

Two blind LLM-agent passes (fresh session per batch; pass 2 never saw pass 1) marked functions and root-cause statement lines. Merge is their intersection when they overlap; disagreements were re-adjudicated or excluded. A subset of PoCs was re-run with `forge test -vvvv` at the fork block. The official tag (Notion, else README heading, else professor CSV) is the main DASP label unless it conflicts with the root cause (`label_conflict`). Both labels are kept. Audit: [AUDIT.md](AUDIT.md).

## How to audit

[`audit/SPOT_CHECK.csv`](audit/SPOT_CHECK.csv) is a 120-row stratified sample (seed `20261126`; sampling: [`audit/SPOT_CHECK.md`](audit/SPOT_CHECK.md)). Rebuild with `python scripts/make_spot_check.py`. Fill `reviewer_verdict` and `reviewer_note`: `agree`, `disagree_lines`, `disagree_function`, `disagree_category`, `disagree_contract`, or `unsure`.

Open `repo_path` or the file(s) in `lines`, read the labeled lines and named function, then open `repo_poc_path` or `poc_link` or `sources`. Judge the labeled statements, not only the external entry (`trace_entry_functions` may list the function the PoC called). On `label_conflict` rows, the main `dasp_category` should be the root cause. Dropped v8 rows: [AUDIT.md](AUDIT.md), [`audit/audit_log.csv`](audit/audit_log.csv).

## Limitations

- Labels come from LLM agents under scripted checks, PoC evidence, and blind double-labeling. They are not human-verified. Use the spot-check sheet to review them.
- Root cause is marked at statement level. Tools that report only the external entry will disagree on some lines. See `trace_entry_functions`.
- `dasp_notion_tag` is a convention from tag text (Notion "Miscalculation" maps to arithmetic), not a root-cause judgment.
- `confidence` and most of `line_agreement` come from the agents. Three `single_pass` rows (no two overlapping line sets) are in the spot-check sheet.
- Code4rena rows are contest findings, not exploits, and have no chain or address. CVE rows come from the HelayLiu sheet.
- Explorer-verified source can differ from the contract a human would pick in a cross-contract exploit. Each sample is the contract whose code contains the flaw, not every contract involved.
- 12 samples are not named in their PoC file (reached through a router, proxy or oracle). Each was checked by review.
- Some trees are large (up to 2,090 `.sol` files / 261,876 lines) because verified source includes vendored libraries. Labels point at the relevant file.

These incidents already happened. The set is for research and tool evaluation, not a live-protocol audit or a list of still-exploitable contracts, and has no promised update schedule.

## Licence and citation

- DeFiHackLabs, commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`, Apache-2.0: https://github.com/SunWeb3Sec/DeFiHackLabs . Foundry PoC files used by the samples are under `poc/`, still Apache-2.0 (see [poc/LICENSE](poc/LICENSE)).
- HelayLiu AccessControlVulnerabilities (ACToolBench), commit `a96ad42a1a974b635f9ddecc9025c74f8a9a566f`, MIT: https://github.com/HelayLiu/AccessControlVulnerabilities
- Notion incident classification (thầy Trung): https://web3sec.notion.site/c582b99cd7a84be48d972ca2126a2a1f?v=4671590619bd4b2ab16a15256e4fbba1
- SmartBugs Curated label shape: https://github.com/smartbugs/smartbugs-curated . DASP: https://dasp.co
- External label sets used only for evaluation (not bundled): CyberChainBench (Huang et al., Findings of EMNLP 2026; case data AGPL-3.0), phuclam1908/DeFiHackLabs-dataset `vulnerabilities_notion_marked.json` (no licence file, so not redistributed). See [eval/](eval/).

Labels, metadata, audit records and documentation: [CC BY 4.0](LICENSE-CC-BY-4.0). Scripts: [MIT](LICENSE-MIT). Contract source keeps the SPDX licence in each file and is not relicensed. Unlicensed or `UNLICENSED` sources remain their authors' copyright, included for research and vulnerability analysis only. Map: [LICENSE](LICENSE).

Citation ([CITATION.cff](CITATION.cff)):

> Dương, Chí. 2026. *DeFiHackLabs vulnerable-contract dataset* (v9). https://github.com/ImAno177/defihacklabs-vuln-dataset
