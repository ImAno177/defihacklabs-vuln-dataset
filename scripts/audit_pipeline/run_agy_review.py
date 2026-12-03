#!/usr/bin/env python3
"""Antigravity batch labeler. NO `-p`: long-lived `agy --input-format stream-json --output-format stream-json` process
per batch (FRESH session per batch, resumed only after a quota wait), ONE fixed model for the whole run (no --agent,
no --effort, no orchestrator). Usage: run_agy_batches.py <folder> <model> <batch-name>...
Task text = <folder>/prompt.md + same batch note as run_grok_batches.sh. Output <folder>/labels_<batch>.jsonl.
Each batch owned by agy has <folder>/.agy_pending_<batch> and a skip marker .done_<batch> (so the grok driver skips it).
On success: remove .agy_pending_, keep .done_. On giving up: remove both (grok fallback picks it up) and log to agy_failed.log."""
import json, os, re, sys, time, queue, threading, subprocess, signal, datetime, csv
from pathlib import Path
ROOT=Path("<workspace>")
F=ROOT/sys.argv[1]; MODEL=sys.argv[2]; BATCHES=sys.argv[3:]
os.chdir(F)
TURN_TIMEOUT=3600; MAX_TURNS=5; MAX_QUOTA_WAIT=5400
QUOTA_RE=re.compile(r"quota reached|RESOURCE_EXHAUSTED", re.I)
DASP={"access_control","arithmetic","bad_randomness","denial_of_service","front_running","reentrancy","short_addresses","time_manipulation","unchecked_low_level_calls","other"}
def now(): return datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Z %Y")
def log(p,s):
    with open(p,"a") as f: f.write(s+"\n")
def set_status(s):
    Path(f"status.agy.{os.getpid()}").write_text(s+"\n")
def reset_secs(msg):
    m=re.findall(r"Resets in ((?:\d+h)?(?:\d+m)?(?:\d+s)?)",msg or "")
    if not m or not m[-1]: return 1800
    d={u:int(n) for n,u in re.findall(r"(\d+)([hms])",m[-1])}
    return d.get("h",0)*3600+d.get("m",0)*60+d.get("s",0) or 1800
def rows_of(b): return [json.loads(l) for l in open(f"batches/{b}.jsonl") if l.strip()]
def sid(r): return r['sample_id'].lower()
def check(b):
    """returns (have, total, invalid_list)"""
    rows=rows_of(b); want={sid(r):r for r in rows}; out=Path(f"reviews_{b}.jsonl"); got={}; bad=[]
    if out.exists():
        for l in open(out):
            if not l.strip(): continue
            try: rec=json.loads(l)
            except Exception: bad.append(("bad_json",l[:60])); continue
            got[str(rec.get("sample_id","")).lower()]=rec
    for s,rec in got.items():
        if s not in want: bad.append((s,"not_in_batch")); continue
        errs=[]
        if rec.get("verdict") not in ("ok","fix","drop"): errs.append("verdict")
        if not rec.get("reason") or not rec.get("explanation"): errs.append("reason/explanation")
        if rec.get("confidence") not in ("high","medium","low"): errs.append("confidence")
        if rec.get("verdict")=="fix":
            fx=rec.get("fix")
            if not isinstance(fx,dict) or not fx: errs.append("fix_missing")
            else:
                if "dasp_category" in fx and fx["dasp_category"] not in DASP: errs.append("fix.dasp")
                ln=fx.get("lines")
                if ln is not None and not (isinstance(ln,dict) and ln and all(isinstance(v,list) and v and all(isinstance(x,int) for x in v) for v in ln.values())): errs.append("fix.lines")
        if "proxy_verify" in (want[s].get("review_kinds") or []):
            px=rec.get("proxy")
            if not isinstance(px,dict) or "recorded_source_is_hack_time" not in px: errs.append("proxy")
        if errs: bad.append((s,"+".join(errs)))
    return len([s for s in want if s in got]), len(want), bad
