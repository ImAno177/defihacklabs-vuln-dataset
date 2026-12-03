# CyberChainBench overlap (counts only)

- CyberChainBench cases: 541
- Cases whose `vulnerable_address` or `proxy_address` is a sample address (or its implementation / a deduplicated twin) here: 388 (71.7%)
- Of those, CyberChainBench `function` equals one of our `vulnerable_functions`: 323 (83.2%)

| CCB type | cases | in this dataset | function equal | our DASP (main or root cause) agrees |
|---|---:|---:|---:|---:|
| accounting-error | 175 | 137 | 114 | n/a (no DASP class) |
| price-manipulation | 126 | 88 | 70 | n/a (no DASP class) |
| access-control | 97 | 48 | 42 | 41/48 |
| input-validation | 94 | 76 | 67 | n/a (no DASP class) |
| reentrancy | 49 | 39 | 30 | 27/39 |
