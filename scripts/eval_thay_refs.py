#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Agreement with the three label files of phuclam1908/DeFiHackLabs-dataset (thầy Trung's reference), counts only.
The reference repo has no LICENSE, so nothing from it is bundled; pass a local clone.
Files: smartbugs_format/vulnerabilities_notion_marked.json (72), vulnerabilities_high_confidence.json (148), vulnerabilities.json (266).
A reference entry matches a sample by chain + address, implementation, deduplicated twin (`duplicate_addresses`) or `ref_aliases` (same incident, same function).
usage: eval_thay_refs.py <labels/metadata.csv> <labels/excluded.csv> <reference repo> > eval/thay_refs_summary.md"""
import csv, json, re, sys, collections
CH = {"eth": "ethereum", "arb": "arbitrum", "opt": "optimism", "poly": "polygon", "avax": "avalanche", "ftm": "fantom"}
M = list(csv.DictReader(open(sys.argv[1], encoding="utf-8"))); X = list(csv.DictReader(open(sys.argv[2], encoding="utf-8"))); R = sys.argv[3].rstrip("/") + "/smartbugs_format/"
idx = collections.defaultdict(list)
for r in M:
    ks = {(r["chain"], a.lower()) for a in re.findall(r"0x[0-9a-fA-F]{40}", " ".join([r["address"], r["implementation"], r["implementation_at_hack"]]))}
    for d in filter(None, r["duplicate_addresses"].split("|")): c, _, a = d.rpartition(":"); ks.add((c, a.lower()))
    for d in filter(None, r.get("ref_aliases", "").split("|")): c, _, a = d.rpartition("@"); ks.add((c, a.lower()))
    for k in ks: idx[k].append(r)
xr = {(x["chain"], x["address"]): x for x in X if x["stage"].startswith("v10")}
full = {e["name"]: e for e in json.load(open(R + "vulnerabilities.json"))}
fn = lambda s: {x.strip().lower().split("(")[0] for x in re.split(r"[,;|]", s or "") if x.strip()}
print("# Agreement with thầy's reference files (counts only)\n")
print("| file | entries | matched | function overlap | main DASP in reference categories |\n|---|---:|---:|---:|---:|")
rows = []
for name, label in [("vulnerabilities_notion_marked", "notion_marked (72)"), ("vulnerabilities_high_confidence", "high_confidence (148)"), ("vulnerabilities", "all (266)")]:
    n = hit = f_ok = c_ok = 0
    for e in json.load(open(R + name + ".json")):
        c, a = e["name"][:-4].split("_", 1); e = dict(full.get(e["name"], {}), **e); k = (CH.get(c, c), a.lower()); n += 1
        m = idx.get(k, []); cats = {v["category"] for v in e["vulnerabilities"]}
        if m:
            hit += 1; ok_f = any(fn(e.get("functions")) & fn(r["vulnerable_functions"]) for r in m); f_ok += ok_f; ok_c = any(r["dasp_category"] in cats for r in m); c_ok += ok_c
        if name == "vulnerabilities":
            x = xr.get(k)
            rows.append((e.get("project"), k[0], k[1], "/".join(sorted(cats)), m[0]["sample_id"] if m else "", (x["reason"] if x else "") if not m else ""))
    print(f"| {label} | {n} | {hit} | {f_ok}/{hit} | {c_ok}/{hit} |")
print("\nNot matched (reason from `labels/excluded.csv`):\n\n| project | chain | address | reference category | reason |\n|---|---|---|---|---|")
for p, c, a, cat, sid, why in rows:
    if not sid: print(f"| {p} | {c} | {a} | {cat} | {why} |")
