# RES-26 re-audit of all 780 vulnerable samples (2026-12-13)

Every vulnerable row was re-checked for (1) the root-cause type and (2) the labeled functions and lines in the stored source. Agent: Grok Build `grok-4.6`, reasoning `medium`, one fixed model, 3 parallel sessions. Pass 1 checked all 780 rows against source, PoC and Foundry traces. Pass 2, an independent session, re-checked every row pass 1 did not mark ok (63 rows). A change was applied only when pass 2 accepted or modified it and every proposed line matched the stored text. Rows that the professor reference sets (72/148/266) back with function agreement were not overwritten; disagreements are flagged.

Only the root-cause fields (`vuln_type_rootcause`, `dasp_rootcause`) and the functions/lines were changed. The main `vuln_type` / `dasp_category` (Notion rule) was not changed.

## Counts

| status | rows |
|---|---:|
| ok | 717 |
| needs_human_review | 7 |
| fixed | 21 |
| ok_after_pass2 | 31 |
| thay_disagreement_flagged | 4 |

Pass 1 verdicts: ok 717, unsure 7, fix_type 48, fix_lines 7, both 1

Pass 1 also judged the main Notion-derived vuln_type to be only an incident or vector name (for example flash_loan) on 169 rows. These are left unchanged; changing the main-label rule is a decision for the dataset owner.

## Root-cause type changes

| from | to | rows |
|---|---|---:|
| lack_of_ac_protection | business_logic_flaw | 3 |
| lack_of_ac_protection | incorrect_permissions | 2 |
| price_manipulation | business_logic_flaw | 2 |
| (empty) | misconfiguration | 2 |
| lack_of_ac_protection | denial_of_service | 1 |
| lack_of_ac_protection | insufficient_validation | 1 |
| arbitrary_swap_calldata | arbitrary_swap_calldata | 1 |
| price_manipulation | lack_of_slippage_protection | 1 |
| unprotected_role_grant | insufficient_validation | 1 |
| arithmetic+flash_loan | arithmetic | 1 |
| access_control | storage_collision | 1 |

## Changed, flagged and unsure rows

