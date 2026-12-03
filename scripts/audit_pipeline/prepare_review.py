import json,os
PKG="<workspace>/ws6-assemble/pkg/"
rows={json.loads(l)["sample_id"]:json.loads(l) for l in open(PKG+"labels.jsonl")}
integ={o["sample_id"]:o for o in json.load(open("integrity.json"))}
proxy={r["sample_id"]:r for r in json.load(open("proxy_check.json"))}
logs=os.listdir("<workspace>/ws9-poc-trace/logs")
KEEP=["sample_id","subset","chain","address","date","incident","incident_name","poc_path","main_contract","is_proxy","implementation","implementation_at_hack",
 "vuln_type","dasp_category","vuln_type_notion","vuln_type_readme","vuln_type_raw","vuln_type_rootcause","dasp_rootcause","alt_label_raw","disagreement_note","label_conflict",
 "vulnerable_functions","lines_map","rationale","evidence_urls","poc_trace_status","poc_trace_check","trace_entry_functions","poc_trace_note","dasp_notion_tag"]
items=[]
for s,o in integ.items():
    r=rows[s]; kinds=[]
    iss=[i for i in o["issues"] if not i.startswith(("dup_source_and_lines","proxy_impl_mismatch"))]
    wr=[w for w in o["warns"] if w!="label_conflict"]
    px=proxy.get(s)
    if px and px["status"] in("unresolved","no_fork_block"): kinds.append("proxy_verify")
    if iss or [w for w in wr if not w.startswith("proxy")]: kinds.append("integrity")
    if r.get("label_conflict"): kinds.append("label_conflict")
    if not kinds: continue
    it={k:r.get(k) for k in KEEP}
    it["review_kinds"]=kinds; it["automated_issues"]=iss; it["automated_warnings"]=wr
    it["source_dir_abs"]=PKG+r["source_path"]+"/source_code"
    if r.get("poc_path"): it["poc_abs"]="<workspace>/repos/DeFiHackLabs/"+r["poc_path"]
    if px: it["proxy_rpc_check"]={k:px.get(k) for k in("fork_block","fork_block_src","rpc_impl_at_fork","rpc_state","status")}
    tl=[l for l in logs if r.get("incident") and r["incident"].lower() in l.lower()]
    if tl: it["trace_logs_abs"]=["<workspace>/ws9-poc-trace/logs/"+l for l in tl]
    items.append(it)
items.sort(key=lambda x:(x["review_kinds"][0],x["sample_id"]))
B=6
for i in range(0,len(items),B):
    with open(f"<workspace>/ws13-review/batches/r{i//B:03d}.jsonl","w") as f:
        for it in items[i:i+B]: f.write(json.dumps(it)+"\n")
import collections
print(len(items),collections.Counter(tuple(x["review_kinds"]) for x in items),"batches",(len(items)+B-1)//B)
