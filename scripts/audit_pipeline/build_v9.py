"""Build the full v9 package (vulnerable v9 + length-matched secure, 1:1, seed 20261126) -> ws6-assemble/pkg_v9."""
import json, csv, shutil, importlib.util, sys, collections, os
from pathlib import Path
ROOT = Path("<workspace>"); A = ROOT/"ws13-audit"
V8 = ROOT/"ws6-assemble/pkg"; VV = ROOT/"ws6-assemble/pkg_v9_vuln"; OUT = ROOT/"ws6-assemble/pkg_v9"
sys.argv = ["x"]
spec = importlib.util.spec_from_file_location("a8", ROOT/"ws6-assemble/assemble_v8.py"); A8 = importlib.util.module_from_spec(spec); spec.loader.exec_module(A8)
V2 = A8.V2
vuln = [json.loads(l) for l in open(VV/"labels_vuln_v9.jsonl")]
old = [json.loads(l) for l in open(V8/"labels.jsonl")]
oldsec = {r["sample_id"]: r for r in old if not r["vulnerable"]}
sel = A8.select_secure([int(r["n_lines"]) for r in vuln], set(), len(vuln))
ids = []
for r in sel:
    sid = ("secure_bccc/" + (r.get("content_sha256") or r["sample_id"].split("/", 1)[-1])) if r.get("from_zip_extra") else r["sample_id"]
    ids.append(sid)
assert len(ids) == len(vuln) and all(i in oldsec for i in ids), "secure selection must be a subset of v8 secure"
keep = set(ids)
secure = [r for r in old if not r["vulnerable"] and r["sample_id"] in keep]   # v8 order
if OUT.exists(): shutil.rmtree(OUT)
shutil.copytree(VV, OUT, symlinks=True)
os.remove(OUT/"labels_vuln_v9.jsonl")
for sid in oldsec:
    if sid not in keep: shutil.rmtree(OUT/oldsec[sid]["source_path"])
NEWCOLS = ["impl_verified_at_fork", "conflict_resolution", "duplicate_addresses", "also_incidents", "audit_status", "audit_reason"]
for r in secure:
    for k in NEWCOLS: r.setdefault(k, [] if k in ("duplicate_addresses", "also_incidents") else None)
    r["audit_status"] = "secure_unchanged"
rows = vuln + secure
# labels.jsonl
with open(OUT/"labels.jsonl", "w") as f:
    for r in rows: f.write(json.dumps(r, ensure_ascii=False) + "\n")
# labels.csv: v8 header + new columns
hdr = next(csv.reader(open(V8/"labels.csv"))) + NEWCOLS
def flat(r):
    o = {}
    for k in hdr:
        v = r.get(k)
        if k in ("vulnerable", "is_proxy", "disagreement_flag", "label_conflict", "adjudicated"): o[k] = "true" if v else "false"
        elif k == "dasp_notion_tag": o[k] = "|".join(v or [])
        elif k in ("duplicate_addresses", "also_incidents"): o[k] = "|".join(v or [])
        elif v is None: o[k] = ""
        elif isinstance(v, (list, dict)): o[k] = json.dumps(v, ensure_ascii=False)
        else: o[k] = v
    return o
