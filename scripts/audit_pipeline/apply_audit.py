"""Apply the v9 audit decisions to a copy of the v8 package (pkg -> pkg_v9_vuln, vulnerable rows only).
Inputs: integrity.json, proxy_check.json, ws13-review/reviews_r*.jsonl, ws13-dedup/reviews_d*.jsonl, ws13-relabel-p1/p2 labels_b00{0,1,2}.jsonl.
Writes pkg_v9_vuln/{labels.jsonl, audit_log.csv, audit_decisions.json}; secure side handled by build_v9.py."""
import json, csv, glob, os, re, shutil, importlib.util, sys, collections
from pathlib import Path
ROOT = Path("<workspace>"); A = ROOT/"ws13-audit"
SRC = ROOT/"ws6-assemble/pkg"; OUT = ROOT/"ws6-assemble/pkg_v9_vuln"
sys.argv = ["x"]
spec = importlib.util.spec_from_file_location("v2", ROOT/"ws5-labeled-dataset/build_dataset.py"); V2 = importlib.util.module_from_spec(spec); spec.loader.exec_module(V2)
spec = importlib.util.spec_from_file_location("a8", ROOT/"ws6-assemble/assemble_v8.py"); A8 = importlib.util.module_from_spec(spec); spec.loader.exec_module(A8)
DASP = {"reentrancy","access_control","arithmetic","unchecked_low_level_calls","denial_of_service","bad_randomness","front_running","time_manipulation","short_addresses","other"}
rows_all = [json.loads(l) for l in open(SRC/"labels.jsonl")]
V = {r["sample_id"]: r for r in rows_all if r["vulnerable"]}
order = [r["sample_id"] for r in rows_all if r["vulnerable"]]
integ = {o["sample_id"]: o for o in json.load(open(A/"integrity.json"))}
proxy = {r["sample_id"]: r for r in json.load(open(A/"proxy_check.json"))}
reviews = {json.loads(l)["sample_id"]: json.loads(l) for f in sorted(glob.glob(str(ROOT/"ws13-review/reviews_r*.jsonl"))) for l in open(f) if l.strip()}
dedup = [json.loads(l) for f in sorted(glob.glob(str(ROOT/"ws13-dedup/reviews_d*.jsonl"))) for l in open(f) if l.strip()]
def passes(b):
    out = {}
    for p in ("p1", "p2"):
        for l in open(ROOT/f"ws13-relabel-{p}/labels_{b}.jsonl"):
            if l.strip():
                r = json.loads(l); out.setdefault(r["sample_id"].lower(), {})[p] = r
    return out
TP = {}
for b in ("b000", "b001", "b002"): TP.update(passes(b))
ADDR2SID = {}
for s in V: ADDR2SID[s.split("/", 1)[1].lower()] = s
def tp_key(sid): return "defihacklabs/" + sid.split("/", 1)[1].lower()

audit = {s: {"sample_id": s, "status": "ok", "reasons": [], "notes": [], "checks": []} for s in order}
def note(s, status=None, reason=None, n=None):
    a = audit[s]
    if status == "dropped" or (status == "fixed" and a["status"] == "ok"): a["status"] = status
    if reason and reason not in a["reasons"]: a["reasons"].append(reason)
    if n: a["notes"].append(n)

for s, o in integ.items():
    a = audit[s]
    a["checks"] = o["issues"] + o["warns"]

