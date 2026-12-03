# PoC-trace report (ws9)

Generated 2026-12-03 07:13 ICT (Asia/Saigon). 121 incidents / 280 candidates, analysed from `ws8-coverage/new_samples_key.csv`. Workers ran in Docker (poc-grok / poc-agy, forge 1.10.1) behind a failover public-RPC proxy: Grok Build grok-4.6 medium (agent grok/grok2, 49 incidents, until a 402 quota), agy claude-sonnet-5-5-medium (agent agy, 11 incidents, until quota), agy gemini-4-hydrogen-medium (agent agy-h1/agy-h2, 61 incidents, stream-json, never `-p`, fresh process per 6-incident batch). Each wrote `results/<incident>.json` after reading `forge test -vvvv` traces. `trace_tool.py` produced machine facts. One result (20231011_BH) was downgraded to unclear by the orchestrator because its evidence is not in the stored log.

Raw `-vvvv` logs are not in this repository. Per-row tables live in the CSVs beside this file.

## PoC status

| status | incidents |
|---|---|
| pass | 91 |
| fail | 26 |
| fork_error | 3 |
| timeout | 1 |

## By chain

| chain | fail | fork_error | pass | timeout |
|---|---|---|---|---|
| arbitrum | 2 | 0 | 4 | 0 |
| base | 1 | 0 | 3 | 0 |
| bsc | 15 | 1 | 29 | 0 |
| ethereum | 7 | 2 | 50 | 0 |
| fantom | 0 | 0 | 2 | 0 |
| polygon | 1 | 0 | 3 | 1 |

## Non-pass incidents (reason as reported by the agent)

