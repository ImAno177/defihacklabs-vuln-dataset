# How to run the checks

From a clone of this repository (Python 3.10 or newer):

```bash
python3 -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt    # optional but recommended
python scripts/validate.py
```

`scripts/validate.py` finds the repository root from its own path, so it
also works as `python /path/to/scripts/validate.py` from another directory.
Without `requirements.txt` it still checks that every labeled file exists,
every line is in range, categories are valid, and the two label tables
agree. With `tree-sitter` and `tree-sitter-solidity` it also checks that
every labeled line is code (not a comment) and lies inside a function,
modifier, constructor or fallback.

The human-review sheet is `audit/SPOT_CHECK.csv`. Fill `reviewer_verdict`
and `reviewer_note` there; see the [How to audit](README.md#how-to-audit)
section of the README and `audit/SPOT_CHECK.md`. To rebuild the sheet
(same seed, same rows):

```bash
python scripts/make_spot_check.py
```

Do not commit API keys, tokens, `.env` files, or `kaggle.json`. Contract
source under `contracts/` is not relicensed; leave SPDX identifiers as they
are. Labels and documentation are CC BY 4.0; scripts are MIT (see
[LICENSE](LICENSE)).