# ---------- merge helpers ----------
def merge_two(p1, p2):
    """both passes labeled -> merged label or None (+reason)"""
    e1 = p1.get("status") == "excluded"; e2 = p2.get("status") == "excluded"
    if e1 and e2: return None, f"both_excluded:{p1.get('reason')}/{p2.get('reason')}"
    if e1 or e2: return None, f"pass_disagreement_excluded:p1={p1.get('reason') or 'label'};p2={p2.get('reason') or 'label'}"
    if p1["dasp_category"] != p2["dasp_category"]: return None, f"dasp_disagreement:{p1['dasp_category']}/{p2['dasp_category']}"
    files = set(p1["lines"]) | set(p2["lines"]); inter = {}; union = {}
    for f in files:
        a1 = set(p1["lines"].get(f, [])); a2 = set(p2["lines"].get(f, []))
        if a1 & a2: inter[f] = sorted(a1 & a2)
        if a1 | a2: union[f] = sorted(a1 | a2)
    lines, agree = (inter, "intersection") if inter else (union, "union")
    if inter == union: agree = "exact"
    f1, f2 = p1["vulnerable_functions"], p2["vulnerable_functions"]
    fns = [f for f in f1 if f in f2] or list(dict.fromkeys(f1 + f2))
    rank = {"high": 2, "medium": 1, "low": 0}
    best = p1 if rank.get(p1.get("confidence"), 0) >= rank.get(p2.get("confidence"), 0) else p2
    return dict(dasp=p1["dasp_category"], vuln_type=p1["vuln_type"], alt_vuln_type=p2["vuln_type"], lines=lines, functions=fns,
                fns_union=list(dict.fromkeys(f1 + f2)), line_agreement=agree, rationale=best.get("rationale"), evidence_urls=list(dict.fromkeys((p1.get("evidence_urls") or []) + (p2.get("evidence_urls") or []))),
                evidence_quote=best.get("evidence_quote"), poc_calls=best.get("poc_calls") or [], confidence=min(p1.get("confidence"), p2.get("confidence"), key=lambda c: rank.get(c, 0))), None

def apply_rootcause(r, m, how):
    norm = V2.normalize(m["vuln_type"])
    root_type = norm.get("vuln_type") or m["vuln_type"]
    root_cat = norm.get("vuln_category") or "other"
    if root_cat == "other" and m["dasp"] != "other": root_cat = m["dasp"]
    root_dasp = m["dasp"]
    if r.get("label_conflict"):
        off = V2.normalize(r.get("vuln_type_raw") or "")
        off = dict(vuln_type=off.get("vuln_type"), vuln_category=off.get("vuln_category"), dasp=off.get("dasp_category") or "other")
    else:
        off = dict(vuln_type=r["vuln_type"], vuln_category=r["vuln_category"], dasp=r["dasp_category"])
    conflict = A8.families_conflict(off["vuln_category"], off["dasp"], root_cat, root_dasp)
    old = (r["dasp_category"], r.get("dasp_rootcause"), json.dumps(r["lines_map"], sort_keys=True), r["vulnerable_functions"])
    r["vuln_type_rootcause"], r["vuln_category_rootcause"], r["dasp_rootcause"] = root_type, root_cat, root_dasp
    if conflict:
        r["vuln_type"], r["vuln_category"], r["dasp_category"], r["main_label_source"] = root_type, root_cat, root_dasp, "rootcause"
        r["alt_label_raw"] = root_type
    else:
        r["vuln_type"], r["vuln_category"], r["dasp_category"] = off["vuln_type"], off["vuln_category"], off["dasp"]
        r["main_label_source"] = r.get("label_source") if r.get("label_source") in ("notion", "defihacklabs_readme", "professor_csv") else r.get("main_label_source")
    r["label_conflict"] = bool(conflict)
    r["lines_map"] = m["lines"]; r["vulnerable_functions"] = m["functions"]
    r["line_agreement"] = m["line_agreement"]; r["rationale"] = m["rationale"]; r["evidence_quote"] = m["evidence_quote"]
    r["evidence_urls"] = list(dict.fromkeys((r.get("evidence_urls") or []) + m["evidence_urls"]))
    r["poc_calls"] = m["poc_calls"]; r["confidence"] = m["confidence"]; r["adjudicated"] = False
    r["disagreement_flag"] = m["vuln_type"] != m["alt_vuln_type"]
    r["disagreement_note"] = f"v9 audit two-pass ({how}); p1 vuln_type={m['vuln_type']}, p2 vuln_type={m['alt_vuln_type']}"
    r["lab_shard"] = "v9_audit"
    new = (r["dasp_category"], r["dasp_rootcause"], json.dumps(r["lines_map"], sort_keys=True), r["vulnerable_functions"])
    return old, new

