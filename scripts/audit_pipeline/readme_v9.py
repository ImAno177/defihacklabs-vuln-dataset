import json, re, collections
from pathlib import Path
P = Path("<workspace>/ws6-assemble/pkg_v9"); V8 = Path("<workspace>/ws6-assemble/pkg")
st = json.load(open("stats_v9.json"))
rows = [json.loads(l) for l in open(P/"labels.jsonl")]; V = [r for r in rows if r["vulnerable"]]
t = open(V8/"README.md").read()
def rep(a, b):
    global t
    assert a in t, a[:60]; t = t.replace(a, b)
rep("# DeFiHackLabs labeled vulnerable contracts (v8)", "# DeFiHackLabs labeled vulnerable contracts (v9)")
inc_all = len({r["incident"] for r in V if r.get("incident")})
inc_also = len({r["incident"] for r in V if r.get("incident")} | {i for r in V for i in (r.get("also_incidents") or [])})
old_counts = t[t.index("- Samples: 1600"):t.index("`stats.md` is generated")]
rep(old_counts, "- Samples: %d\n- Vulnerable: %d\n- Secure: %d\n- By subset: %s\n- DeFiHackLabs incidents with their own sample: %d / 915 (%d counting incidents whose identical code is kept under another incident, see `also_incidents`)\n\n" % (
    st["samples"], st["vulnerable"], st["secure"], json.dumps(st["by_subset"]), inc_all, inc_also))
rep("except for the 33 `label_conflict` rows (33 in v4, +1 in v5, -1 in v8 because GoodDollar now agrees with Notion)",
    "except for the %d `label_conflict` rows (33 in v8; v9 audit: -4, see Changelog)" % st["label_conflict"])
nt = sum(1 for r in V if r.get("poc_trace_check")); tc = collections.Counter(r["poc_trace_check"] for r in V if r.get("poc_trace_check"))
old_tr = t[t.index("44 DeFiHackLabs vulnerable samples"):t.index("Empty means the sample was not in the PoC run.")]
new_tr = old_tr.replace("44 DeFiHackLabs", "%d DeFiHackLabs" % nt)
new_tr = re.sub(r"`poc_trace_check` values: .*?\. $", "`poc_trace_check` values: " + ", ".join("`%s` %d" % kv for kv in tc.most_common()) + ". ", new_tr)
rep(old_tr, new_tr)
tagged = [r for r in V if r.get("dasp_notion_tag")]; src = collections.Counter(r["dasp_notion_tag_source"] for r in tagged)
old_tag = t[t.index("Over 800 vulnerable rows:"):t.index("This is a naming convention")]
rep(old_tag, "Over %d vulnerable rows: %d rows have a tag (%d from Notion, %d from README/raw text) and %d have none. Tag counts (a row can have several): %s. %d rows whose root-cause DASP is `other` get a DASP tag. " % (
    len(V), len(tagged), src["notion"], src["readme_or_raw"], len(V) - len(tagged), ", ".join("%s %d" % kv for kv in collections.Counter(x for r in V for x in r["dasp_notion_tag"]).most_common()), sum(1 for r in tagged if r["dasp_category"] == "other")))
audit = open("audit_section.md").read() % st["_audit"] if "_audit" in st else open("audit_section.md").read()
rep("## Sources and licences", audit + "\n## Sources and licences")
rep("- A proxy is included when the tree has Solidity text for the logic contract. `implementation_at_hack` is filled only when the scrape recorded it; Sourcify may return a later implementation.",
    "- A proxy is included when the tree has Solidity text for the logic contract. Since v9 every proxy row's implementation was checked against the code live at the PoC fork block (`impl_verified_at_fork`).")
rep("## Changelog\n\n", "## Changelog\n\n" + open("changelog_v9.md").read().strip() + "\n\n")
(P/"README.md").write_text(t)
# stats.md
md = ["# v9 stats", "```json", json.dumps(st, indent=2, ensure_ascii=False), "```", ""]
(P/"stats.md").write_text("\n".join(md))
print("ok", len(t))
