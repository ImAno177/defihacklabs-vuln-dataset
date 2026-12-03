import json,sys,re,csv,concurrent.futures as cf
sys.path.insert(0,"<workspace>/ws6-sources")
import fetch_multi as fm
from pathlib import Path
W=Path("<workspace>/ws8-coverage")
PKG=Path("<workspace>/ws6-assemble/pkg")
R=Path("<workspace>/repos/DeFiHackLabs")
zfb={}
for l in open(W/"ext/zenodo/vuln-dataset-v3.3/data/incidents.jsonl"):
    z=json.loads(l)
    if z.get("poc_path") and z.get("fork_block"): zfb[re.sub(r"^src/test/","",z["poc_path"]).lower()]=int(z["fork_block"])
def fork_block(poc):
    if not poc: return None,None
    p=re.sub(r"^src/test/","",poc)
    if p.lower() in zfb: return zfb[p.lower()],"zenodo"
    f=R/"src/test"/p
    if f.exists():
        t=f.read_text(errors="replace")
        m=re.search(r"createSelectFork\([^,]+,\s*([0-9_]{5,})",t)
        if m: return int(m.group(1).replace("_","")),"poc_literal"
        try:
            b,_=fm.fork_block_and_tx_from_text(t,None)
            if b: return b,"poc_text"
        except Exception: pass
    return None,None
rows=[json.loads(l) for l in open(PKG/"labels.jsonl")]
P=[r for r in rows if r["vulnerable"] and str(r.get("is_proxy")).lower()=="true"]
def one(r):
    fb,how=fork_block(r.get("poc_path"))
    out=dict(sample_id=r["sample_id"],chain=r["chain"],address=r["address"],recorded_impl=(r.get("implementation") or "").lower(),
             recorded_impl_at_hack=(r.get("implementation_at_hack") or "").lower(),fork_block=fb,fork_block_src=how,poc_path=r.get("poc_path"))
    if not fb: out["status"]="no_fork_block"; return out
    try:
        impl,st=fm.read_eip1967(fm.canon_chain(r["chain"]),r["address"],fb,try_call=True)
    except Exception as e:
        impl,st=None,"error:"+str(e)[:80]
    if not impl:
        try: impl=fm.call_implementation(fm.canon_chain(r["chain"]),r["address"],fb); st=st+"+call" if impl else st
        except Exception: pass
    out["rpc_impl_at_fork"]=(impl or "").lower(); out["rpc_state"]=st
    rec=out["recorded_impl_at_hack"] or out["recorded_impl"]
    if not impl: out["status"]="unresolved"
    elif impl.lower()==rec: out["status"]="match"
    else: out["status"]="MISMATCH"
    return out
with cf.ThreadPoolExecutor(6) as ex: res=list(ex.map(one,P))
json.dump(res,open("proxy_check.json","w"),indent=1)
import collections
print(len(res),collections.Counter(r["status"] for r in res))
print(collections.Counter((r["status"],bool(r["recorded_impl_at_hack"])) for r in res))
