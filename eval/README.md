# eval/

Agreement between these labels and two external label sets. This folder stores only counts and public contract addresses. The external label files are not redistributed (licences below).

| file | what |
|---|---|
| `ccb_overlap_summary.md` | CyberChainBench (Huang et al., Findings of EMNLP 2026; case data AGPL-3.0). Address overlap and function agreement. Built by `scripts/eval_ccb_overlap.py labels/metadata.csv <CyberChainBench>/data/benchmark/cases`. |
| `ref72_summary.md` | phuclam1908/DeFiHackLabs-dataset `vulnerabilities_notion_marked.json` (72 Notion-marked samples; no licence file, so not bundled). Built by `scripts/eval_ref72.py labels/metadata.csv <path to vulnerabilities_notion_marked.json>`. |
| `ref72_crosscheck_v7_report.md` | The earlier hand-read cross-check of the same 72 samples against v7, which led to the v8 changes (kept for history; the per-sample CSV and scripts it mentions lived in the working folder and are not part of this repo). |

- The reference sets label a function declaration line (ref72) or a function name (CyberChainBench). This dataset labels root-cause statement lines, so comparisons are at function level.
- A DASP disagreement is not always an error. Tag-based sets map, for example, "Miscalculation" to arithmetic. Here the main label follows the official tag unless it conflicts with the root cause. See the README.
