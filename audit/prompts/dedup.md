You are auditing an already-labeled vulnerable smart-contract dataset (DeFiHackLabs-derived; every row is a VULNERABLE sample). Read ws6-shards/COMMON.md for the label schema and DASP categories.

Each line of your batch file is a DUPLICATE GROUP: several dataset rows whose main contract source file is byte-identical (modulo whitespace): the same code deployed at several addresses, or reused by several incidents. A clean dataset must contain each distinct code sample once. For each group:
1. Open every member's source (source_dir_abs; lines_map paths are relative to it) and PoC (poc_abs). Confirm the members really share the same vulnerable code (if the labeled code actually differs in a way that matters, say so: verdict "ok" with reason "not_duplicate").
2. Pick ONE canonical member: prefer the address the PoC actually attacks / that the incident post-mortem names, and among proxy/implementation pairs prefer the row whose recorded source is the hack-time implementation; when members belong to different incidents, prefer the earliest/original incident.
3. Decide the single correct label for the canonical member (category, vulnerable_functions, lines in the canonical member's source). Members currently disagree in some groups (different lines or categories for identical code): resolve from the PoC and source, never guess lines; lines must lie inside the named functions.

Write one JSON record (single line) per group to the output file:
{"sample_id": "group:Gxx", "review_kinds": ["duplicate_group"], "verdict": "ok" (canonical member's current label is right as-is) | "fix" (canonical label needs changes) ,
 "canonical_sample_id": "...", "drop_sample_ids": ["... the other members ..."],
 "reason": "<short code>", "explanation": "<2-5 sentences citing file:line / PoC>", "evidence": [...],
 "fix": null OR {"dasp_category":..., "vuln_type":..., "vulnerable_functions":[...], "lines": {"<file relative to canonical source_dir_abs>":[ints]}, "rationale":"..."} (only fields that change),
 "confidence": "high"|"medium"|"low"}
Do not edit anything outside your folder ws13-dedup. Do not read <ref-phuclam clone> or ws11-ref72-crosscheck.