class Proc:
    def __init__(s,conv):
        cmd=["agy","--input-format","stream-json","--output-format","stream-json","--model",MODEL,"--dangerously-skip-permissions"]
        if conv: cmd+=["--conversation",conv]
        s.err=open("agy_stderr.log","a"); s.err.write(f"\n=== {now()} {' '.join(cmd)}\n"); s.err.flush()
        s.p=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=s.err,text=True,bufsize=1,cwd=str(F),start_new_session=True)
        s.q=queue.Queue(); s.conv=conv; s.prev={"input_tokens":0,"output_tokens":0,"cache_read_tokens":0}
        threading.Thread(target=s._rd,daemon=True).start()
    def _rd(s):
        for l in s.p.stdout: s.q.put(l)
        s.q.put(None)
    def kill(s):
        for sig in (signal.SIGTERM,signal.SIGKILL):
            try: os.killpg(s.p.pid,sig)
            except Exception: pass
            try: s.p.wait(8); break
            except Exception: pass
    def turn(s,text,b,n):
        s.p.stdin.write(json.dumps({"event":"user","message":{"content":text}})+"\n"); s.p.stdin.flush()
        dl=time.time()+TURN_TIMEOUT
        while True:
            left=dl-time.time()
            if left<=0: return "timeout","turn >1h",None
            try: line=s.q.get(timeout=min(left,60))
            except queue.Empty: continue
            if line is None: return "eof",f"exited rc={s.p.poll()}",None
            log(f"agy_stream_{b}.log",f"{now()} T{n} {line.rstrip()[:12000]}")
            try: ev=json.loads(line)
            except Exception: continue
            cid=ev.get("conversation_id") or (ev.get("init") or {}).get("conversation_id")
            if cid: s.conv=cid
            if ev.get("event")=="result":
                r=ev["result"]; s.conv=r.get("conversation_id") or s.conv
                blob=f"{r.get('error','')} {r.get('response','')}"
                u=r.get("usage") or {}
                d={k:u.get(k,0)-s.prev[k] for k in s.prev}; s.prev={k:u.get(k,0) for k in s.prev}
                log("agy_usage.log",f"{now()} {b} turn={n} status={r.get('status')} model={MODEL} delta_in={d['input_tokens']} delta_out={d['output_tokens']} delta_cache_read={d['cache_read_tokens']}")
                if QUOTA_RE.search(blob): return "quota",r.get("error") or blob,r
                if r.get("status")!="SUCCESS": return "error",f"{r.get('status')} {r.get('error','')}"[:300],r
                return "ok",r.get("response",""),r
def note(b):
    return (f"\n\nTHIS RUN: review ONLY the rows of {F}/batches/{b}.jsonl (one fresh session per batch). Append one JSON review record per row "
            f"to {F}/reviews_{b}.jsonl. If it already has records for some rows, keep them and do only the missing rows.")
def run_batch(b):
    prompt=Path("prompt.md").read_text()+note(b)
    conv=None; fails=0; turn=0; quota_waited=0
    while True:
        have,tot,bad=check(b)
        if have>=tot and not bad: return True
        if turn>=MAX_TURNS or fails>=3: return False
        proc=Proc(conv); set_status(f"RUNNING agy-batches {MODEL} {b} {have}/{tot} {now()}")
        text=prompt if turn==0 else None
        while True:
            have,tot,bad=check(b)
            if have>=tot and not bad: break
            if turn>=MAX_TURNS: break
            if text is None:
                miss=f"{have}/{tot} rows present"+(f"; invalid records: {bad[:6]}" if bad else "")
                text=f"Continue: {miss} in reviews_{b}.jsonl. Finish the missing/invalid rows only (append or rewrite those records, valid JSON per the schema in the task)."
            turn+=1
            kind,msg,r=proc.turn(text,b,turn); text=None
            if kind=="ok": fails=0; continue
            log("agy_batches.log",f"{now()} {b} {kind}: {str(msg)[:200]}")
            if kind=="quota":
                secs=reset_secs(msg); conv=proc.conv; proc.kill()
                if secs>MAX_QUOTA_WAIT: set_status(f"QUOTA {now()} reset in {secs}s too long, releasing to grok"); return False
                set_status(f"QUOTA {now()} {msg[:120]} (sleep {secs}s)")
                time.sleep(secs+90); turn-=1; break
            fails+=1; conv=proc.conv; proc.kill(); time.sleep(30); break
        else: pass
        try: proc.p.stdin.close(); proc.p.wait(30)
        except Exception: proc.kill()
    return False
def main():
    log("agy_batches.log",f"{now()} start pid={os.getpid()} model={MODEL} batches={BATCHES}")
    for b in BATCHES:
        if Path("STOP_AGY").exists(): log("agy_batches.log",f"{now()} STOP_AGY seen"); break
        ok=run_batch(b)
        have,tot,bad=check(b)
        log("agy_batches.log",f"{now()} {b} ok={ok} have={have}/{tot} invalid={len(bad)} {bad[:5]}")
        if ok: Path(f".agy_pending_{b}").unlink(missing_ok=True)
        else:
            pass
            log("agy_failed.log",f"{now()} {b} FAILED have={have}/{tot} invalid={bad[:5]}")
    set_status(f"AGY-DONE {now()}"); Path(f"DONE_{os.getpid()}").write_text("x")
if __name__=="__main__": main()
