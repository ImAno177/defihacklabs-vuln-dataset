#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Copy each row's DeFiHackLabs PoC into poc/<incident>/ and fill repo_poc_path in labels/metadata.csv.
usage: link_pocs.py <DeFiHackLabs checkout at the pinned commit>"""
import csv, os, shutil, sys
DHL = sys.argv[1].rstrip("/") + "/"; M = "labels/metadata.csv"
rows = list(csv.DictReader(open(M, encoding="utf-8"))); cols = list(rows[0].keys())
if "repo_poc_path" not in cols: cols.insert(cols.index("poc_path") + 1, "repo_poc_path")
for r in rows:
    if r.get("repo_poc_path") or not r["poc_path"] or not r["incident"]: r.setdefault("repo_poc_path", ""); continue
    out = []
    for p in [x.strip() for x in r["poc_path"].split("|") if x.strip()]:
        dest = f"poc/{r['incident']}/{os.path.basename(p)}"
        if os.path.exists(dest) and open(dest, "rb").read() != open(DHL + p, "rb").read():
            dest = f"poc/{r['incident']}/{p.split('/')[-2]}_{os.path.basename(p)}"
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        if not os.path.exists(dest): shutil.copyfile(DHL + p, dest)
        out.append(dest)
    r["repo_poc_path"] = " | ".join(out)
with open(M, "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=cols); w.writeheader(); w.writerows(rows)
print("rows with repo_poc_path:", sum(1 for r in rows if r["repo_poc_path"]))