def replace_source(r, ddir):
    """copy refetched hack-time source into pkg_v9 sample folder"""
    dst = OUT/r["source_path"]/"source_code"
    shutil.rmtree(dst); shutil.copytree(ddir, dst)
    cfg = json.load(open(dst/"config.json"))
    r["implementation_at_hack"] = cfg.get("implementation_at_hack") or None
    r["implementation"] = cfg.get("implementation_at_hack") or cfg.get("Implementation") or r.get("implementation")
    r["compiler"] = cfg.get("CompilerVersion") or r.get("compiler"); r["main_contract"] = cfg.get("ContractName") or r.get("main_contract")
    r["source_origin"] = cfg.get("source_origin") or "etherscan_v2"
    met = V2.project_metrics(dst); r["n_lines"], r["n_tokens"], r["num_sol_files"] = met["lines"], met["tokens"], met["files"]

# ---------- build ----------
if OUT.exists(): shutil.rmtree(OUT)
shutil.copytree(SRC, OUT, symlinks=True)
decisions = []
drop = {}   # sid -> reason

# 1) proxy implementation mismatches (b000)
for s in ["defihacklabs/bsc@0x6b869795937dd2b6f4e03d5a0ffd07a8ad8c095b", "defihacklabs/bsc@0xd990094a611c3de34664dd3664ebf979a1230fc1",
          "defihacklabs/ethereum@0x35d8949372d46b7a3d5a56006ae77b215fc69bc0", "defihacklabs/ethereum@0x9a15bb3a8fec8d0d810691bafe36f6e5d42360f7"]:
    px = proxy[s]; tp = TP[tp_key(s)]
    m, why = merge_two(tp["p1"], tp["p2"])
    msg = f"recorded impl {px['recorded_impl_at_hack'] or px['recorded_impl']} != live impl {px['rpc_impl_at_fork']} at PoC fork block {px['fork_block']}; source re-fetched"
    if m is None:
        drop[s] = "proxy_impl_mismatch->" + why
        note(s, "dropped", "not_hack_time_source", msg + f"; two-pass blind relabel on hack-time impl: {why} ({tp['p1'].get('note') or tp['p1'].get('rationale') or ''})"[:600])
    else:
        r = V[s]; replace_source(r, A/f"refetch/data/{s.split('/',1)[1]}/source_code")
        old, new = apply_rootcause(r, m, "hack-time implementation"); r["impl_verified_at_fork"] = "rpc_refetched_at_fork"
        note(s, "fixed", "relabel_hack_time_source", msg + f"; two-pass blind relabel agreed dasp={m['dasp']}; {old} -> {new}")
    decisions.append(dict(kind="proxy_mismatch", sample_id=s, merged=m, why=why))

# 2) review records (integrity / conflict / proxy_verify)
TWO_PASS_OVERRIDE = {"ac_helayliu/ethereum@0xc9f27a50f82571c1c8423a42970613b8dbda14ef"}
for s, rv in reviews.items():
    kinds = rv["review_kinds"]
    if rv["verdict"] == "drop":
        drop[s] = rv["reason"]; note(s, "dropped", rv["reason"], rv["explanation"])
    elif rv["verdict"] == "fix" and s not in TWO_PASS_OVERRIDE:
        r = V[s]; fx = rv["fix"]; ch = []
        if "lines" in fx: ch.append(f"lines {json.dumps(r['lines_map'])} -> {json.dumps(fx['lines'])}"); r["lines_map"] = fx["lines"]
        if "vulnerable_functions" in fx:
            fns = ["fallback" if f in ("function", "") else f for f in fx["vulnerable_functions"]]
            ch.append(f"functions {r['vulnerable_functions']} -> {fns}"); r["vulnerable_functions"] = fns
        if fx.get("rationale"): r["rationale"] = fx["rationale"]
        for k in ("dasp_category", "vuln_type"):
            if k in fx: raise SystemExit(f"category fix without two-pass: {s}")
        note(s, "fixed", rv["reason"], "; ".join(ch) + " | " + rv["explanation"])
    else:
        note(s, None, None, f"review({'+'.join(kinds)}): {rv['verdict']} {rv['reason']}: {rv['explanation']}")
    if "label_conflict" in kinds: V[s]["conflict_resolution"] = rv.get("conflict_side")
    if "proxy_verify" in kinds and rv.get("proxy"):
        V[s]["impl_verified_at_fork"] = "agy_rpc:" + ("match" if rv["proxy"].get("recorded_source_is_hack_time") is True else str(rv["proxy"].get("recorded_source_is_hack_time")))
    decisions.append(dict(kind="review", sample_id=s, record=rv))

