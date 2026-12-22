"""
06_build_dashboard.py
Writes dashboards/revenue_reconciliation_dashboard.html, a single file with the whole exception register inside. Run:  python python/06_build_dashboard.py
"""
from pathlib import Path
import pandas as pd
from dash_util import build
ROOT = Path(__file__).resolve().parents[1]; rd = lambda f: pd.read_csv(ROOT / "analysis/query_results" / f)
r, s, b, f, a, d, m, h = (rd(x) for x in ("q23_exception_register.csv", "q03_exception_summary.csv", "q07_sales_to_bank_bridge.csv", "q08_fee_audit_by_month.csv", "q14_refund_errors_by_agent.csv", "q19_sales_vs_earned.csv", "q06_monthly_leakage.csv", "q04_headline.csv"))
months, owners, types = sorted(r.month.unique()), sorted(r.owner.unique()), s.exception_type.tolist(); code = {"Money not received": 0, "Overpaid by us": 1, "We owe a customer": 2}; u = b.set_index("n").usd; close = rd("q18_deferred_roll_forward.csv").closing_usd
bridge = [["Refunds", -u[6], 0], ["Gateway fees", -u[8], 0], ["On its way on 31 March", -u[10], 0], ["Settlements missing or short", -u[9], 1], ["Chargebacks", -u[7], 1], ["Orders without money", -u[2], 1], ["Wrong currency charged", -u[3], 1], ["Double charges, to return", -u[4], 1], ["Money without an order", -u[5], 1]]
build(ROOT, "revenue_reconciliation_dashboard.html", dict(months=months, owners=owners, types=types, dir=[code[x] for x in s.direction], sales=m.sales_usd.tolist(), orders=int(h.orders[0]), gap=float(u[13]), bank=float(u[12]), between=float(u[1] - u[12]), bridge=[[n, round(float(v), 2), k] for n, v, k in bridge],
      reg=dict(t=r.exception_type.map(types.index).tolist(), m=r.month.map(months.index).tolist(), o=r.owner.map(owners.index).tolist(), v=r.value_usd.tolist(), r=r.reference.tolist()), fee=f[["wrong_rate_pct", "effective_fee_pct", "contract_fee_pct", "overcharge_usd"]].values.tolist(), agents=a[["agent_id", "refunds", "errors", "error_pct", "overpaid_usd"]].values.tolist(), team=float(a.team_error_pct[0]), **{"def": [[x, y, z] for x, y, z in zip(d.net_sales_usd, d.earned_usd, close)]}))
