#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Validate the repository: labels <-> files <-> metadata. Exit code 1 on any error.
Optional deeper check (lines inside a named function, labeled functions defined) when `tree_sitter` and
`tree_sitter_solidity` are installed:  pip install tree-sitter tree-sitter-solidity
usage: python scripts/validate.py
The script locates the repository root from its own path, so it can be run from
any working directory. Optional function-scope checks need the packages in requirements.txt."""
import csv, json, os, re, sys, collections
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def rp(*parts):
    a = os.path.join(*parts) if parts else ""
    return a if os.path.isabs(a) else os.path.join(ROOT, a)
DASP = {"reentrancy", "access_control", "arithmetic", "unchecked_low_level_calls", "denial_of_service", "bad_randomness", "front_running", "time_manipulation", "short_addresses", "other"}
try:
    import tree_sitter_solidity as tss, tree_sitter as ts
    P = ts.Parser(ts.Language(tss.language()))
except Exception:
    P = None
FN = {"function_definition", "modifier_definition", "constructor_definition", "fallback_receive_definition"}
def parse(path):
    b = open(path, "rb").read(); lines = [x.rstrip("\r") for x in b.decode("utf-8", "replace").split("\n")]
    if not P: return lines, None, None
    t = P.parse(b); spans = []; code = set(); st = [t.root_node]
    while st:
        n = st.pop()
        if n.child_count == 0 and n.type != "comment":
            code.update(range(n.start_point[0] + 1, n.end_point[0] + 2))
        if n.type in FN: spans.append((n.start_point[0] + 1, n.end_point[0] + 1))
        st.extend(n.children)
    return lines, spans, code
err = []; warn = []
V = json.load(open(rp("labels/vulnerabilities.json"))); M = list(csv.DictReader(open(rp("labels/metadata.csv"), encoding="utf-8")))
ids = [e["sample_id"] for e in V]; MP = {m["sample_id"]: m for m in M}
if len(ids) != len(set(ids)): err.append("duplicate sample_id in vulnerabilities.json")
if set(ids) != {m["sample_id"] for m in M}: err.append("metadata.csv and vulnerabilities.json sample sets differ")
seen_addr = collections.Counter((e["chain"], (e["address"] or "").lower()) for e in V if e["address"])
for k, c in seen_addr.items():
    if c > 1: err.append(f"duplicate chain+address {k}")
for e in V:
    s = e["sample_id"]
    if not os.path.isfile(rp(e["path"])): err.append(f"{s}: main file missing {e['path']}")
    if not e["vulnerabilities"]: err.append(f"{s}: no vulnerabilities")
    if not e.get("vulnerable_functions"): err.append(f"{s}: no vulnerable_functions")
    root = MP[s]["repo_path"]
    for v in e["vulnerabilities"]:
        if v["category"] not in DASP: err.append(f"{s}: bad category {v['category']}")
        if not os.path.isfile(rp(v["path"])): err.append(f"{s}: file missing {v['path']}"); continue
        if not (v["path"] == root or v["path"].startswith(root + "/")): err.append(f"{s}: labeled file outside sample {v['path']}")
        L, spans, code = parse(rp(v["path"]))
        if not v["lines"]: err.append(f"{s}: empty lines for {v['path']}")
        for n in v["lines"]:
            if not 1 <= n <= len(L): err.append(f"{s}: line {n} out of range in {v['path']}"); continue
            if not L[n - 1].strip(): err.append(f"{s}: line {n} blank in {v['path']}")
            if code is not None and n not in code: err.append(f"{s}: line {n} is a comment in {v['path']}")
            if spans is not None and not any(a <= n <= b for a, b in spans): err.append(f"{s}: line {n} outside any function in {v['path']}")
    files = [rp(root)] if os.path.isfile(rp(root)) else [os.path.join(dp, f) for dp, _, fs in os.walk(rp(root)) for f in fs if f.endswith(".sol")]
    txt = "\n".join(open(f, encoding="utf-8", errors="replace").read() for f in files)
    for fn in e["vulnerable_functions"]:
        if fn in ("constructor", "fallback", "receive"): continue
        if not re.search(r"\b(function|modifier)\s+" + re.escape(fn) + r"\s*\(", txt): err.append(f"{s}: function {fn} not found in source")
for sid, m in MP.items():
    for pth in (m.get("repo_poc_path") or "").split(" | "):
        pth = pth.strip()
        if pth and not os.path.isfile(rp(pth)):
            err.append(f"{sid}: repo_poc_path missing {pth}")
c = collections.Counter(e["dasp_category"] for e in V)
print(f"samples {len(V)}; DASP {dict(c.most_common())}; tree-sitter checks {'on' if P else 'off (pip install tree-sitter tree-sitter-solidity)'}")
for x in err[:50]: print("ERROR", x)
print(f"{len(err)} errors")
sys.exit(1 if err else 0)
