# PoC files

Foundry test files from [DeFiHackLabs](https://github.com/SunWeb3Sec/DeFiHackLabs) commit `8a2b37f17377c1c7584cfbe63621dbe01200cfaf`, copied here so each labeled sample can be read next to its PoC. Layout: `poc/<incident>/<name>.sol`. When two PoCs in the same incident share a file name, the `src/test/<date>/` folder is prefixed (for example `2023-05_LW_exp.sol`).

These files remain under the DeFiHackLabs Apache License 2.0. See [LICENSE](LICENSE). The notices in each file are unchanged.

`labels/metadata.csv` links them on each row: `poc_path` is the path inside DeFiHackLabs; `repo_poc_path` is the path in this repository.

Trace evidence from the v7/v9 Foundry re-runs (121 incidents) is in [`traces/`](traces/): `trace_summary.csv`, `crosscheck.csv`, `v6_crosscheck.csv`, `review_candidates.csv`, compact `results/<incident>.json`, and [traces/REPORT.md](traces/REPORT.md). Raw `forge test -vvvv` logs are not included (they are large).

## How to run a PoC

The tests import interfaces and helpers from the DeFiHackLabs tree, so run them there, not from this folder alone.

```bash
git clone https://github.com/SunWeb3Sec/DeFiHackLabs
cd DeFiHackLabs
git checkout 8a2b37f17377c1c7584cfbe63621dbe01200cfaf

docker run --rm -v "$PWD":/work -w /work ghcr.io/foundry-rs/foundry \
  forge test --match-path src/test/2023-07/GYMNET_exp.sol -vvv
```

You need an archive RPC for the chain in the test (`vm.createSelectFork`). Set it through Foundry, for example `ETH_RPC_URL`, or the `[rpc_endpoints]` table in DeFiHackLabs' own `foundry.toml`. Do not commit API keys or private RPC URLs.
