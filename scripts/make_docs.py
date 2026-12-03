#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Write AUDIT.md and stats.md from the repo tables. usage: make_docs.py <repo> <audit_section.md>"""
import csv, json, sys, collections
R = sys.argv[1].rstrip("/") + "/"
M = list(csv.DictReader(open(R + "labels/metadata.csv", encoding="utf-8")))
A = list(csv.DictReader(open(R + "audit/audit_log.csv", encoding="utf-8")))
C = collections.Counter
def tbl(rows, cols):
    out = ["| " + " | ".join(cols) + " |", "|" + "---|" * len(cols)]
    for r in rows: out.append("| " + " | ".join(str(r.get(c, "")).replace("|", "/").replace("\n", " ") for c in cols) + " |")
    return "\n".join(out)
sec = open(sys.argv[2]).read().replace("## Audit (v9)", "# Audit (v9)", 1).replace("`audit_log.csv`", "[`audit/audit_log.csv`](audit/audit_log.csv)")
st = C(a["status"] for a in A)
md = [sec, "", "## Status counts (800 v8 rows + 2 added)", "", tbl([{"status": k, "rows": v} for k, v in st.most_common()], ["status", "rows"]), ""]
for status in ("fixed", "dropped", "added"):
    rows = [dict(a, detail=a["detail"][:420] + ("…" if len(a["detail"]) > 420 else "")) for a in A if a["status"] == status]
    md += [f"## {status.capitalize()} rows ({len(rows)})", "", tbl(rows, ["sample_id", "reason", "detail"]), ""]
conf = [m for m in M if m["label_conflict"] == "true"]
md += ["## Remaining `label_conflict` rows (%d)" % len(conf), "", "Main label = root cause on these rows (official Notion/README type kept in `vuln_type_raw` / `vuln_type_notion`). `conflict_resolution` is the review outcome.", "",
       tbl(conf, ["sample_id", "vuln_type_notion", "vuln_type_rootcause", "dasp_category", "conflict_resolution"]), ""]
md += ["## Files", "", "- `audit/audit_log.csv`: one row per v8 vulnerable row (+ added rows): status, reason, detail, automated-check flags before the audit.",
       "- `audit/integrity_v8_before.json`, `audit/integrity_v9_after.json`: per-row output of `scripts/audit_pipeline/integrity.py` on v8 and on this release.",
       "- `audit/proxy_check_rpc.csv`: implementation live at the PoC fork block for the 93 v8 proxy rows (RPC slot reads).",
       "- `audit/agent_records/review_records.jsonl`, `dedup_records.jsonl`: the review agents' records (verdict, reason, explanation, evidence, proposed fix).",
       "- `audit/two_pass/p1|p2/`: blind relabeling batches and records; `audit/prompts/`: the exact prompts.",
       "- `audit/audit_decisions.json`: the merged decision per item as applied by `scripts/audit_pipeline/apply_audit.py`.", ""]
open(R + "AUDIT.md", "w").write("\n".join(md))
V = M
q = lambda xs: (min(xs), sorted(xs)[len(xs)//2], max(xs))
s = ["# Stats (v9, vulnerable samples only)", "", f"- Samples: {len(V)}", ""]
for title, key in [("By subset", "subset"), ("By chain", "chain"), ("DASP (main label)", "dasp_category"), ("DASP (root cause)", "dasp_rootcause"), ("Fine category", "vuln_category"),
                   ("Main label source", "main_label_source"), ("Confidence", "confidence"), ("Line agreement (p1 vs p2)", "line_agreement"), ("Audit status", "audit_status"), ("Proxy implementation check", "impl_verified_at_fork")]:
    c = C((m.get(key) or "(none)") for m in V if key != "impl_verified_at_fork" or m["is_proxy"] == "true")
    s += [f"## {title}", "", tbl([{"value": k, "rows": v} for k, v in c.most_common()], ["value", "rows"]), ""]
tags = C(t for m in V for t in (m["dasp_notion_tag"].split("|") if m["dasp_notion_tag"] else []))
s += ["## `dasp_notion_tag` counts (a row can have several)", "", tbl([{"tag": k, "rows": v} for k, v in tags.most_common()], ["tag", "rows"]), ""]
nl = [int(m["n_lines"]) for m in V]; nf = [int(m["num_sol_files"]) for m in V]; lab = [len(m["lines"].split(";")) for m in V]
nlines = [sum(len(p.rsplit(":", 1)[1].split(",")) for p in m["lines"].split("; ")) for m in V]
s += ["## Size", "", f"- Lines of Solidity per sample (min / median / max): {q(nl)}", f"- .sol files per sample (min / median / max): {q(nf)}",
      f"- Labeled lines per sample (min / median / max): {q(nlines)}", f"- Samples with labels in more than one file: {sum(1 for x in lab if x > 1)}",
      f"- Rows with `label_conflict`: {sum(m['label_conflict'] == 'true' for m in V)}", f"- DeFiHackLabs incidents with their own sample: {len({m['incident'] for m in V if m['incident']})}", ""]
open(R + "stats.md", "w").write("\n".join(s))
print("ok")
