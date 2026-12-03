# How to run the checks

Python 3.10 or newer, from a clone of this repository:

```bash
python3 -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt    # optional; enables function-scope checks
python scripts/validate.py
```

`scripts/validate.py` finds the repository root from its own path, so it works from any directory. Without the packages in `requirements.txt` it still checks that every labeled file exists, every line is in range, categories are valid, and the two label tables agree. With `tree-sitter` and `tree-sitter-solidity` it also checks that every labeled line is code, not a comment, and lies inside a function, modifier, constructor or fallback.

Fill `reviewer_verdict` and `reviewer_note` in `audit/SPOT_CHECK.csv`. See [How to audit](README.md#how-to-audit) and `audit/SPOT_CHECK.md`. Rebuild the sheet with the same seed and rows: `python scripts/make_spot_check.py`.

Do not commit API keys, tokens, `.env` files, or `kaggle.json`. Contract source under `contracts/` is not relicensed; leave SPDX identifiers as they are. Labels and documentation are CC BY 4.0. Scripts are MIT. See [LICENSE](LICENSE).
