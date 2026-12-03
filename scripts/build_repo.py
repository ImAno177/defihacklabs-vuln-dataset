#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Build the GitHub repository tree (vulnerable samples only) from the v10 package.
usage: build_repo.py <pkg dir> <out repo dir>"""
import json, csv, os, re, shutil, sys, glob, collections
PKG, OUT = sys.argv[1].rstrip("/") + "/", sys.argv[2].rstrip("/") + "/"
DHL_COMMIT = "8a2b37f17377c1c7584cfbe63621dbe01200cfaf"; HL_COMMIT = "a96ad42a1a974b635f9ddecc9025c74f8a9a566f"
rows = [json.loads(l) for l in open(PKG + "labels.jsonl")]
V = [r for r in rows if r["vulnerable"]]
def safe(s): return re.sub(r"[^A-Za-z0-9_.\-]+", "_", str(s)).strip("_") or "unknown"
def place(r):
    name = safe(r.get("main_contract") or "Contract")
    if r["subset"] == "ac_code4rena":
        contest, finding = r["sample_id"].split("/", 1)[1].split("__")
        return f"contracts/code4rena/{safe(contest)}", f"{safe(finding)}_{name}"
    inc = r.get("incident") or ("cve_access_control" if r["subset"] == "ac_cve_extra" else "unknown_incident")
    return f"contracts/{safe(r['chain'])}/{safe(inc)}", f"{r['address'].lower()}_{name}"
used = set(); out_meta = []; vulns = []
for r in V:
    d, stem = place(r)
    sc = PKG + r["source_path"] + "/source_code/"
    sols = sorted(glob.glob(sc + "**/*.sol", recursive=True, include_hidden=True))
    single = len(sols) == 1 and len(r["lines_map"]) == 1
    if single:
        rel_src = os.path.relpath(sols[0], sc)
        dest = f"{d}/{stem}.sol"; assert dest not in used, dest; used.add(dest)
        os.makedirs(OUT + d, exist_ok=True); shutil.copyfile(sols[0], OUT + dest)
        if os.path.exists(sc + "config.json"): shutil.copyfile(sc + "config.json", OUT + f"{d}/{stem}.config.json")
        fmap = {rel_src: dest}; main = dest; repo_path = dest
    else:
        dest = f"{d}/{stem}"; assert dest not in used, dest; used.add(dest)
        shutil.copytree(sc, OUT + dest)
        fmap = {os.path.relpath(f, sc): f"{dest}/{os.path.relpath(f, sc)}" for f in sols}
        main = f"{dest}/" + os.path.relpath(PKG + r["main_sol_path"], sc); repo_path = dest
    vl = []
    for f, nums in r["lines_map"].items():
        assert f in fmap, (r["sample_id"], f)
        vl.append({"lines": nums, "category": r["dasp_category"], "path": fmap[f]})
    poc = [x.strip() for x in (r.get("poc_path") or "").split("|") if x.strip()]
    poc_urls = [f"https://github.com/SunWeb3Sec/DeFiHackLabs/blob/{DHL_COMMIT}/{p}" for p in poc]
    src_urls = list(dict.fromkeys(poc_urls + (r.get("evidence_urls") or [])))
    e = {"name": r.get("main_contract"), "path": main,
         "source": (f"https://github.com/HelayLiu/AccessControlVulnerabilities/tree/{HL_COMMIT}" if r["subset"].startswith("ac_") else f"https://github.com/SunWeb3Sec/DeFiHackLabs/tree/{DHL_COMMIT}"),
         "vulnerabilities": vl, "sample_id": r["sample_id"], "subset": r["subset"], "chain": r.get("chain"), "address": r.get("address"),
         "incident": r.get("incident"), "date": r.get("date"), "dasp_category": r["dasp_category"], "vuln_category": r.get("vuln_category"), "vuln_type": r.get("vuln_type"),
         "vulnerable_functions": r.get("vulnerable_functions"), "is_proxy": bool(r.get("is_proxy")), "implementation_at_hack": r.get("implementation_at_hack"),
         "label_conflict": bool(r.get("label_conflict")), "audit_status": r.get("audit_status")}
    vulns.append(e)
    m = {k: r.get(k) for k in r if k not in ("lines_map", "source_path", "main_sol_path", "vulnerable", "lab_shard")}
    m.update(repo_path=repo_path, main_file=main, lines="; ".join(f"{fmap[f]}:{','.join(map(str, n))}" for f, n in r["lines_map"].items()), sources=src_urls)
    out_meta.append(m)
os.makedirs(OUT + "labels", exist_ok=True)
json.dump(vulns, open(OUT + "labels/vulnerabilities.json", "w"), indent=2, ensure_ascii=False)
first = ["sample_id", "subset", "chain", "address", "incident", "incident_name", "date", "repo_path", "main_file", "main_contract", "lines", "vulnerable_function", "vulnerable_functions",
         "dasp_category", "vuln_category", "vuln_type", "vuln_type_raw", "vuln_type_notion", "vuln_type_readme", "dasp_notion_tag", "dasp_notion_tag_source",
         "vuln_type_rootcause", "vuln_category_rootcause", "dasp_rootcause", "label_conflict", "conflict_resolution", "conflict_note", "main_label_source", "label_source",
         "label_provenance", "human_corroborated", "ref72_match", "ref72_function_agree", "ref148_match", "ref148_function_agree", "ref266_match", "ref266_function_agree", "ccb_match", "ccb_function_agree", "dasp_thay_repo",
         "poc_path", "poc_trace_status", "poc_trace_check", "trace_entry_functions", "poc_trace_note",
         "is_proxy", "implementation", "implementation_at_hack", "impl_verified_at_fork", "compiler", "source_origin", "duplicate_addresses", "also_incidents",
         "audit_status", "audit_reason", "confidence", "line_agreement", "rationale", "sources"]
rest = sorted({k for m in out_meta for k in m} - set(first))
with open(OUT + "labels/metadata.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=first + rest); w.writeheader()
    for m in out_meta:
        w.writerow({k: ("|".join(map(str, v)) if isinstance(v, list) and k in ("dasp_notion_tag", "sources", "duplicate_addresses", "also_incidents", "vulnerable_functions", "trace_entry_functions", "evidence_urls", "poc_calls", "label_provenance", "dasp_thay_repo", "ref_aliases", "ref_category_disagree") else
                        json.dumps(v, ensure_ascii=False) if isinstance(v, (list, dict)) else ("true" if v is True else "false" if v is False else "" if v is None else v)) for k, v in m.items()})
print("samples", len(V), "single-file", sum(1 for e in vulns if e["path"].endswith(".sol") and e["path"].count("/") == 3), "dirs", len(used))
