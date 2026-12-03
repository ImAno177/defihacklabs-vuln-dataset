# DeFiHackLabs vulnerable-contract dataset (v9, vulnerable samples only)

Line-level labels for **772 vulnerable Solidity contracts**: 637 victim contracts of real DeFi incidents reproduced in [DeFiHackLabs](https://github.com/SunWeb3Sec/DeFiHackLabs), plus 42 + 20 + 73 access-control samples from the HelayLiu/ACToolBench collection (DeFiHackLabs, CVE and Code4rena rows). Every sample has the verified source text, the vulnerable function(s), the root-cause line(s), a DASP category, the official incident tag, and the evidence used.

This repository holds the vulnerable side only and is private. The balanced Kaggle package (the same 772 vulnerable rows + 772 secure contracts) is `chdngnice/defihacklabs-labeled-vuln-dataset` (also private), version v9.

v9 is a full audit of v8 (800 rows → 772). See [AUDIT.md](AUDIT.md) for what was checked, every change, and why. A 120-row sheet for human review is in [`audit/SPOT_CHECK.csv`](audit/SPOT_CHECK.csv).

- DeFiHackLabs incidents with their own sample: 654 of 915 (661 counting incidents whose identical code is kept once under another incident).
- DASP (main label): other 491, access_control 188, reentrancy 50, arithmetic 32, bad_randomness 7, front_running 3, denial_of_service 1.
- 87 samples are proxies; for each, the implementation code live at the PoC fork block was verified (`impl_verified_at_fork`).
- 29 rows carry `label_conflict` (official tag and root cause disagree; the root cause is the main label there).

## Quickstart

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt    # optional; enables function-scope checks
python scripts/validate.py
```

`scripts/validate.py` locates the repository root itself. Current result, with tree-sitter checks on: **0 errors**. More detail is in [CONTRIBUTING.md](CONTRIBUTING.md).

Load the labels and print the marked lines (line numbers are 1-based and count `\n` only; do not use `str.splitlines()`):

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
contracts/<chain>/<incident>/<address>_<ContractName>.sol          single-file sample (+ .config.json)
contracts/<chain>/<incident>/<address>_<ContractName>/...          multi-file sample: verified source tree + config.json
contracts/code4rena/<contest>/<finding>_<ContractName>[.sol|/]     Code4rena access-control findings (no chain/address)
contracts/<chain>/cve_access_control/<address>_<ContractName>...   CVE access-control rows
labels/vulnerabilities.json   SmartBugs-style labels (one entry per sample)
labels/metadata.csv           all columns, one row per sample
audit/SPOT_CHECK.csv          120-row human-review sheet (seed 20261126)
audit/                        audit log, checker output, RPC proxy check, agent records, prompts
AUDIT.md                      audit method and every fixed / dropped / added row
eval/                         agreement with external label sets (counts only)
scripts/                      validate.py, the spot-check sampler, eval scripts, and the audit pipeline
stats.md                      distributions
CITATION.cff                  citation metadata
```

328 samples are a single file and 444 are multi-file trees (imports kept as verified on the explorer; proxies keep the proxy file and the implementation under `implementation_source/`). Paths in the labels are relative to the repository root.

## Label schema

`labels/vulnerabilities.json` follows the [SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated) shape. Example (GYMNET GymRouter, a proxy whose implementation was re-fetched at the fork block and relabeled in v9):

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

A sample can have labeled lines in more than one file (one `vulnerabilities[]` entry per file). Main columns of `labels/metadata.csv`:

| column | meaning |
|---|---|
| `sample_id` | `<subset>/<chain>@<address>` (or `ac_code4rena/<contest>__<finding>`) |
| `repo_path`, `main_file`, `lines` | where the sample is; labeled lines as `file:l1,l2 \| file2:l3` |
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
| `audit_status`, `audit_reason` | v9 audit outcome for the row (`ok`, `fixed`, or `added`) |
| `rationale`, `evidence_quote`, `sources`, `confidence`, `line_agreement` | evidence (PoC URL at the pinned DeFiHackLabs commit, post-mortems, reports) |

## Methodology

```mermaid
flowchart TD
  A["DeFiHackLabs PoC at commit 8a2b37f"] --> B["Identify victim address"]
  B --> C["Fetch verified Solidity source"]
  C --> D{"Proxy?"}
  D -->|yes| E["Implementation at the PoC fork block"]
  D -->|no| F["Verified source"]
  E --> G["Two independent blind labeling passes"]
  F --> G
  G --> H["Merge: intersection of lines and functions when they overlap"]
  H --> I{"Official tag vs root-cause family conflict?"}
  I -->|no| J["Main label = official tag"]
  I -->|yes| K["Main label = root cause, label_conflict"]
  J --> L["v9 audit"]
  K --> L
  L --> M["Integrity checks on every row"]
  L --> N["RPC check of every proxy at the fork block"]
  L --> O["Review of flags and conflicts"]
  L --> P["Dedup of identical code"]
  M --> Q["772 labeled samples"]
  N --> Q
  O --> Q
  P --> Q
```

1. **Contracts.** For each DeFiHackLabs incident the victim contract was taken from the PoC header / PoC address literals and fetched as verified source (Sourcify, Etherscan API V2, explorer scrapes). Proxies use the implementation live at the PoC fork block. Only Solidity text is kept; Vyper and bytecode-only contracts are excluded. A contract that only holds the funds, only forwards calls, or is unmodified library code is not labeled.
2. **Labels.** Two independent blind passes (an LLM agent per pass, fresh session per batch; pass 2 never saw pass 1) read the PoC, README, post-mortem links and source, and marked the functions and root-cause statement lines. Lines are the intersection of the two passes when they overlap; disagreements were re-adjudicated or excluded. A subset of samples was cross-checked by running the PoCs with Foundry (`forge test -vvvv` at the fork block) and reading the traces.
3. **Main label rule.** The official tag (Notion classification of the incident, else the README heading, else the professor's CSV) is the main label, mapped to DASP; when its family conflicts with the two-pass root cause (`label_conflict`), the root cause is the main label. Both are always kept.
4. **Audit (v9).** Automated integrity checks on every row, RPC verification of every proxy implementation at the fork block, agent review of every flagged row and every conflict, deduplication of identical code, and blind two-pass relabeling for every category or function-set change. See [AUDIT.md](AUDIT.md).

## Stats

Full tables are in [stats.md](stats.md). Headline counts:

| | |
|---|---|
| Samples | 772 |
| Subsets | defihacklabs 637, ac_code4rena 73, ac_helayliu 42, ac_cve_extra 20 |
| DASP (main) | other 491, access_control 188, reentrancy 50, arithmetic 32, bad_randomness 7, front_running 3, denial_of_service 1 |
| DASP (root cause) | other 439, access_control 226, reentrancy 57, arithmetic 42, bad_randomness 5, front_running 2, denial_of_service 1 |
| Fine category | access_control 188, other 123, price_manipulation 114, business_logic 97, input_validation 71, reentrancy 50, flash_loan 50, arithmetic 26, oracle 19, arbitrary_call 16, signature 7, bad_randomness 7, front_running 3, denial_of_service 1 |
| Audit status | ok 748, fixed 22, added 2 (30 v8 rows were dropped; see AUDIT.md) |
| `label_conflict` | 29 (resolution: rootcause 19, both_compatible 10) |
| Proxy check | rpc_match 71, agy_rpc:match 13, rpc_refetched_at_fork 2, fetched_at_fork 1 |
| Line agreement (p1 vs p2) | intersection 547, exact 187, adjudicated 35, single_pass 3 |
| Agent confidence | high 709, medium 63 (assigned by the labeling agents, not a human rater) |
| Size | Solidity lines per sample min / median / max = 78 / 1,678 / 261,876; `.sol` files 1 / 2 / 2,090; labeled lines 1 / 2 / 10; 32 samples have labels in more than one file |

491 rows are DASP `other` because DASP has no class for price manipulation, oracle, flash-loan or business-logic bugs. Use `vuln_category` for those buckets.

External agreement (counts only; the external label files are not bundled — see [eval/](eval/)):

- CyberChainBench: 386 of 541 cases overlap by address (71.3%); of those, the function name matches 322 (83.4%).
- ref72 Notion-marked set: 63 of 72 matched; function overlap 60/63; the main `dasp_category` here is one of the reference categories in 43/63. A DASP disagreement is not automatically an error: the reference set labels a function declaration line and often follows the official tag, while here the root-cause *statement* is labeled and a conflicting official tag loses.

## How to audit

A stratified random sample of 120 rows is in [`audit/SPOT_CHECK.csv`](audit/SPOT_CHECK.csv) (seed `20261126`). How the sample was drawn is documented in [`audit/SPOT_CHECK.md`](audit/SPOT_CHECK.md) and reproduced by `python scripts/make_spot_check.py`.

Columns `reviewer_verdict` and `reviewer_note` are empty for you to fill. Suggested `reviewer_verdict` values:

| value | meaning |
|---|---|
| `agree` | function, lines and category are right |
| `disagree_lines` | right function and category, but wrong or incomplete lines |
| `disagree_function` | wrong or missing function name |
| `disagree_category` | DASP or fine category is wrong |
| `disagree_contract` | this contract is not where the bug is |
| `unsure` | not enough evidence to decide |

Suggested pass:

1. Open the row's `repo_path`, or the file(s) listed in `lines`.
2. Jump to the labeled lines and read the named function.
3. Open `poc_link` (the DeFiHackLabs file at the pinned commit) or, if that is empty, `sources`.
4. Decide whether the labeled *statements* are the root cause, not only the external entry point. `trace_entry_functions` in `labels/metadata.csv` may list the entry the PoC actually called.
5. For `label_conflict` rows, check both the official tag fields and the `*_rootcause` fields. The main `dasp_category` should be the root cause.
6. Write your verdict and a short note.

The 120 already include every `fixed` and `added` row, every `label_conflict` row, every rare DASP class, the 3 `single_pass` rows, and at least one row from every chain. Dropped v8 rows are not in the sheet; they are listed in [AUDIT.md](AUDIT.md) and [`audit/audit_log.csv`](audit/audit_log.csv).

## Limitations

- Labels were produced by LLM agents under scripted checks, PoC evidence and blind double-labeling. They are **not** a human-verified gold standard. The spot-check sheet above is the next step.
- The root cause is marked at statement level; tools that report only the entry point (external function) will look partially wrong against these lines. `trace_entry_functions` helps there.
- DASP has no class for price manipulation, oracle, flash-loan or business-logic bugs, so 491 rows are `other`.
- `dasp_notion_tag` is a naming convention derived from tag text (for example Notion "Miscalculation" maps to arithmetic), not a root-cause judgment.
- `confidence` and most of `line_agreement` come from the agents. Three rows are `single_pass` (they did not go through two overlapping line sets); they are in the spot-check sheet.
- Code4rena rows are contest findings, not exploits, and have no chain/address. CVE rows come from the HelayLiu sheet.
- Explorer-verified source can still differ from what a human would call the vulnerable component in a cross-contract exploit. Each sample is the contract whose code contains the flaw, not every contract involved.
- 12 samples are not named in their PoC file (the PoC reaches them through a router, proxy or oracle); each was checked by review.
- Some source trees are very large (up to 2,090 `.sol` files / 261,876 lines) because verified source includes vendored libraries. The labels point at the relevant file.

## Data card

**Motivation.** A reusable, line-level set of real victim contracts for evaluating vulnerability detectors, with the official incident tag and a root-cause label kept side by side, and with the source pinned to what was live at the time of the exploit when the address is a proxy.

**Composition.** 772 Solidity samples, all labeled as vulnerable. 637 are DeFiHackLabs victim contracts; 42 + 20 + 73 are access-control samples from HelayLiu/ACToolBench (DeFiHackLabs, CVE, Code4rena). There are no secure contracts in this repository (those 772 live only in the private Kaggle package). 29 rows have a conflicting official tag and root cause. Identical code used in several incidents is kept once; the dropped twins are listed on the kept row.

**Collection.** Victim addresses come from DeFiHackLabs PoCs (commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`) and from the HelayLiu list. Source text was fetched from Sourcify, Etherscan API V2, and explorer scrapes. Proxy implementations were read at the PoC fork block. PoC exploit files themselves are not shipped.

**Labeling.** Two blind LLM-agent passes, merged by intersection, then a v9 audit (automated integrity checks, RPC proxy checks, review of flags, dedup, two-pass relabeling when the category or function set changed). The main DASP label follows the official tag unless that tag's family conflicts with the root cause.

**Uses.** Research and tool evaluation on vulnerable Solidity. Not a substitute for a professional audit of a live protocol, and not a list of still-exploitable contracts (these incidents already happened).

**Distribution.** This GitHub repository is private. Labels, metadata, audit records and documentation are [CC BY 4.0](LICENSE-CC-BY-4.0); scripts are [MIT](LICENSE-MIT); contract source keeps its own SPDX licence. See [LICENSE](LICENSE).

**Maintenance.** Issues and updates go through the repository owner. There is no promised update schedule.

**Ethics and safety.** The samples document historical exploits. Exploit PoCs are not included, only links into the upstream DeFiHackLabs commit. Unlicensed or `UNLICENSED` source remains its authors' copyright and is here for research and vulnerability analysis only.

## Sources, citations and licences

- DeFiHackLabs, commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`, Apache-2.0: https://github.com/SunWeb3Sec/DeFiHackLabs . The PoC exploits are not included; incident names and PoC paths/links are referenced.
- HelayLiu AccessControlVulnerabilities (ACToolBench), commit `a96ad42a1a974b635f9ddecc9025c74f8a9a566f`, MIT: https://github.com/HelayLiu/AccessControlVulnerabilities
- Notion incident classification (thầy Trung): https://web3sec.notion.site/c582b99cd7a84be48d972ca2126a2a1f?v=4671590619bd4b2ab16a15256e4fbba1
- SmartBugs Curated label shape: https://github.com/smartbugs/smartbugs-curated . DASP: https://dasp.co
- External label sets used only for evaluation (not bundled): CyberChainBench (Huang et al., Findings of EMNLP 2026; case data AGPL-3.0), phuclam1908/DeFiHackLabs-dataset `vulnerabilities_notion_marked.json` (no licence file, so not redistributed). See [eval/](eval/).

**Licence (summary).** Labels, metadata, audit records and documentation are [CC BY 4.0](LICENSE-CC-BY-4.0). Scripts under `scripts/` are [MIT](LICENSE-MIT). Contract source files keep the SPDX licence written in each file and are **not** relicensed; unlicensed sources remain their authors' copyright and are included for research. DeFiHackLabs (Apache-2.0) and the other original sources are acknowledged above. The licence map is in [LICENSE](LICENSE).

If you use the dataset, please cite it; a machine-readable record is in [CITATION.cff](CITATION.cff).

> Dương, Chí. 2026. *DeFiHackLabs vulnerable-contract dataset* (v9). https://github.com/ImAno177/defihacklabs-vuln-dataset