# 3) Visor (review fix -> two-pass b001)
s = "ac_helayliu/ethereum@0xc9f27a50f82571c1c8423a42970613b8dbda14ef"
tp = TP["defihacklabs/ethereum@0xc9f27a50f82571c1c8423a42970613b8dbda14ef"]; m, why = merge_two(tp["p1"], tp["p2"])
assert m, why
old, new = apply_rootcause(V[s], m, "label_conflict recheck"); V[s]["conflict_resolution"] = reviews[s].get("conflict_side")
note(s, "fixed", "wrong_category", f"review: {reviews[s]['explanation'][:300]}; two-pass blind agreed dasp={m['dasp']}; {old} -> {new}")

# 4) duplicate groups
for g in dedup:
    keep = g["canonical_sample_id"]; drops = g["drop_sample_ids"]
    members = [m["sample_id"] for m in next(x for x in json.load(open(A/"dup_groups.json")) if x["sample_id"] == g["sample_id"])["members"]]
    assert keep in members and set(drops) | {keep} == set(members), g["sample_id"]
    for d in drops:
        if d in drop: continue
        drop[d] = f"duplicate_of:{keep}"; note(d, "dropped", "duplicate", f"{g['sample_id']}: identical labeled source as {keep} ({V[keep]['incident']}); {g['explanation'][:300]}")
    also = sorted({V[d]["incident"] for d in drops if V[d]["incident"] != V[keep]["incident"]})
    V[keep]["duplicate_addresses"] = sorted({f"{V[d]['chain']}:{V[d]['address']}" for d in drops})
    if also: V[keep]["also_incidents"] = also
    if g["verdict"] == "fix":
        tk = tp_key(keep)
        if tk in TP and "p1" in TP[tk] and "p2" in TP[tk]:
            m, why = merge_two(TP[tk]["p1"], TP[tk]["p2"]); assert m, (keep, why)
            old, new = apply_rootcause(V[keep], m, "duplicate-group canonical")
            note(keep, "fixed", "duplicate_group_relabel", f"{g['sample_id']} canonical; dedup reviewer flagged label ({g['reason']}); two-pass blind agreed dasp={m['dasp']}; {old} -> {new}")
        else: raise SystemExit(f"fix without two-pass {keep}")
    else:
        note(keep, None, None, f"{g['sample_id']} canonical (kept); dropped {len(drops)} identical member(s)")
    decisions.append(dict(kind="dedup", group=g))

# 5) PresaleV5: impl-address row duplicates the relabeled proxy row (same hack-time source)
s_impl = "defihacklabs/ethereum@0x09c135aacd4a82b08890e930dfdc3143b4578d45"; s_px = "defihacklabs/ethereum@0x9a15bb3a8fec8d0d810691bafe36f6e5d42360f7"
drop[s_impl] = f"duplicate_of:{s_px}"; note(s_impl, "dropped", "duplicate", f"same PresaleV2.sol source as the proxy row {s_px} (PoC 'Vulnerable Contract'), which now carries the hack-time implementation")
V[s_px]["duplicate_addresses"] = ["ethereum:" + s_impl.split("@")[1]]

