# Cross-check: phuclam1908/DeFiHackLabs-dataset `vulnerabilities_notion_marked.json` vs our v7

Date: 2026-12-03 (Asia/Saigon). Read-only; nothing was pushed and the Kaggle dataset was not touched. Reference commit `464affed98f1eef93894936e95a9dd19551d4b6a` (2026-11-23), cloned to `<ref-phuclam clone>`. Our side: `ws6-assemble/pkg` (v7, 798 vulnerable rows, labels.csv/excluded.csv). Scripts: `crosscheck.py`, `finalize.py`. Per-sample table: `crosscheck.csv` (72 rows; `verdict` and `judgment` hold the call).

## 1. What the file contains

72 entries, all `line_source = notion_marked`. Each is one contract, one flattened `.sol` file, and 1+ labels (function declaration line + `function_range`). Ours marks root-cause statement lines, so comparison is at function level. For all 72, the declaration line starts a function whose name equals the `functions` field (0 mismatches).

By sample (`path` folder / first category), counts match thầy's numbers exactly: access_control 27, arithmetic 21, reentrancy 12, unchecked_low_level_calls 5, front_running 4, bad_randomness 2, denial_of_service 1 = 72. time_manipulation 0, short_addresses 0.

Label entries (not samples): 87 = access_control 28, arithmetic 26, reentrancy 17, unchecked_low_level_calls 8, front_running 4, bad_randomness 3, denial_of_service 1. 61 samples have 1 label, 9 have 2, 1 has 3, 1 has 5. Two samples have two categories: Carrot (access_control + unchecked_low_level_calls) and RedKeysCoin (arithmetic + bad_randomness, line 211 labeled twice).

Chains: bsc 33, eth 29, arb 3, base 2, opt 2, poly 1, avax 1, gnosis 1. Address sources: notion_code_link 44, poc_header 23, poc_body_name_match 4, manual_override 1.

## 2. Paths

`path` is `dataset/<category>/<chain>_<addr>.sol`, relative to `smartbugs_format/`, not the repo root. With that prefix, 72/72 exist; without it, none resolve. That is the "broken path" thầy meant. Fixed path: `ref_path_fixed`. Multi-file sources are in `<category>/<chain>@<addr>/` at the repo root (72/72, with `config.json`). Chain codes (eth/arb/opt/poly/avax) were mapped to ours (ethereum/arbitrum/optimism/polygon/avalanche). Incident name is not stored; the PoC URL in `source` was mapped via our DeFiHackLabs inventory (72/72).

## 3. Matching to v7

62 of 72 matched (86%); 10 did not.

- 57 by chain + address (38 defihacklabs, 19 ac_helayliu).
- 4 by "reference address = implementation of our proxy sample" (SNOOD, Platypus, PancakeBunny, GYMNetwork 0x0288...). v7 keys the proxy; the ref keys the implementation.
- 1 by same incident + same contract name at another address (GYMNetwork 0xb131c1cc..., another GymSinglePool deployment not in the PoC).