with open(OUT/"labels.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=hdr); w.writeheader(); [w.writerow(flat(r)) for r in rows]
# vulnerabilities.json (SmartBugs shape, same keys as v8 + audit columns)
tmpl = json.load(open(V8/"vulnerabilities.json"))[0]
keys = [k for k in tmpl if k not in ("name", "path", "source", "vulnerabilities")] + ["dasp_category", "dasp_rootcause", "impl_verified_at_fork", "audit_status"]
out = []
for r in rows:
    e = {"name": r.get("main_contract") or Path(r.get("main_sol_path") or "unknown").stem, "path": r.get("main_sol_path"),
         "source": A8.source_url(r["subset"], r.get("source_origin")), "vulnerabilities": []}
    for k in keys:
        e[k] = r.get(k) if k != "incident" else (r.get("incident") or r.get("incident_name"))
    if r["vulnerable"]:
        for p, nums in (r.get("lines_map") or {}).items(): e["vulnerabilities"].append({"lines": nums, "category": r["dasp_category"], "path": p})
    out.append(e)
(OUT/"vulnerabilities.json").write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n")
with open(OUT/"evidence.jsonl", "w") as f:
    for r in vuln: f.write(json.dumps({k: r.get(k) for k in ["sample_id", "subset", "evidence_urls", "evidence_quote", "rationale", "poc_path", "poc_calls", "confidence", "line_agreement", "adjudicated"]}, ensure_ascii=False) + "\n")
# excluded.csv: append v9 audit drops
ex = list(csv.DictReader(open(V8/"excluded.csv"))); exf = list(ex[0].keys())
vrows = {r["sample_id"]: r for r in old if r["vulnerable"]}
for a in csv.DictReader(open(A/"audit_log.csv")):
    if a["status"] != "dropped": continue
    r = vrows[a["sample_id"]]
    ex.append(dict(record_kind="v9_audit", reason=a["reason"], subset=r["subset"], sample_id=r["sample_id"], incident_id=r.get("incident") or "", incident_name=r.get("incident_name") or "",
                   chain=r.get("chain") or "", address=r.get("address") or "", date=r.get("date") or "", vuln_type_raw=r.get("vuln_type_raw") or "", verified_status=r.get("verified_status") or "",
                   detail=a["detail"][:900], lab_shard="v9_audit"))
with open(OUT/"excluded.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=exf); w.writeheader(); [w.writerow(x) for x in ex]
shutil.copy(A/"audit_log.csv", OUT/"audit_log.csv")
# stats
C = collections.Counter
inc_rows = {r["incident"] for r in vuln if r["subset"] == "defihacklabs" and r.get("incident")}
inc_also = inc_rows | {i for r in vuln for i in (r.get("also_incidents") or [])}
st = {"samples": len(rows), "vulnerable": len(vuln), "secure": len(secure),
      "by_subset": dict(C(r["subset"] for r in rows)), "by_dasp": dict(C(r["dasp_category"] for r in vuln).most_common()),
      "by_dasp_rootcause": dict(C(r.get("dasp_rootcause") or r["dasp_category"] for r in vuln).most_common()),
      "by_category": dict(C(r["vuln_category"] for r in vuln).most_common()), "by_chain": dict(C(r.get("chain") or "" for r in vuln).most_common()),
      "by_confidence": dict(C(r.get("confidence") for r in vuln)), "label_source_vuln": dict(C(r.get("label_source") for r in vuln)),
      "main_label_source_vuln": dict(C(r.get("main_label_source") for r in vuln)), "label_conflict": sum(bool(r.get("label_conflict")) for r in vuln),
      "conflict_resolution": dict(C(r.get("conflict_resolution") for r in vuln if r.get("label_conflict"))),
      "audit_status_vuln": dict(C(r["audit_status"] for r in vuln)), "impl_verified_at_fork": dict(C(str(r.get("impl_verified_at_fork")) for r in vuln if r.get("is_proxy"))),
      "defihacklabs_incidents_with_own_sample": len(inc_rows), "defihacklabs_incidents_incl_duplicate_code": len(inc_also), "defihacklabs_incidents_total": 915,
      "length_vuln_lines": V2.quantiles([r["n_lines"] for r in vuln]), "length_secure_lines": V2.quantiles([r["n_lines"] for r in secure]),
      "length_vuln_tokens": V2.quantiles([r["n_tokens"] for r in vuln]), "length_secure_tokens": V2.quantiles([r["n_tokens"] for r in secure]),
      "secure_sampling": {"seed": 20261126, "method": "assemble_v8.select_secure (length-matched, BCCC-VulSCs-2023)", "subset_of_v8_secure": True},
      "dasp_notion_tag_counts": dict(C(t for r in vuln for t in (r.get("dasp_notion_tag") or [])).most_common())}
json.dump(st, open(A/"stats_v9.json", "w"), indent=2)
print(json.dumps({k: st[k] for k in ("samples", "vulnerable", "secure", "by_dasp", "label_conflict", "audit_status_vuln", "defihacklabs_incidents_with_own_sample", "defihacklabs_incidents_incl_duplicate_code", "impl_verified_at_fork", "conflict_resolution")}, indent=1))
