import json,re,os,glob,hashlib,csv,collections,sys
import tree_sitter_solidity as tss, tree_sitter as ts
PKG=os.environ.get("PKG","<workspace>/ws6-assemble/pkg")+"/"
R="<workspace>/repos/DeFiHackLabs/src/test/"
P=ts.Parser(ts.Language(tss.language()))
DASP={"reentrancy","access_control","arithmetic","unchecked_low_level_calls","denial_of_service","bad_randomness","front_running","time_manipulation","short_addresses","other"}
FN={"function_definition","modifier_definition","constructor_definition","fallback_receive_definition"}
CHAINKW={"ethereum":["mainnet","eth"],"bsc":["bsc"],"polygon":["polygon","matic"],"arbitrum":["arbitrum","arb"],"optimism":["optimism"],"base":["base"],"avalanche":["avax","avalanche"],"fantom":["fantom"],"gnosis":["gnosis"],"blast":["blast"],"linea":["linea"],"mantle":["mantle"],"sonic":["sonic"]}
proxy={r["sample_id"]:r for r in json.load(open("proxy_check.json"))}
cache={}
def parse(path):
    if path in cache: return cache[path]
    b=open(path,"rb").read(); t=P.parse(b); spans=[]; code=set()
    st=[t.root_node]
    while st:
        n=st.pop()
        if n.child_count==0 and n.type!="comment":
            for rr in range(n.start_point[0],n.end_point[0]+1): code.add(rr+1)
        if n.type in FN:
            nm=n.child_by_field_name("name")
            name=("fallback" if nm.text.decode()=="function" else nm.text.decode()) if nm else ("constructor" if n.type=="constructor_definition" else n.text.decode()[:8].split("(")[0].strip())
            if name=="function": name="fallback"
            spans.append((n.start_point[0]+1,n.end_point[0]+1,name))
        st.extend(n.children)
    cache[path]=([x.rstrip("\r") for x in b.decode(errors="replace").split("\n")],spans,t.root_node.has_error,code)
    return cache[path]
def resolve(srcdir,key):
    p=os.path.join(srcdir,key)
    if os.path.isfile(p): return p
    c=[f for f in glob.glob(srcdir+"/**/"+os.path.basename(key),recursive=True,include_hidden=True)]
    c2=[f for f in c if f.endswith(key)]
    return (c2 or c or [None])[0] if len(c2 or c)==1 else None
rows=[json.loads(l) for l in open(PKG+os.environ.get("LABELS","labels.jsonl"))]
V=[r for r in rows if r["vulnerable"]]
addrcount=collections.Counter((r["chain"],(r["address"] or "").lower()) for r in V if r["address"])
hashes=collections.defaultdict(list)
out=[]
for r in V:
    issues=[];warns=[];info={}
    sd=PKG+(r["source_path"] or "")+"/source_code"
    sols=glob.glob(sd+"/**/*.sol",recursive=True,include_hidden=True) if os.path.isdir(sd) else []
    if not sols: issues.append("no_source")
    elif sum(os.path.getsize(f) for f in sols)<200: issues.append("source_tiny")
    lm=r.get("lines_map") or {}
    vf=set(r.get("vulnerable_functions") or ([r["vulnerable_function"]] if r.get("vulnerable_function") else []))
    if not lm: issues.append("no_lines")
    if not vf: issues.append("no_functions")
    encl=set(); allsrc=""
    for f in sols:
        try: allsrc+=open(f,errors="replace").read()+"\n"
        except Exception: pass
    for key,lines in lm.items():
        p=resolve(sd,key) if sols else None
        if not p: issues.append(f"file_missing:{key}"); continue
        L,spans,err,code=parse(p)
        if err: warns.append(f"parse_error:{os.path.basename(p)}")
        for ln in lines:
            if not (1<=ln<=len(L)): issues.append(f"line_oob:{key}:{ln}"); continue
            s=L[ln-1].strip()
            if not s: issues.append(f"line_blank:{key}:{ln}")
            elif ln not in code: issues.append(f"line_comment:{key}:{ln}")
            inn=[sp for sp in spans if sp[0]<=ln<=sp[1]]
            if not inn: issues.append(f"line_outside_function:{key}:{ln}")
            else:
                name=min(inn,key=lambda x:x[1]-x[0])[2]; encl.add(name)
                if vf and name not in vf and not any(sp[2] in vf for sp in inn): warns.append(f"line_not_in_labeled_fn:{key}:{ln}:{name}")
        hashes[(hashlib.md5("".join(l.strip() for l in L).encode()).hexdigest(),tuple(lines))].append(r["sample_id"])
    for fn in vf:
        if fn in ("constructor","fallback","receive"): continue
        if not re.search(r"\b(function|modifier)\s+"+re.escape(fn)+r"\s*\(",allsrc): issues.append(f"function_not_in_source:{fn}")
    d=r.get("dasp_category"); 
    if d not in DASP: issues.append(f"bad_dasp:{d}")
    if r.get("dasp_rootcause") and r["dasp_rootcause"] not in DASP: issues.append("bad_dasp_rootcause")
    if r["address"]:
        if addrcount[(r["chain"],r["address"].lower())]>1: issues.append("dup_chain_address")
        pp=r.get("poc_path")
        if pp:
            fs=[R+re.sub(r"^src/test/","",x.strip()) for x in re.split(r"[|;]",pp) if x.strip()]
            if all(os.path.exists(f) for f in fs):
                t="\n".join(open(f,errors="replace").read().lower() for f in fs)
                a=r["address"].lower()
                impl=[x for x in re.split(r"[,; ]+",(r.get("implementation_at_hack") or r.get("implementation") or "").lower()) if x.startswith("0x")]
                if a not in t and not any(i in t for i in impl): warns.append("address_not_in_poc")
                m=re.search(r'createselectfork\(\s*"([a-z0-9_]+)"',t)
                if m and r["chain"] in CHAINKW and not any(k in m.group(1) for k in CHAINKW[r["chain"]]): issues.append(f"chain_mismatch_poc:{m.group(1)}")
            else: warns.append("poc_file_missing")
        elif r["subset"]=="defihacklabs": warns.append("no_poc_path")
    px=proxy.get(r["sample_id"])
    if px and px["status"]=="MISMATCH" and (r.get("implementation_at_hack") or "").lower()!=px["rpc_impl_at_fork"]: issues.append("proxy_impl_mismatch_at_fork")
    elif px and px["status"] in("unresolved","no_fork_block") and not str(r.get("impl_verified_at_fork") or "").startswith("agy_rpc:match"): warns.append("proxy_impl_unverified:"+px["status"])
    if r.get("label_conflict"): warns.append("label_conflict")
    out.append(dict(sample_id=r["sample_id"],subset=r["subset"],issues=issues,warns=warns,enclosing=sorted(encl)))
for k,ids in hashes.items():
    if len(ids)>1:
        for o in out:
            if o["sample_id"] in ids: o["issues"].append("dup_source_and_lines:"+"|".join(i for i in ids if i!=o["sample_id"]))
json.dump(out,open(os.environ.get("OUT","integrity.json"),"w"),indent=1)
c=collections.Counter(); w=collections.Counter()
for o in out:
    for i in set(x.split(":")[0] for x in o["issues"]): c[i]+=1
    for i in set(x.split(":")[0] for x in o["warns"]): w[i]+=1
print("rows",len(out),"with_issues",sum(bool(o["issues"]) for o in out),"with_warns",sum(bool(o["warns"]) for o in out))
print("ISSUES",dict(c)); print("WARNS",dict(w))
