# Agreement with thầy's reference files (counts only)

| file | entries | matched | function overlap | main DASP in reference categories |
|---|---:|---:|---:|---:|
| notion_marked (72) | 72 | 68 | 65/68 | 64/68 |
| high_confidence (148) | 148 | 139 | 127/139 | 122/139 |
| all (266) | 266 | 249 | 208/249 | 223/249 |

Not matched (reason from `labels/excluded.csv`):

| project | chain | address | reference category | reason |
|---|---|---|---|---|
| BabySwap | bsc | 0x5c9f1a9ced41ccc5dcecda5afc317b72f1e49636 | access_control | vuln_not_in_this_contract |
| MorphoBlue | ethereum | 0xbbbbbbbbbb9cc5e90e3b3af64bdaf62c37eeffcb | access_control | vuln_not_in_this_contract |
| SubQuerySettings | base | 0x7a68b10eb116a8b71a9b6f77b32b47eb591b6ded | access_control | vuln_not_in_this_contract |
| DxSale | bsc | 0xeb3a9c56d963b971d320f889be2fb8b59853e449 | access_control/unchecked_low_level_calls | source_mismatch |
| BiFi | ethereum | 0x808c3ba97268dbf9695b1ec10729e09c7e67a9e3 | access_control | proxy_impl_unverified |
| Premia | arbitrum | 0x45df5ea836a15b561937ae8373ab9ee984aea531 | access_control | proxy_impl_unverified |
| PancakeBunny | bsc | 0xed1443def66e4e8901377467d449499eaba1559a | arithmetic | vuln_not_in_this_contract |
| SafeDollar | polygon | 0xd4a7d5ca5232976ebf9c28b7231bfdbf4c4eee95 | arithmetic | vuln_not_in_this_contract |
| Spherax USDs | arbitrum | 0xd74f5255d557944cf7dd0e45ff521520002d5748 | arithmetic | proxy_impl_unverified |
| MidasCapitalXYZ | bsc | 0xf8527dc5611b589cbb365acacaac0d1dc70b25cb | arithmetic | proxy_impl_unverified |
| bZxProtocol | ethereum | 0x7f3fe9d492a9a60aebb06d82cba23c6f32cad10b | arithmetic | proxy_impl_unverified |
| Cream Finance | ethereum | 0x96cc0f947b6c8f4675159ea03144f8c17d5a2fc8 | reentrancy | source_mismatch |
| Cream Finance | ethereum | 0xff20817765cb7f73d4bde2e66e067e58d11095c2 | reentrancy | vuln_not_in_this_contract |
| Bacon Protocol | ethereum | 0xb827b209b388856f23845a56d8b34cf26fda171f | reentrancy | vuln_not_in_this_contract |
| Hundred Finance | gnosis | 0xf8d1677c8a0c961938bf2f9adc3f3cfda759a9d9 | reentrancy | vuln_not_in_this_contract |
| MidasCapital | bsc | 0x13a2eb858aa1ace895a2a89ac6afd48bd6b1f8d7 | reentrancy | address_not_in_poc |
| CowSwap | ethereum | 0x9008d19f58aabd9ed0d60971565aa8510560ab41 | unchecked_low_level_calls | vuln_not_in_this_contract |
