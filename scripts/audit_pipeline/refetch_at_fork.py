import json,sys
sys.path.insert(0,"<workspace>/ws6-sources")
import fetch_multi as fm
from pathlib import Path
assert fm.os.environ.get("ETHERSCAN_API_KEY")
_s=fm.try_sourcify; _es=fm.try_etherscan_v2
def es_then_sourcify(cid,a):
    b,x=_es(cid,a)
    if b and b.get("solidity_files"): return b,x
    b2,x2=_s(cid,a); return (b2 or b), dict(x2, etherscan=x.get("result"))
def skip(*a): return None,{"provider":"skipped","result":"skip"}
fm.try_sourcify=es_then_sourcify; fm.try_blockscout=skip; fm.try_routescan=skip; fm.try_explorer_html=skip; fm.try_tenderly=skip; fm.try_etherscan_v2=skip
D=Path("data"); T=json.load(open("targets.json"))
for t in T:
    out=D/f"{t['chain']}@{t['address']}"
    try:
        st=fm.fetch(t["chain"],t["address"],out,fork_block=t["fork_block"])
        rec=dict(t,status=st["status"],contract_name=st.get("contract_name"),source_origin=st.get("source_origin"),implementation_at_hack=st.get("implementation_at_hack"),dir=str(out))
    except Exception as e: rec=dict(t,status="error",error=str(e).replace(fm.os.environ["ETHERSCAN_API_KEY"],"<k>")[:200])
    print(json.dumps(rec,default=str)); open("fetch_log.jsonl","a").write(json.dumps(rec,default=str)+"\n")