| status | sample_id | type change | function change | note |
|---|---|---|---|---|
| needs_human_review | ac_code4rena/2021-09-yaxis__M13 |  |  | Contest Controller.sol at cf7d944 omits manager.allowedVaults in addStrategy/removeStrategy while reorderStrategies has it; C4 M-13 is that missing vault allowlist. Stored M13_Controller.sol already h |
| fixed | ac_code4rena/2023-01-astaria__M32 | lack_of_ac_protection -> denial_of_service (denial_of_service) | transferWithdrawReserve -> transferWithdrawReserve |  |
| fixed | ac_code4rena/2023-05-maia__H30 | lack_of_ac_protection -> business_logic_flaw (other) |  |  |
| fixed | ac_code4rena/2023-05-maia__M19 | lack_of_ac_protection -> incorrect_permissions (access_control) |  |  |
| fixed | ac_code4rena/2023-06-stader__M1 | lack_of_ac_protection -> business_logic_flaw (access_control) |  |  |
| fixed | ac_code4rena/2023-07-axelar__M6 | lack_of_ac_protection -> insufficient_validation (access_control) |  |  |
| fixed | ac_code4rena/2023-07-axelar__M7 | lack_of_ac_protection -> business_logic_flaw (access_control) |  |  |
| fixed | ac_code4rena/2023-07-lens__M8 | lack_of_ac_protection -> incorrect_permissions (access_control) |  |  |
| needs_human_review | ac_code4rena/2023-07-pooltogether__M6 |  |  | C4 M-06 contest PrizePool.setDrawManager (4bc8a12) only reverts if drawManager!=0, so the first caller can set a malicious manager. Stored M6_PrizePool.sol:8034-8037 requires msg.sender==creator plus  |
| needs_human_review | ac_cve_extra/ethereum@0x1f88cac675a37b649646860746f25f58e21b99f2 |  |  | Stored NewIntelTechMedia.sol is pragma 0.4.25 and function NewIntelTechMedia(address) at :313 is a same-name constructor, not a runtime owner setter; there is no function NETM(). The PoC test_NewIntel |
| fixed | ac_helayliu/bsc@0x0fdfcfc398ccc90124a0a41d920d6e2d0bd8ccf5 | price_manipulation -> business_logic_flaw (other) |  |  |
| thay_disagreement_flagged | ac_helayliu/bsc@0x80a0d7a6fd2a22982ce282933b384568e5c852bf |  |  | thầy reference agrees with current label; not overwritten. MinterProxyV2.sol:683 swap is permissionless and :717-720 approves a caller-chosen target then target.functionCall(callData). Trace 20240415_ |
| thay_disagreement_flagged | ac_helayliu/bsc@0xa608985f5b40cdf6862bec775207f84280a91e3a |  |  | thầy reference agrees with current label; not overwritten. privilege_escalation is correct: the attacker becomes _uniswapV2Library then mints. reserveMultiSync at NGFSToken.sol:521-525 is gated by req |
| fixed | defihacklabs/base@0xec942be8a8114bfd0396a5052c36027f2ca6a9d0 |  -> misconfiguration (other) |  |  |
| fixed | defihacklabs/bsc@0x700ee24c350739e323dcf6a50ae3e7a3329c86ae | price_manipulation -> business_logic_flaw (other) |  |  |
| fixed | defihacklabs/bsc@0xb3a636ac4c271e6cd962cad98eae9cf71f5a49c8 |  | sellItem -> sellItem |  |
| fixed | defihacklabs/bsc@0xb6fa6f1dcd686f4a573fd243a6fabb4ba36ba98c | arbitrary_swap_calldata -> arbitrary_swap_calldata (access_control) |  |  |
| thay_disagreement_flagged | defihacklabs/bsc@0xc3b1b45e5784a8efececfc0be2e28247d3f49963 |  |  | thầy reference agrees with current label; not overwritten. OFT.sol nonblockingLzReceive1 :26-32 is public and _creditTo(_srcAddress, _nonce) mints with no LayerZero caller check. Ak1111_exp.sol calls  |
| fixed | defihacklabs/bsc@0xc748673057861a797275cd8a068abb95a902e8de | price_manipulation -> lack_of_slippage_protection (front_running) |  |  |
| fixed | defihacklabs/bsc@0xe9d1d2a27458378dd6c6f0b2c390807aed2217ca |  | removeLiability -> redeemAtomic|doRedeemAtomic|updateLiability |  |
| fixed | defihacklabs/ethereum@0x050163597d9905ba66400f7b3ca8f2ef23df702d |  | buy -> buy |  |
| fixed | defihacklabs/ethereum@0x2b9dc65253c035eb21778cb3898eab5a0ada0cce | unprotected_role_grant -> insufficient_validation (access_control) |  |  |
| fixed | defihacklabs/ethereum@0x4822d9172e5b76b9db37b75f5552f9988f98a888 |  | liquidateBorrow -> liquidateBorrow |  |
| thay_disagreement_flagged | defihacklabs/ethereum@0x50bd66d59911f5e086ec87ae43c811e0d059dd11 |  |  | thầy reference agrees with current label; not overwritten. sBold.sol swap :146 is permissionless and SwapLogic._execute :139 approves the adapter then :141 _adapter.call(_swapData) with attacker calld |
| fixed | defihacklabs/ethereum@0x6598dad18bda89a0e58a1f427c8cebc0de90f153 | arithmetic+flash_loan -> arithmetic (arithmetic) |  |  |
| fixed | defihacklabs/ethereum@0x85018cf6f53c8bbd03c3137e71f4fca226cda92c |  | depositAndBorrowApeAndStake -> depositAndBorrowApeAndStake |  |
| fixed | defihacklabs/ethereum@0xdd1778f71a4a1c6a0efebd8ae9f8848634ce1101 |  -> misconfiguration (other) |  |  |
| fixed | defihacklabs/polygon@0x56bcadff30680ebb540a84d75c182a5dc61981c0 | access_control -> storage_collision (other) |  |  |
| needs_human_review | ac_helayliu/ethereum@0x1bf68a9d1eaee7826b3593c20a0ca93293cb489a |  |  | Stored EthVault.impl.sol:102 withdraw takes (hubContract, fromChain, fromAddr, bytes toAddr, bytes token, bytes32s, uints, v, r, s) with no data argument. OrbitChain_exp.sol:16-28 and passing trace 20 |
| needs_human_review | ac_helayliu/bsc@0x1a62fe088f46561be92bb5f6e83266289b94c154 |  |  | landNFT.sol:1592 mint is gated by onlyMiner (modifier at :1346 require miner[msg.sender]==true). landNFT_exp.sol:38 calls IMiner(0x2e599883715D2f92468Fa5ae3F9aab4E930E3aC7).mint(to, amount); that Mine |
| needs_human_review | ac_helayliu/ethereum@0xc82bbe41f2cf04e3a8efa18f7032bdd7f6d98a81 |  |  | Forwarder.sol:42-53 execute verifies the typed signature and appends req.from to req.data, which is standard ERC2771 forwarding. TIME_exp.sol names Vulnerable Contract = TIME token 0x4b0E9a7d...; trac |
| needs_human_review | ac_helayliu/bsc@0x0ccee62efec983f3ec4bad3247153009fb483551 |  |  | Stored SwapXProxy.sol:66 swap forwards caller bytes via :88 swapXImpl.call{value: msg.value}(data). LaunchZone_exp.sol and 20230227_LaunchZone.log:93 never hit proxy 0x0ccee62...; they call unverified |

Per-row records: audit/res26_reaudit.csv. Agent outputs and scripts are kept outside the repo in res26-reaudit/ (out/, prompt.md, prompt_verify.md, apply.py).
