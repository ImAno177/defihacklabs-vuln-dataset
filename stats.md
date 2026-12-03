# Stats (v10, vulnerable samples only)

- Samples: 780

## By subset

| value | rows |
|---|---|
| defihacklabs | 641 |
| ac_code4rena | 73 |
| ac_helayliu | 46 |
| ac_cve_extra | 20 |

## By chain

| value | rows |
|---|---|
| ethereum | 302 |
| bsc | 295 |
| (none) | 73 |
| arbitrum | 30 |
| base | 26 |
| polygon | 18 |
| optimism | 12 |
| avalanche | 11 |
| fantom | 4 |
| blast | 2 |
| gnosis | 2 |
| flow | 1 |
| hyperliquid | 1 |
| linea | 1 |
| mantle | 1 |
| sei | 1 |

## DASP (main label)

| value | rows |
|---|---|
| other | 392 |
| access_control | 222 |
| arithmetic | 68 |
| reentrancy | 59 |
| unchecked_low_level_calls | 19 |
| front_running | 12 |
| bad_randomness | 7 |
| denial_of_service | 1 |

## DASP (root cause)

| value | rows |
|---|---|
| other | 440 |
| access_control | 230 |
| reentrancy | 59 |
| arithmetic | 43 |
| bad_randomness | 5 |
| front_running | 2 |
| denial_of_service | 1 |

## Fine category

| value | rows |
|---|---|
| access_control | 189 |
| other | 123 |
| price_manipulation | 114 |
| business_logic | 97 |
| input_validation | 71 |
| reentrancy | 50 |
| flash_loan | 50 |
| arithmetic | 26 |
| oracle | 19 |
| arbitrary_call | 17 |
| signature | 7 |
| bad_randomness | 7 |
| front_running | 3 |
| erc721_reentrancy | 2 |
| denial_of_service | 1 |
| storage_collision_reinitialization | 1 |
| missing_or_misconfigured_access_control | 1 |
| precision_loss_truncation | 1 |
| arbitrary_external_call | 1 |

## Label provenance

| value | rows |
|---|---|
| ai_only | 403 |
| cyberchainbench | 230 |
| ref72/cyberchainbench | 29 |
| ref148/cyberchainbench | 29 |
| ref148 | 27 |
| ref72 | 16 |
| professor_csv | 11 |
| professor_csv/cyberchainbench | 11 |
| professor_csv/ref72 | 10 |
| professor_csv/ref72/cyberchainbench | 9 |
| professor_csv/ref148/cyberchainbench | 3 |
| professor_csv/ref148 | 2 |

## Main label source

| value | rows |
|---|---|
| notion | 358 |
| defihacklabs_readme | 185 |
| helayliu_code4rena | 73 |
| official_tag_v10 | 61 |
| professor_csv | 44 |
| rootcause | 39 |
| helayliu_cve | 20 |

## Confidence

| value | rows |
|---|---|
| high | 714 |
| medium | 66 |

## Line agreement (p1 vs p2)

| value | rows |
|---|---|
| intersection | 551 |
| exact | 189 |
| adjudicated | 37 |
| single_pass | 3 |

## Audit status

| value | rows |
|---|---|
| ok | 748 |
| fixed | 22 |
| added_v10 | 8 |
| added | 2 |

## Proxy implementation check

| value | rows |
|---|---|
| rpc_match | 74 |
| agy_rpc:match | 13 |
| rpc_refetched_at_fork | 2 |
| fetched_at_fork | 1 |

## `dasp_notion_tag` counts (a row can have several)

| tag | rows |
|---|---|
| other | 381 |
| access_control | 215 |
| arithmetic | 77 |
| reentrancy | 61 |
| unchecked_low_level_calls | 35 |
| front_running | 16 |
| bad_randomness | 7 |
| time_manipulation | 1 |
| denial_of_service | 1 |

## Size

- Lines of Solidity per sample (min / median / max): (78, 1678, 261876)
- .sol files per sample (min / median / max): (1, 2, 2090)
- Labeled lines per sample (min / median / max): (1, 2, 10)
- Samples with labels in more than one file: 32
- Rows with `label_conflict`: 46
- DeFiHackLabs incidents with their own sample: 658
- human_corroborated: 377
- ref72_match nonempty: 67
- ref148_match nonempty: 137
- ref266_match nonempty: 233
- ccb_match true: 371
