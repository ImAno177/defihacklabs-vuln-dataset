#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Agreement with the 72 Notion-marked samples of phuclam1908/DeFiHackLabs-dataset (smartbugs_format/vulnerabilities_notion_marked.json).
The reference file has no LICENSE, so it is NOT bundled; pass a local copy (or our cleaned ref72_clean.json built from it).
Compares at function level (the reference marks function declaration lines; we mark root-cause statement lines).
usage: eval_ref72.py <labels/metadata.csv> <ref json> > eval/ref72_summary.md"""
import csv, json, re, sys, collections
CH = {"eth": "ethereum", "bsc": "bsc", "arb": "arbitrum", "opt": "optimism", "poly": "polygon", "avax": "avalanche", "base": "base", "gnosis": "gnosis"}
V = list(csv.DictReader(open(sys.argv[1]))); ref = json.load(open(sys.argv[2]))
idx = collections.defaultdict(list)
for r in V:
    for a in [r["address"]] + re.findall(r"0x[0-9a-fA-F]{40}", r.get("implementation") or "") + re.findall(r"0x[0-9a-fA-F]{40}", r.get("implementation_at_hack") or "") + re.findall(r"0x[0-9a-fA-F]{40}", r.get("duplicate_addresses") or ""):
        if a: idx[(r["chain"], a.lower())].append(r)
n = len(ref); matched = fn_any = cat = 0; rows = []
for e in ref:
    ch = CH.get(e["chain"], e["chain"]); m = idx.get((ch, e["address"].lower()), [])
    rf = {x.strip().lower() for x in re.split(r"[,;|]", e.get("functions") or "") if x.strip()}
    rc = {v["category"] for v in e["vulnerabilities"]}
    if m:
        matched += 1
        ours = {x.lower() for r in m for x in (r["vulnerable_functions"] or "").split("|") if x}
        ok_f = bool(rf & ours); fn_any += ok_f
        ok_c = any(r["dasp_category"] in rc for r in m); cat += ok_c
        rows.append((e["project"], ch, e["address"], m[0]["sample_id"], m[0]["dasp_category"], ok_f, ok_c))
    else:
        rows.append((e["project"], ch, e["address"], "", "", "", ""))
print("# ref72 (Notion-marked) agreement, counts only\n")
print(f"- Reference samples: {n}\n- Matched to a sample here (chain + address, implementation, or deduplicated twin): {matched}")
print(f"- At least one common function name: {fn_any}/{matched}\n- Our main `dasp_category` is one of the reference categories: {cat}/{matched}\n")
print("| project | chain | address | our sample_id | our DASP | function overlap | DASP agrees |\n|---|---|---|---|---|---|---|")
for r in rows: print("| " + " | ".join(str(x) for x in r) + " |")
