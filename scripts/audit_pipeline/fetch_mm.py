import json,sys
sys.path.insert(0,"<workspace>/ws6-sources")
import fetch_multi as fm
res=json.load(open("proxy_check.json"))
out={}
for r in res:
    if r["status"]!="MISMATCH": continue
    ch=fm.canon_chain(r["chain"]); a=r["rpc_impl_at_fork"]
    src,att=fm.collect_source(ch,fm.CHAIN_IDS[ch],a)
    out[r["sample_id"]]={"impl":a,"ok":bool(src),"name":(src or {}).get("contract_name"),"files":list(((src or {}).get("files") or {}).keys())[:50],"att":[x.get("status") if isinstance(x,dict) else str(x) for x in att][:5]}
    if src: json.dump(src,open("mm_"+a+".json","w"))
print(json.dumps(out,indent=1))
# Bybit safe
b,s=fm.read_eip1967("ethereum","0x1db92e2eebc8e0c075a02bea49a2935bcd2dfcf4",21895237,is_safe_proxy=True); print("bybit",b,s)