| incident | chain | status | reason |
|---|---|---|---|
| 20220214_BuildFinance | ethereum | fail | [FAIL: ERC20: transfer amount exceeds allowance] test() (block: 14235712) (gas: 804303) |
| 20220608_Optimism | ethereum | fork_error | vm.createSelectFork: failed to get block number: 10607735; latest block number: 160314785 (non-archive optimism RPC). Patch retry: tls handshake eof to optimism |
| 20230514_landNFT | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 28208132); landNFT.mint reverted mid-loop after minting tokenIds 824-916 (cause not shown in trace: possible MAX_ |
| 20250118_Paribus | arbitrum | fail | [FAIL: Transfer failed] testExploit() - pETH::borrow sends 12.59 ETH to ParibusExploit::receive which reverts (PoC contract has no receive/fallback); not an RPC |
| 20260515_AdsharesBridge | ethereum | fail | [FAIL: vm.createSelectFork: backend: failed replaying transaction; EVM error; unsupported transaction type 0x04] setUp() (gas: 0) |
| 20261001_FlashLoopAdapter | ethereum | fork_error | HTTP error 429 rate limit on RPC when fetching account 0xb27C52c7f84819e3157993489741cB60786aE330, causing [FAIL: EvmError: Revert] at 0xeA51d7853EEFb32b6ee06b1 |
| 20260604_ATM_Token | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 102072356) at ATM.transferFrom during farmer 0x92027964... sell (after ~19 successful farmer dumps); RPC timeouts |
| 20260302_Curve_LlamaLend | ethereum | fail | [FAIL: EvmError: Revert] testExploit() (block: 24566937) (gas: 54627995) - 0x07491D124ddB3Ef59a8938fCB3EE50F9FA0b9251::rate_write() returned EvmError: NotActiva |
| 20250805_MyCoinMaster | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 56555696) (gas: 37377) |
| 20240531_Liquiditytokens | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 39198657) (gas: 15215) |
| 20251020_SharwaFinance | arbitrum | fail | [FAIL: EvmError: Revert] test_exploit_sequence() (block: 391402007) — attackTx1 completed; attackTx2 Uniswap V3 exactInputSingle(WBTC->USDC) reverted after vm.r |
| 20261115_ChainGames | polygon | fail | [FAIL: EvmError: Revert] testExploit() (block: 97338783) (gas: 168548311) |
| 20260622_ATM | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 105692847) after pair.burn succeeded; leftover pair.swap -> WBNB.transfer reverted (RPC header-for-hash-not-found |
| 20260414_MONA_LisaVault | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 92429267) at ReferralRegistry.getDirectReferralCount during later NodeBuyer.setup (RPC header-for-hash-not-found) |
| 20211123_Ploutoz | bsc | fail | EvmError: Revert at 0xAd2d8F920A3795C1EeE47a00C1056c801eAaD18C.borrowOrTradeFromPool after RPC storage timeouts (sharedbackend failed to get storage for 0xAd2d8 |
| 20221201_APC | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 23527906); revert in pair 0x3DE032D5...::mint called from router addLiquidity inside APC.transferFrom hook |
| 20220412_ElephantMoney | bsc | fork_error | failed to get storage for 0xE283D0e3B8c102BAdF5E8166B73E02D96d92F688 ...: server returned an error response: error code -32000: all upstreams failed (3 runs; fi |
| 20230711_Libertify | polygon | timeout | forge test -vvvv text trace timed out (test_exit=124 after >900s), though forge test --json succeeded (test_json_exit=0, status=Success) |
| 20230227_LaunchZone | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 26024419); revert in final BISWAP Router swap (0x785E7667...::swap -> 0x095Cfb72...::swap), after the exploit ste |
| 20250813_coinbase | ethereum | fail | [FAIL: EvmError: Revert] testExploit() (block: 23134256) (gas: 45453533) - 0xDf31A70a21A1931e02033dBBa7DEaCe6c45cfd0f::execute returned EvmError: NotActivated |
| 20250610_Unverified_8490 | bsc | fail | [FAIL: EvmError: Revert] testPoC() (block: 51190821) (gas: 491517) |
| 20250528_Corkprotocol | ethereum | fail | [FAIL: EvmError: Revert] testPoC() (block: 22581019) (gas: 38022235) - EvmError: NotActivated inside 0x5287E8915445aee78e10190559D8Dd21E0E9Ea88::swap |
| 20260525_New_Market_Trading | ethereum | fail | [FAIL: custom error 0x567eb6a6: 00000000000000000000000000000000000000000000000000000000000000020000000000000000000000000000000000000000000000000000000000000002 |
| 20260421_KipseliPropAMM | base | fail | [FAIL: EvmError: Revert] testExploit() - inside PropAMMWrapper::quote staticcall, delegated helper 0x56c61113... runs many modexp precompile calls then hits `Ev |
| 20231101_SwampFinance | bsc | fail | [FAIL: EvmError: Revert] testExploit() at beltBNB.deposit -> 0x5AcE08Ff.updateStrategy (after vBNB.borrow succeeded on --force retry) |
| 20240915_WXETA | bsc | fail | [FAIL: EvmError: Revert] testPoC() (block: 42284161) (gas: 40635) |
| 20231202_bZxProtocol | ethereum | fail | [FAIL: EvmError: Revert] testExploit() (block: 18695728) (gas: 19746) |
| 20231011_BH | bsc | fail | [FAIL: EvmError: Revert] testExploit() at UnverifiedContract1.Upgrade |
| 20240608_YYStoken | bsc | fail | [FAIL: EvmError: Revert] testExploit() (block: 39436701) (gas: 64764) |
| 20240401_OpenLeverage | bsc | fail | [FAIL: HI0] testExploit() (block: 37470331) — payoffTrade reverts HI0 after rollFork; first tx (marginTrade/borrow/liquidate) completed |

## Candidate verdicts (from traces)

| is_victim | PoC passed | PoC not passed |
|---|---|---|
| yes | 87 | 16 |
| no | 103 | 37 |
| unclear | 3 | 34 |
| missing | 0 | 0 |

Roles: vulnerable_contract 71, token_only 68, exploit_path_infra 55, not_in_trace 31, fund_holder_victim 31, unclear 15, proxy_or_impl_of_victim 9.

`is_victim=yes` mixes roles: vulnerable_contract 71 + proxy_or_impl_of_victim 9 (code with the bug) and fund_holder_victim 31 (funds lost but bug elsewhere). For this dataset only the first two matter.

## Cross-check vs ws8-lab-key p1/p2 labels (560 rows)

`victim_mismatch` means the trace verdict yes/no disagrees with the label (labeled vs excluded). `function_mismatch` means both say victim but the function sets are disjoint. `proxy_shell` means the label excluded a proxy shell whose implementation the trace executes (not an error).

| mismatch | rows |
|---|---:|
| (none) | 407 |
| victim_mismatch (label=no, trace=yes) | 75 |
| proxy_shell | 49 |
| function_mismatch | 23 |
| victim_mismatch (label=yes, trace=no) | 6 |

Per-row table: [`crosscheck.csv`](crosscheck.csv).

## Non-pass by reason class

| class | n |
|---|---|
| EVM revert during PoC (cause not always attributable: stale/pruned state, PoC drift, or env) | 20 |
| RPC/state fetch (public archive limits) | 9 |
| timeout (text-trace run >900s; json run ok) | 1 |

## Cross-check vs v6 package

41 DeFiHackLabs rows among these candidates, in [`v6_crosscheck.csv`](v6_crosscheck.csv). Flags: 28 none, 7 `v6_function_not_in_trace_functions`, 5 `v6_internal_fn` (external entry shown in the trace; ok), 1 `v6_sample_but_trace_says_not_victim`.

## Review list

[`review_candidates.csv`](review_candidates.csv), 49 rows. A_* (4) = labeled vulnerable by p1/p2 but the trace says not victim. B_* (17) = both passes excluded the contract as a proxy shell but the trace hits it (the implementation source is the missing piece, not a wrong label). B2_* (28) = both excluded the contract as not vulnerable but the trace marks it victim. B2 rows with role `vulnerable_contract` (RoeFinance oracle 0x8a4236f5, EAC token, OrbitChain bridge, Hexotic, edel-xstock pool+oracle, TheRedVillage, NotionalFinance, StrongBlock) are the possible missed samples; the sources may be unverified-implementation or proxy mismatches. B2 `fund_holder_victim` rows were correctly excluded by p1/p2. B_* rows are not label errors: the trace confirms the proxy is the attacked entry; `implementation_at_hack` is what a sample would need.

## Notes

Agent verdicts were produced by LLM agents reading traces. Auto-check: every claimed in-trace or victim address was verified to appear in the stored json/log, with one exception that was downgraded (20231011_BH). Failed PoCs yield only partial-trace verdicts (see the "PoC not passed" column). Archive RPC probes used during the run are not included here.
