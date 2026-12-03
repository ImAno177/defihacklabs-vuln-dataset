# Stats (v9, vulnerable samples only)

- Samples: 772

## By subset

| value | rows |
|---|---|
| defihacklabs | 637 |
| ac_code4rena | 73 |
| ac_helayliu | 42 |
| ac_cve_extra | 20 |

## By chain

| value | rows |
|---|---|
| ethereum | 297 |
| bsc | 292 |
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
| other | 491 |
| access_control | 188 |
| reentrancy | 50 |
| arithmetic | 32 |
| bad_randomness | 7 |
| front_running | 3 |
| denial_of_service | 1 |

## DASP (root cause)

| value | rows |
|---|---|
| other | 439 |
| access_control | 226 |
| reentrancy | 57 |
| arithmetic | 42 |
| bad_randomness | 5 |
| front_running | 2 |
| denial_of_service | 1 |

## Fine category

| value | rows |
|---|---|
| access_control | 188 |
| other | 123 |
| price_manipulation | 114 |
| business_logic | 97 |
| input_validation | 71 |
| reentrancy | 50 |
| flash_loan | 50 |
| arithmetic | 26 |
| oracle | 19 |
| arbitrary_call | 16 |
| signature | 7 |
| bad_randomness | 7 |
| front_running | 3 |
| denial_of_service | 1 |

## Main label source

| value | rows |
|---|---|
| notion | 399 |
| defihacklabs_readme | 211 |
| helayliu_code4rena | 73 |
| professor_csv | 40 |
| rootcause | 29 |
| helayliu_cve | 20 |

## Confidence

| value | rows |
|---|---|
| high | 709 |
| medium | 63 |

## Line agreement (p1 vs p2)

| value | rows |
|---|---|
| intersection | 547 |
| exact | 187 |
| adjudicated | 35 |
| single_pass | 3 |

## Audit status

| value | rows |
|---|---|
| ok | 748 |
| fixed | 22 |
| added | 2 |

## Proxy implementation check

| value | rows |
|---|---|
| rpc_match | 71 |
| agy_rpc:match | 13 |
| rpc_refetched_at_fork | 2 |
| fetched_at_fork | 1 |

## `dasp_notion_tag` counts (a row can have several)

| tag | rows |
|---|---|
| access_control | 189 |
| arithmetic | 64 |
| reentrancy | 50 |
| unchecked_low_level_calls | 30 |
| front_running | 15 |
| bad_randomness | 6 |
| time_manipulation | 1 |
| denial_of_service | 1 |

## Size

- Lines of Solidity per sample (min / median / max): (78, 1678, 261876)
- .sol files per sample (min / median / max): (1, 2, 2090)
- Labeled lines per sample (min / median / max): (1, 2, 10)
- Samples with labels in more than one file: 32
- Rows with `label_conflict`: 29
- DeFiHackLabs incidents with their own sample: 654