# 6) new rows for incidents whose recorded contract was not the bug location at hack time
NEW = []
for addr, inc_sid, chain in [("0x806f709558cdbba39699fbf323c8fda4e364ac7a", "defihacklabs/bsc@0xd990094a611c3de34664dd3664ebf979a1230fc1", "bsc"),
                             ("0x6876b9804719d8d9f5aeb6ad1322270458fa99e0", "defihacklabs/bsc@0xd990094a611c3de34664dd3664ebf979a1230fc1", "bsc"),
                             ("0xe033cb1bb400c0983fa60ce62f8ecdf6a16fce09", "defihacklabs/ethereum@0x35d8949372d46b7a3d5a56006ae77b215fc69bc0", "ethereum")]:
    sid = f"defihacklabs/{chain}@{addr}"; tp = TP[sid]; m, why = merge_two(tp["p1"], tp["p2"])
    decisions.append(dict(kind="new_candidate", sample_id=sid, merged=m, why=why))
    if not m:
        NEW.append(dict(sample_id=sid, status="not_added", reason=why)); continue
    base = V[inc_sid]; r = json.loads(json.dumps(base))
    r.update(sample_id=sid, address=addr, source_path=f"data/defihacklabs/{chain}@{addr}", conflict_resolution=None,
             poc_trace_status=None, poc_trace_check=None, trace_entry_functions=[], poc_trace_note=None, verified_status=None,
             label_conflict=False, alt_label_raw=None)
    for k in ("duplicate_addresses", "also_incidents", "impl_verified_at_fork"): r.pop(k, None)
    os.makedirs(OUT/r["source_path"], exist_ok=True); shutil.copytree(A/f"refetch/data/{chain}@{addr}/source_code", OUT/r["source_path"]/"source_code")
    cfg = json.load(open(OUT/r["source_path"]/"source_code/config.json"))
    r["is_proxy"] = str(cfg.get("Proxy") or "0") not in ("0", "", "false"); r["source_path"] = f"data/defihacklabs/{chain}@{addr}"
    met = V2.project_metrics(OUT/r["source_path"]/"source_code"); r["n_lines"], r["n_tokens"], r["num_sol_files"] = met["lines"], met["tokens"], met["files"]
    r["implementation_at_hack"] = cfg.get("implementation_at_hack") or None; r["implementation"] = r["implementation_at_hack"] if r["is_proxy"] else None
    r["compiler"] = cfg.get("CompilerVersion"); r["main_contract"] = cfg.get("ContractName"); r["source_origin"] = cfg.get("source_origin") or "etherscan_v2"
    # official (Notion) label of the incident is kept; root cause from two-pass
    r["vuln_type"], r["vuln_category"], r["dasp_category"] = base["vuln_type"], base["vuln_category"], base["dasp_category"]
    r["label_conflict"] = False
    apply_rootcause(r, m, "replacement contract")
    if r.get("is_proxy"): r["impl_verified_at_fork"] = "fetched_at_fork"
    if r["label_conflict"]: r["conflict_resolution"] = "rootcause"
    first = next(iter(m["lines"])); r["main_sol_path"] = f"{r['source_path']}/source_code/{first}"
    V[sid] = r; order.append(sid)
    audit[sid] = {"sample_id": sid, "status": "added", "reasons": ["replacement_bug_contract"], "notes": [f"replaces {inc_sid} for incident {base['incident']} (blind two-pass on hack-time source agreed dasp={m['dasp']}, line_agreement={m['line_agreement']})"], "checks": []}
    NEW.append(dict(sample_id=sid, status="added"))

# 7) proxy rows verified by RPC
for s, px in proxy.items():
    if s in V and px["status"] == "match": V[s]["impl_verified_at_fork"] = "rpc_match"
for s in V:
    V[s].setdefault("impl_verified_at_fork", None if not V[s].get("is_proxy") else V[s].get("impl_verified_at_fork"))
    V[s].setdefault("conflict_resolution", None)

# 8) post-checks: poc_path cleanup; drop merged lines that are not inside any function (two-pass rows only)
import tree_sitter_solidity as tss, tree_sitter as ts
TSP = ts.Parser(ts.Language(tss.language()))
def fn_rows(path):
    t = TSP.parse(open(path, "rb").read()); spans = []; st = [t.root_node]
    while st:
        n = st.pop()
        if n.type in ("function_definition", "modifier_definition", "constructor_definition", "fallback_receive_definition"): spans.append((n.start_point[0] + 1, n.end_point[0] + 1))
        st.extend(n.children)
    return spans
