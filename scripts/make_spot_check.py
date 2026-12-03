#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Build audit/SPOT_CHECK.csv: a stratified random sample for human review.

Seed 20261126, target 120 rows. Forced strata (all of each) are included first:
added, fixed, label_conflict, rare DASP (bad_randomness, front_running,
denial_of_service), and single_pass line agreement. The remaining slots are
filled from the leftover rows, with DASP quotas by the Hamilton (largest
remainder) method, then (subset, chain) buckets inside each DASP.

usage: python scripts/make_spot_check.py   (from the repo root, or any cwd)
"""
from __future__ import annotations
import csv, os, random, collections, math

SEED = 20261126
TARGET = 120
RARE_DASP = ("denial_of_service", "front_running", "bad_randomness")
DH = "https://github.com/SunWeb3Sec/DeFiHackLabs/blob/8a2b37f17377c1c7584cfbe63621dbe01200cfaf/"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def poc_links(poc_path: str) -> str:
    out = []
    for p in (poc_path or "").split(" | "):
        p = p.strip()
        if not p:
            continue
        out.append(p if p.startswith("http") else DH + p.lstrip("/"))
    return " | ".join(out)

def stratum_of(r: dict) -> str | None:
    if r["audit_status"] == "added":
        return "added"
    if r["audit_status"] == "fixed":
        return "fixed"
    if r["label_conflict"] == "true":
        return "conflict"
    if r["dasp_category"] in RARE_DASP:
        return "rare_dasp"
    if r["line_agreement"] == "single_pass":
        return "single_pass"
    return None

def hamilton(sizes: dict, n: int) -> dict:
    """Allocate n seats to keys proportional to sizes (largest remainder)."""
    total = sum(sizes.values())
    raw = {k: (n * sizes[k] / total) for k in sizes}
    alloc = {k: int(math.floor(raw[k])) for k in sizes}
    left = n - sum(alloc.values())
    order = sorted(sizes, key=lambda k: (raw[k] - alloc[k], sizes[k], k), reverse=True)
    for k in order[:left]:
        alloc[k] += 1
    return alloc

def sample_buckets(rows: list, n: int, rng: random.Random) -> list:
    """Take n rows, at least one from each (subset, chain) bucket when n allows."""
    if n <= 0:
        return []
    if n >= len(rows):
        return list(rows)
    buckets = collections.defaultdict(list)
    for r in rows:
        buckets[(r["subset"], r["chain"] or "none")].append(r)
    for b in buckets.values():
        rng.shuffle(b)
    keys = list(buckets)
    # Stable-ish tie break after shuffle of rows; allocate 1 per bucket if possible.
    sizes = {k: len(buckets[k]) for k in keys}
    if n >= len(keys):
        alloc = {k: 1 for k in keys}
        rest = hamilton({k: sizes[k] - 1 for k in keys}, n - len(keys))
        for k, v in rest.items():
            alloc[k] += v
    else:
        # Prefer rarer buckets (smaller first), then a seeded shuffle for ties.
        keys_sorted = sorted(keys, key=lambda k: (sizes[k], k[0], k[1]))
        alloc = {k: 1 if i < n else 0 for i, k in enumerate(keys_sorted)}
    picked = []
    for k, v in alloc.items():
        picked.extend(buckets[k][:v])
    assert len(picked) == n, (len(picked), n)
    return picked

def main() -> None:
    rng = random.Random(SEED)
    with open(os.path.join(ROOT, "labels/metadata.csv"), encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    forced, pool = [], []
    for r in rows:
        (forced if stratum_of(r) else pool).append(r)
    need = TARGET - len(forced)
    if need < 0:
        raise SystemExit(f"forced set {len(forced)} already exceeds target {TARGET}")
    sizes = collections.Counter(r["dasp_category"] for r in pool)
    quotas = hamilton(sizes, need)
    # Inside access_control, guarantee some Code4rena / CVE / HelayLiu rows
    # (those subsets have no rare-DASP or conflict rows to pull them into the forced set).
    SUBSET_FLOORS = {"access_control": {"ac_code4rena": 6, "ac_cve_extra": 3, "ac_helayliu": 2}}
    fill = []
    by = collections.defaultdict(list)
    for r in pool:
        by[r["dasp_category"]].append(r)
    for dasp, n in quotas.items():
        group = list(by[dasp])
        floors = SUBSET_FLOORS.get(dasp, {})
        pre = []
        for sub, need_n in floors.items():
            cand = [r for r in group if r["subset"] == sub]
            take = sample_buckets(cand, min(need_n, len(cand), n - len(pre)), rng)
            pre.extend(take)
            taken = {r["sample_id"] for r in take}
            group = [r for r in group if r["sample_id"] not in taken]
        pre.extend(sample_buckets(group, n - len(pre), rng))
        fill.extend(pre)
    # Guarantee every chain present in the dataset appears at least once, by
    # swapping a fill row from ethereum/bsc (same DASP when possible).
    selected_ids = {r["sample_id"] for r in forced + fill}
    all_chains = {(r["chain"] or "none") for r in rows}
    covered = {(r["chain"] or "none") for r in forced + fill}
    for ch in sorted(all_chains - covered):
        cand = [r for r in pool if (r["chain"] or "none") == ch and r["sample_id"] not in selected_ids]
        if not cand:
            continue
        replacement = sample_buckets(cand, 1, rng)[0]
        donors = [r for r in fill if (r["chain"] or "none") in ("ethereum", "bsc") and r["dasp_category"] == replacement["dasp_category"]]
        if not donors:
            donors = [r for r in fill if (r["chain"] or "none") in ("ethereum", "bsc")]
        donor = sorted(donors, key=lambda r: r["sample_id"])[-1]
        fill = [r for r in fill if r["sample_id"] != donor["sample_id"]]
        fill.append(replacement)
        selected_ids.remove(donor["sample_id"])
        selected_ids.add(replacement["sample_id"])
    selected = forced + fill
    assert len(selected) == TARGET, len(selected)
    # Auditor-friendly order: forced strata first, then fill; each by dasp/chain/id.
    rank = {"added": 0, "fixed": 1, "conflict": 2, "rare_dasp": 3, "single_pass": 4, "fill": 5}
    ordered = sorted(
        selected,
        key=lambda r: (
            rank[stratum_of(r) or "fill"],
            r["dasp_category"],
            r["chain"] or "none",
            r["sample_id"],
        ),
    )
    fields = [
        "spot_id", "stratum", "sample_id", "subset", "chain", "incident", "address",
        "repo_path", "main_file", "lines", "vulnerable_functions",
        "dasp_category", "vuln_category", "vuln_type", "dasp_rootcause",
        "label_conflict", "conflict_resolution", "audit_status", "audit_reason",
        "is_proxy", "implementation_at_hack", "confidence", "line_agreement",
        "poc_path", "poc_link", "sources",
        "reviewer_verdict", "reviewer_note",
    ]
    out_path = os.path.join(ROOT, "audit/SPOT_CHECK.csv")
    with open(out_path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=fields, extrasaction="ignore")
        w.writeheader()
        for i, r in enumerate(ordered, 1):
            w.writerow({
                **{k: r.get(k, "") for k in fields},
                "spot_id": i,
                "stratum": stratum_of(r) or "fill",
                "poc_link": poc_links(r.get("poc_path") or ""),
                "reviewer_verdict": "",
                "reviewer_note": "",
            })
    c = collections.Counter
    print(f"wrote {out_path}")
    print("n", len(ordered), "seed", SEED)
    print("stratum", dict(c(stratum_of(r) or "fill" for r in ordered).most_common()))
    print("dasp", dict(c(r["dasp_category"] for r in ordered).most_common()))
    print("subset", dict(c(r["subset"] for r in ordered).most_common()))
    print("chain", dict(c((r["chain"] or "none") for r in ordered).most_common()))
    print("conflict", dict(c(r["label_conflict"] for r in ordered)))
    print("audit", dict(c(r["audit_status"] for r in ordered)))

if __name__ == "__main__":
    main()
