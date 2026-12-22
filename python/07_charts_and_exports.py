"""
07_charts_and_exports.py
Static charts for the README and report, and processed tables for BI tools. Run last:  python python/07_charts_and_exports.py
"""
from pathlib import Path
import pandas as pd
from chart_style import *
from db import query
ROOT = Path(__file__).resolve().parents[1]; QR, IMG, PRO = ROOT / "analysis/query_results", ROOT / "analysis/charts", ROOT / "data/processed"; PRO.mkdir(exist_ok=True)
b = pd.read_csv(QR / "q07_sales_to_bank_bridge.csv").set_index("n").usd; steps = [("Refunds", 6, BLUE), ("Gateway fees", 8, BLUE), ("On its way on 31 March", 10, BLUE), ("Settlements missing or short", 9, ORANGE), ("Chargebacks", 7, ORANGE), ("Orders with no money captured", 2, ORANGE), ("Wrong currency charged", 3, ORANGE), ("Charged twice, to return", 4, ORANGE), ("Money without an order", 5, ORANGE)]
v = [-b[i] for _, i, _ in steps]; fig, ax = figure(f"${(b[1] - b[12]) / 1000:,.1f}K lies between sales and the bank, and every step is known", "USD, April 2025 to March 2026. Blue is normal, orange is a problem. Only 13 cents stay unexplained.", h=4.7); fig.subplots_adjust(left=.26); hbar(ax, [s[0] for s in steps], v, [f"${x:,.0f}" if x >= 0 else f"-${-x:,.0f}" for x in v], [s[2] for s in steps]); ax.axvline(0, color="#c2c2c2", lw=1); ax.set_xlim(-34000, 116000); ax.spines["left"].set_visible(False); ax.set_xticks([0, 25000, 50000, 75000, 100000], ["$0", "$25K", "$50K", "$75K", "$100K"]); save(fig, IMG / "sales_to_bank_bridge.png")
p = pd.read_csv(QR / "q05_pareto.csv"); fig, ax = figure("Five problems hold 77% of the money and 28% of the cases", "Share of leakage value and share of cases, by exception type", h=6.2); clean(ax, "x"); fig.subplots_adjust(left=.34); y = list(range(len(p)))
for dy, c, col, n in ((-.19, "share_pct", BLUE, "Share of value"), (.19, "share_of_cases_pct", GREY, "Share of cases")):
    ax.barh([i + dy for i in y], p[c], height=.34, color=col, label=n); [ax.text(q + .35, i + dy, f"{q:.1f}%", va="center", fontsize=9.5, fontweight="bold" if dy < 0 else "normal") for i, q in zip(y, p[c])]
ax.invert_yaxis(); ax.set_yticks(y, p.exception_type, color=INK); ax.set_xlim(0, 36); ax.set_xticks(range(0, 31, 10), [f"{q}%" for q in range(0, 31, 10)]); ax.legend(frameon=False, loc="lower right"); save(fig, IMG / "value_against_cases.png")
t = pd.read_csv(QR / "q02_exact_match_trap.csv"); fig, ax = figure("A simple lookup would accuse 270 customers who did pay", "Orders reported as unpaid, by matching method", h=2.7); fig.subplots_adjust(left=.22); hbar(ax, list(t.method), list(t.flagged_unpaid), [f"{a.flagged_unpaid} orders, ${a.flagged_usd:,.0f}" for a in t.itertuples()], [GREY, BLUE]); ax.set_xlim(0, 400); ax.set_xticks([0, 100, 200, 300]); save(fig, IMG / "matching_trap.png")
d = pd.read_csv(QR / "q19_sales_vs_earned.csv"); fig, ax = figure("Sales are not revenue: cash comes first, lessons come later", "Net sales and earned revenue by month, USD", h=4.1); clean(ax)
for c, col, n in (("net_sales_usd", BLUE, "Net sales"), ("earned_usd", ORANGE, "Earned revenue")): ax.plot(d.month, d[c], color=col, lw=2, marker="o", ms=5, label=n)
ax.set_ylim(0, 270000); ax.set_yticks(range(0, 250001, 50000), [f"${q // 1000}K" for q in range(0, 250001, 50000)]); ax.legend(frameon=False, ncol=2, loc="lower right"); save(fig, IMG / "sales_and_earned_revenue.png")
r = pd.read_csv(QR / "q23_exception_register.csv"); r.to_csv(PRO / "exception_register.csv", index=False); k = dict(index=False, compression={"method": "gzip", "mtime": 0}); r = lambda c: f"round({c}, 2) AS {c}"
o = query(f"SELECT o.order_id, o.student_id, o.country, o.month, o.lessons, o.gateway, o.currency, {r('o.amount_usd').replace('AS o.', 'AS ')}, coalesce(m.match_tier, 'No charge found') AS match_tier, round(t.amount_usd, 2) AS charged_usd, round(t.fee_usd, 2) AS gateway_fee_usd, b.used AS lessons_taught, b.lessons_owed, round(b.lessons_owed * b.unit_usd, 2) AS deferred_usd FROM core.orders o LEFT JOIN recon.order_match m USING (order_id) LEFT JOIN core.txns t USING (txn_id) JOIN recon.credit_balance b USING (order_id) ORDER BY 1"); o.to_csv(PRO / "orders_reconciled.csv.gz", **k)
pd.read_csv(QR / "q18_deferred_roll_forward.csv").to_csv(PRO / "deferred_revenue_monthly.csv", index=False); print("orders", len(o))
