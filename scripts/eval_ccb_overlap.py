#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Overlap of this dataset with CyberChainBench (Huang et al., Findings of EMNLP 2026), counts only.
CyberChainBench case data is AGPL-3.0 and is NOT bundled; clone https://github.com/... (see eval/README.md) and pass its cases dir.
usage: eval_ccb_overlap.py <labels/metadata.csv> <CyberChainBench/data/benchmark/cases> > eval/ccb_overlap_summary.md"""
import csv, json, glob, re, sys, collections
meta, cases = sys.argv[1], sys.argv[2]
V = list(csv.DictReader(open(meta)))
idx = collections.defaultdict(list)
for r in V:
    for a in [r["address"]] + re.findall(r"0x[0-9a-fA-F]{40}", r.get("implementation") or "") + re.findall(r"0x[0-9a-fA-F]{40}", r.get("duplicate_addresses") or ""):
        if a: idx[a.lower()].append(r)
C = [json.load(open(f)) for f in sorted(glob.glob(cases + "/*.json"))]
TYPE2DASP = {"access-control": "access_control", "reentrancy": "reentrancy"}
hit = fn = 0; by = collections.Counter(); byhit = collections.Counter(); byfn = collections.Counter(); dasp_ok = collections.Counter(); dasp_n = collections.Counter()
for c in C:
    by[c["type"]] += 1
    m = idx.get((c.get("vulnerable_address") or "").lower(), []) or idx.get((c.get("proxy_address") or "").lower(), [])
    if not m: continue
    hit += 1; byhit[c["type"]] += 1
    fns = set()
    for r in m:
        fns |= {x.lower().split("(")[0] for x in (r["vulnerable_functions"] or "").split("|") if x}
    f = (c.get("function") or "").lower().split("(")[0]
    if f in fns: fn += 1; byfn[c["type"]] += 1
    if c["type"] in TYPE2DASP:
        dasp_n[c["type"]] += 1; dasp_ok[c["type"]] += any(r["dasp_category"] == TYPE2DASP[c["type"]] or TYPE2DASP[c["type"]] in (r.get("dasp_rootcause") or "") for r in m)
print("# CyberChainBench overlap (counts only)\n")
print(f"- CyberChainBench cases: {len(C)}")
print(f"- Cases whose `vulnerable_address` or `proxy_address` is a sample address (or its implementation / a deduplicated twin) here: {hit} ({hit/len(C):.1%})")
print(f"- Of those, CyberChainBench `function` equals one of our `vulnerable_functions`: {fn} ({fn/max(hit,1):.1%})\n")
print("| CCB type | cases | in this dataset | function equal | our DASP (main or root cause) agrees |\n|---|---:|---:|---:|---:|")
for t, n in by.most_common():
    a = f"{dasp_ok[t]}/{dasp_n[t]}" if t in TYPE2DASP else "n/a (no DASP class)"
    print(f"| {t} | {n} | {byhit[t]} | {byfn[t]} | {a} |")