Matched subsets: defihacklabs 43, ac_helayliu 19 (the professor's Access Control CSV rows). These are mostly the same contracts, so the ref's 19 ac_helayliu hits are partly the same source of truth as ours.

## 4. Agreement on the 62 matched

| Metric | All 62 | defihacklabs 43 | ac_helayliu 19 |
|---|---|---|---|
| Same contract (name; proxy-vs-impl name differences counted as miss) | 60 (96.8%) | 41 | 19 |
| DASP category (our `dasp_category` is one of the ref categories) | 43 (69.4%) | 24 (55.8%) | 19 (100%) |
| Function overlap (≥1 common name) | 58 (93.5%) | 39 (90.7%) | 19 (100%) |
| Function sets exactly equal | 37 (59.7%) | 20 | 17 |
| Our bug line sits inside a ref-labeled function (by enclosing function) | 56 (90.3%) | 38 | 18 |
| Our bug line text found inside the ref `function_range` text (>0 lines) | 55 (88.7%) | 37 | 18 |
| Ref declaration line is itself one of our bug lines | 20 (32.3%) | 7 | 13 |
| Ref labeled-range lines present in our source (≥99% by normalised content) | 60 (96.8%) | 41 | 19 |
Mean function Jaccard 0.76. The last row means the source text is the same file in 60/62. Exceptions: SafeMoon (wrong implementation version in the ref) and the second GYM deployment (80%). Lines were compared by normalised content (whitespace and `//` comments stripped), not line numbers: the ref is a flattened file, ours is the original tree.

Category confusion (ref first category to v7 DASP), 62 matched: access_control to access_control 25, arithmetic to arithmetic 7, arithmetic to other 10, unchecked_low_level_calls to other 4, access_control to other 2, front_running to front_running 2, front_running to other 2, reentrancy to reentrancy 5, reentrancy to other 1, bad_randomness to bad_randomness 2, arithmetic to bad_randomness 1 (RedKeys, resolved by its second ref category), denial_of_service 1. All 19 mismatches are `other` in v7. The ref maps Notion tags straight to DASP (Miscalculation/Math to arithmetic, Arbitrary call to unchecked_low_level_calls, Sandwich/Slippage to front_running). We keep price manipulation, business logic, arbitrary call, signature, etc. as DASP `other` with a finer `vuln_category`.

## 5. Notable disagreements

Verdicts on the 62: agree 34 (+6 where v7 is finer or broader), v7 better 13, ambiguous 6, v7 right (wrong ref version) 1, ref better 1, disputed 1. Full list: `crosscheck.csv` (`verdict`, `judgment`).

| sample | call | note |
|---|---|---|
| SafeMoon | v7 right | Ref labels `burn(uint256) onlyWhitelistMint` on the current (patched) implementation. The PoC (`safeMoon_exp.sol`) calls `burn(address from,uint256)` (interface line 26, calls 112-113), present only in the hack-time implementation (0x8e7877fe..., in v7). Ref source version is wrong. |
| MidasCapital (ref only) | ref wrong | 0x13a2eb85... is the implementation of the June 2023 MidasCapitalXYZ BSC proxy `0xf8527dc5`, not the January 2023 polygon incident (PoC forks polygon; address not in it). |
| PancakeBunny | ref better on function | Ref marks `valueOfAsset` (spot-reserve valuation). v7 marks `mintForV2`, where that value is used, though v7's rationale names `valueOfAsset`. Worth adding `valueOfAsset` (source already in the package). |
| Dexible | v7 better on function | ws9 PoC trace (pass) shows `fill` and `selfSwap`. v7 lists both; the ref lists only `fill`. |
| Sushi (ref `processRoute`), Nomad (ref `process`), Sonne | mixed | Ref marks the entry or calculation site; v7 marks the inner root-cause site(s). v7 is more complete for Sushi and Nomad. Sonne is ambiguous (rate calculation vs rounding use). |
| 13 arithmetic / arbitrary-call rows | v7 better | PancakeHunny, Nimbus, Zeed, DPC, RL Token, HEALTH, Platypus, DYNA are business-logic miscalculations, not integer overflow. Auctus, Dexible, MixedSwapRouter, Dough Finance are arbitrary external calls, not unchecked return values. Only Nimbus is arguably arithmetic. |
| Ambiguous category | ambiguous | Nomad; LegendaryMoneyMonNft (ref access_control follows a Notion tag; v7 root cause is signature bypass); SNOOD; NeverFall (Sandwich); BabyDogeCoin02 (Slippage; ref front_running is reasonable at DASP level); Sonne. |
| GoodDollar | disputed | Ref reentrancy (Notion); v7 root cause "unvalidated interest donation" (conflict row). Same function and lines. Not in the ws9 PoC set, so no tie-break by trace. |

Only 4 of the 72 incidents were in the ws9 PoC-trace set (matched by date + name prefix: Dexible matched; Cream, Midas, Rico unmatched). No trace evidence for the rest.

## 6. Ref samples missing from v7 (10 of 72)

| Ref sample | Why not in v7 | Call |
|---|---|---|
| Uranium (UraniumFactory `swap`) | Ref address is the Factory, whose flattened file contains `UraniumPair`. | Covered: v7 has UraniumPair `0x9b9bad4c` `swap`. |
| Rari/Fei (`borrowFresh`) | Different address. | Covered: v7 has the CEtherDelegator implementation, `borrowFresh`. |
| Orion (`doSwapThroughOrionPool`) | Different address. | Covered: v7 ExchangeWithAtomic labels the same function. |
| Omni NFT (NToken `burn`) | v7 has Pool `executeWithdrawERC721`. | Same incident, different site. |
| Hundred Finance gnosis (PermittableToken `transfer`) | v7 has CEther/CErc20Delegate `borrowFresh`. | Complementary sites. Ref address is not in the PoC. |
| SafeDollar (MTokenERC777 `_move`) | v7 has SdoRewardPool `deposit`. | Unresolved. Ref address is not in the PoC. |
| HundredFinance opt (CErc20Delegate `redeemFresh`) | v7: no victim address / proxy shell only. | v7 gap. Ref has verified implementation source. Address not in PoC, check first. |
| Cream (Amp `_transferByPartition`) | v7 labelers disagreed (p1 vs p2) on crAMP/crETH borrow reentrancy and dropped it at merge. | v7 gap, disputed contract. PoC trace: victim is crETH/crAMP `borrow()`. |
| Rico (BankDiamond `flash`) | v7: Sourcify proxy shell, p1 vuln_not_in_contract, p2 source_mismatch. | v7 gap. Ref has the diamond source with `flash(address,bytes)`; PoC trace (pass) confirms `0x598c6c1c.flash()`. Good candidate to add. |
| MidasCapital | Ref is wrong (see above). | Do not add. |
Candidates to add after verification: Rico, Cream (decide the contract), HundredFinance opt. Not auto-added.

## 7. Other data-quality problems in the reference

Covered above: the broken `path` prefix (section 2), SafeMoon's patched source, and MidasCapital's wrong incident (section 5). Also:

- 13 of 72 addresses are not in the PoC file (`address_source` mostly `notion_code_link`); several are proxy implementation addresses.
- DPC `date` is 20220910; the inventory has 20220909. BabyDogeCoin02 is the same token as the May 2023 incident.
- Of 21 "arithmetic" samples, 10 are DASP `other` in v7 with a business-logic rationale, not overflow. 4 of 5 "unchecked_low_level_calls" are arbitrary-call bugs, not unchecked return values.
- The label is the function declaration line, not the buggy statement, so line-level metrics are not meaningful; use `function_range` or function names.
- Labels are the first marked Notion point: a single function, sometimes only the entry (processRoute, process), sometimes just the callee (recoverSigner).
- `address` has mixed-case checksum in some rows; `name` is lowercase.
- Only the current Etherscan implementation was used; hack-time implementation was not checked.
- The set is flattened, so file/line numbers differ from ours (compared by content here).

## 8. Recommendation

Do not treat the 72 as a clean reference set as they stand. Function and file overlap with v7 is high (function overlap 93.5%, line-in-function 90.3%, same source 96.8%), but DASP agreement is only 69.4% on the 62 matches (55.8% outside the professor's AC rows), and the ref has real errors (SafeMoon, Midas, 13 addresses outside the PoC).

Use it as a second-opinion set at function level after applying the path prefix, dropping or fixing MidasCapital and SafeMoon, and relabeling category with root cause instead of the Notion-tag map. At function level, 58 of the 62 matched overlap with v7. Hand-check the 9 rows with verdict `ambiguous`, `disputed`, `ref better` or `v7 right`. Treat the 10 unmatched as out of scope until fixed.

v7 fixes worth making (not applied; this was a read-only task): (a) add `valueOfAsset` to PancakeBunny; (b) investigate adding Rico, Cream, HundredFinance opt from the ref source after address-vs-PoC checks; (c) decide GoodDollar's category with a PoC trace; (d) consider giving our DASP `other` rows a second field that mirrors the Notion-tag DASP (arithmetic/front_running/unchecked); (e) map BabyDogeCoin02 as a separate incident (same contract).

v7 labels were not wrong in a way that needs a revision for any of the 62 matches. Where the ref is better: 1 function (PancakeBunny) and the 3 missing contracts above.