DH = ROOT/"repos/DeFiHackLabs"
POC_FIX = {"src/test/2025-05/KRC_token_exp.sol": "src/test/2025-05/KRCToken_pair_exp.sol"}
for s in order:
    if s in drop: continue
    r = V[s]; p = r.get("poc_path")
    if p:
        parts = [POC_FIX.get(x.strip(), x.strip()) for x in re.split(r"[|;]", p) if x.strip()]
        ok = [x for x in parts if (DH/x).exists()]
        newp = " | ".join(ok) if ok else p
        if newp != p:
            r["poc_path"] = newp; note(s, "fixed", "poc_path_fixed", f"poc_path {p!r} -> {newp!r} (renamed/nonexistent PoC file paths in DeFiHackLabs@8a2b37f)")
    if r.get("label_conflict") and not r.get("conflict_resolution"): raise SystemExit(f"unresolved conflict {s}")
    if not r.get("label_conflict"): r["conflict_resolution"] = None  # e.g. Visor: review said notion, two-pass relabel removed the conflict
    if r.get("lab_shard") == "v9_audit":
        sd = OUT/r["source_path"]/"source_code"; newlm = {}; removed = []
        for f, ls in r["lines_map"].items():
            sp = fn_rows(sd/f); keep = [x for x in ls if any(a <= x <= b for a, b in sp)]
            removed += [f"{f}:{x}" for x in ls if x not in keep]
            if keep: newlm[f] = keep
        if removed:
            r["lines_map"] = newlm; note(s, None, None, f"removed merged lines outside any function: {removed}")

# finalize rows
final = []
for s in order:
    if s in drop: continue
    r = V[s]
    lm = {k: sorted(set(v)) for k, v in (r.get("lines_map") or {}).items()}
    r["lines_map"] = lm
    r["lines"] = " | ".join(f"{k}:{','.join(map(str, v))}" for k, v in lm.items())
    r["vulnerable_function"] = (r.get("vulnerable_functions") or [None])[0]
    if not (OUT/r["main_sol_path"]).is_file():
        r["main_sol_path"] = f"{r['source_path']}/source_code/{next(iter(lm))}"; assert (OUT/r["main_sol_path"]).is_file(), s
    r["audit_status"] = audit[s]["status"]; r["audit_reason"] = ";".join(audit[s]["reasons"]) or None
    if r["dasp_category"] not in DASP: raise SystemExit(f"bad dasp {s}")
    final.append(r)
for r in final:
    r.setdefault("duplicate_addresses", []); r.setdefault("also_incidents", [])
LOCAL_DH = str(ROOT/"repos/DeFiHackLabs") + "/"; DH_URL = "https://github.com/SunWeb3Sec/DeFiHackLabs/blob/8a2b37f17377c1c7584cfbe63621dbe01200cfaf/"
def delocal(v):
    if isinstance(v, str): return v.replace(LOCAL_DH, DH_URL)
    if isinstance(v, list):
        out = []
        for x in map(delocal, v):
            if x not in out: out.append(x)
        return out
    if isinstance(v, dict): return {k: delocal(x) for k, x in v.items()}
    return v
for r in final:
    for k in list(r):
        if k not in ("source_path", "main_sol_path"): r[k] = delocal(r[k])
for a_ in audit.values(): a_["notes"] = [delocal(x) for x in a_["notes"]]
with open(OUT/"labels_vuln_v9.jsonl", "w") as f:
    for r in final: f.write(json.dumps(r, ensure_ascii=False) + "\n")
with open(A/"audit_log.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["sample_id", "status", "reason", "detail", "automated_checks"])
    for s, a in audit.items():
        w.writerow([s, a["status"], ";".join(a["reasons"]), " || ".join(a["notes"]), ";".join(a["checks"])])
json.dump(decisions, open(A/"audit_decisions.json", "w"), indent=1, default=str)
for s in drop: shutil.rmtree(OUT/V[s]["source_path"], ignore_errors=True)
print("vulnerable in:", len(order) - len([n for n in NEW if n["status"] == "added"]), "added:", sum(n["status"] == "added" for n in NEW), "dropped:", len(drop), "final:", len(final))
print(collections.Counter(a["status"] for a in audit.values()))
print(NEW)
