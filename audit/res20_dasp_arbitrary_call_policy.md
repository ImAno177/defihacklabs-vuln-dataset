# DASP for arbitrary-call bugs (RES-20, 2026-12-05)

Scope: the 21 rows whose `vuln_type` is `arbitrary_external_call` (16) or `input_validation+arbitrary_call` (5). Their `dasp_category` is split 15 `unchecked_low_level_calls` / 6 `access_control`. No label was changed in RES-20. This note records the rule the split follows and the evidence for the one open question.

## The rule the labels already follow

The split is deterministic, with no exceptions across the 21 rows:

| `dasp_category` | rows | `main_label_source` | `label_conflict` |
|---|---|---|---|
| `unchecked_low_level_calls` | 15 | `official_tag_v10` (upstream tag, no per-row review) | `false` |
| `access_control` | 6 | `rootcause` (per-row source review in `v10_needs_review`) | `true`, ruling in `conflict_note` |

Rule: an arbitrary-call row keeps the upstream/thầy tag `unchecked_low_level_calls` unless a row-level root-cause review showed that the strict DASP pattern (the return value of a low-level call is not checked) is absent. In that case the row is `access_control`, and the conflict is recorded with thầy's label quoted in `conflict_note`. Examples of those rulings: Rico `if (!ok) bubble(result)` (vat.sol:296), MulticallWithoutCheck `require(success)` (Multicall.sol:37), TIME `_msgSender()` spoofing, LeverageSIR callback authentication through transient storage.

Why the 6 were not moved to the majority: each one rests on a source-level ruling, while the 15 rest on an unreviewed tag. Overwriting a reviewed ruling with an unreviewed tag would lower label quality. thầy's original label stays recorded on every one of them (`professor_label_kept` convention).

## Open question (decision for the dataset owner and thầy)

Under the strict SmartBugs definition that README cites for `dasp_category`, the 12 `arbitrary_external_call` rows tagged `unchecked_low_level_calls` have the same property that moved the 6 to `access_control`. In every labeled function that makes a direct low-level call, the return value is checked:

| incident | labeled function | call and check |
|---|---|---|
| 20250813_BeefyZapRouter | `_executeSteps` | BeefyZapRouter.sol:182-183 `stepTarget.call{value}` then `if (!success) _propagateError(...)` |
| 20260407_SquidMulticallAllowanceDrain | `run` | SquidMulticall.sol:45-46 `call.target.call{value}` then `if (!success) revert CallFailed(...)` |
| 20221225_Rubic (2 rows) | `routerCallNative` | RubicProxy.sol:117 / :121 `AddressUpgradeable.functionCallWithValue` (reverts on failure) |
| 20230217_Dexible | `fill` | SwapHandler.sol:46-48 `rr.router.call(...)` then `if(!s)` |
| 20240228_Seneca | `_call` | Chamber2.sol:389-390 `callee.call{value}` then `require(success, ...)` |
| 20220326_Auctus | `_sellACOTokens` | ACOWriter.sol:135-136 `_exchange.call{value}` then `require(success, ...)` |

The other 5 (MixedSwapRouter `_processV3Callback`, YziAI `transferFrom`, ZeroExSettler `basicSellToPool`, SizeFlashLoanLooping `loopPositionWithFlashLoan`, RnsPay `_convert`) make no low-level call directly inside the labeled function; they were not traced further.

So the dataset uses `unchecked_low_level_calls` for arbitrary-call bugs by convention, matching thầy's references (eval/ref72_crosscheck_v7_report.md: 4 of 5 of thầy's `unchecked_low_level_calls` samples are arbitrary-call bugs, not unchecked return values). It does not mean the return value is unchecked. Moving the 12 to `access_control` would change about 63% of all 19 `unchecked_low_level_calls` rows and break the match with thầy's references. That is a taxonomy decision, not a factual correction, so it was left to the dataset owner. `vuln_type` already names the real bug class on every row.
