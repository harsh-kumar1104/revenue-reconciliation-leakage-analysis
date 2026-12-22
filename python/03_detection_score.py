"""
03_detection_score.py
Marks the reconciliation. The generator keeps a list of every error it introduced. This compares that list with what the SQL found.
The SQL never reads the answer key. Run:  python python/03_detection_score.py
"""
import sys
from pathlib import Path
import pandas as pd
from db import query
ROOT = Path(__file__).resolve().parents[1]
key = pd.read_csv(ROOT / "data/data_dictionary/planted_exceptions.csv").set_index("exception"); found = query("SELECT lower(exception_type) AS exception, exception_type, count(*) AS found, sum(value_usd) AS found_usd FROM recon.exceptions GROUP BY 1, 2")
key.index = key.index.str.lower(); r = found.set_index("exception").join(key, how="outer").reset_index(drop=True).rename(columns={"count": "introduced", "value_usd": "introduced_usd"}); r["count_gap"] = r.found - r.introduced; r["value_gap_usd"] = (r.found_usd.astype(float) - r.introduced_usd).round(2)
r = r[["exception_type", "introduced", "found", "count_gap", "introduced_usd", "found_usd", "value_gap_usd"]].sort_values("introduced_usd", ascending=False); r.to_csv(ROOT / "analysis/query_results/py01_detection_score.csv", index=False); print(r.to_string(index=False))
print("introduced", int(r.introduced.sum()), "found", int(r.found.sum()))
if r.isna().any().any() or r.count_gap.abs().sum() > 5: sys.exit("The register and the answer key do not agree")
