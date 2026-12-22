"""
04_reconcile_pandas.py
Independent check: rebuilds the exception register, the bridge inputs and deferred revenue from the raw files in pandas, without any SQL table.
Run:  python python/04_reconcile_pandas.py
"""
import sys
from pathlib import Path
import numpy as np, pandas as pd
ROOT = Path(__file__).resolve().parents[1]; RAW, QR = ROOT / "data/raw", ROOT / "analysis/query_results"; rd = lambda f: pd.read_csv(RAW / f).drop_duplicates()
O, G, B, R, C0, L, P, TR, K, FX = (rd(f) for f in ("orders_raw.csv", "gateway_transactions_raw.csv", "bank_deposits_raw.csv", "refunds_raw.csv", "opening_credits.csv", "lessons_raw.csv.gz", "tutor_pay_lines_raw.csv.gz", "tutor_rates.csv", "gateway_contract.csv", "fx_rates.csv"))
E = {}; put = lambda name, v: E.__setitem__(name, (len(v), float(np.floor(np.asarray(v, float) * 100 + .5 + 1e-7).sum() / 100)))
O["at"] = pd.to_datetime(O.created_at_utc); O["loc"] = O.amount_local.astype(str).str.replace(",", "").astype(float); O["ref"] = O.gateway_ref.str.strip().str.lower(); O["gw"] = O.gateway.str.lower(); O["unit"] = O.amount_usd / O.lessons
G["at"] = pd.to_datetime(G.created_at_utc); G["ref"] = G.gateway_ref.str.lower(); G["m"] = G["at"].dt.strftime("%Y-%m-01"); G["gw"] = G.gateway.str.lower(); G = G.merge(FX, left_on=["m", "currency"], right_on=["rate_month", "currency"]); ch = G[G.type == "charge"].sort_values("at")
# match on the cleaned reference first, then on gateway, currency and time for orders without one
m = O[O.ref.notna()].merge(ch, on="ref", suffixes=("", "_g")); left = ch[~ch.txn_id.isin(m.txn_id)]; n = O[O.ref.isna()].merge(left, on=["gw", "currency"], suffixes=("", "_g")); n = n[(n.at_g >= n["at"]) & (n.at_g <= n["at"] + pd.Timedelta(minutes=5)) & ((n.amount_local_g - n["loc"]).abs().le(.01) | (n.amount_local_g - n.amount_usd).abs().le(.01))]
M = pd.concat([m, n]); M["ch_usd"] = M.amount_local_g * M.usd_per_unit; un = O[~O.order_id.isin(M.order_id)]; put("Order marked paid, no money captured", un.amount_usd); w = M[(M.amount_local_g - M["loc"]).abs() > .005 * M["loc"]]; put("Charged the USD figure in local currency", w.amount_usd - w.ch_usd)
sp = ch[~ch.txn_id.isin(M.txn_id)].copy(); d = sp.merge(M[["gw", "currency", "amount_local_g", "at_g"]], left_on=["gw", "currency", "amount_local"], right_on=["gw", "currency", "amount_local_g"]); d = d[(d["at"] > d.at_g) & (d["at"] <= d.at_g + pd.Timedelta(minutes=10))].txn_id.unique(); sp["usd"] = sp.amount_local * sp.usd_per_unit
put("Customer charged twice", sp[sp.txn_id.isin(d)].usd); put("Money captured, no order created", sp[~sp.txn_id.isin(d)].usd); cb = G[G.type == "chargeback"]; put("Chargeback not posted to the ledger", -cb.amount_local * cb.usd_per_unit)
f = ch.merge(K, on=["gateway", "card_region"]); exp = f.amount_local * f.fee_pct + f.fixed_fee_usd / f.usd_per_unit; x = f.fee_local - exp > .02; put("International fee charged on a US card", ((f.fee_local - exp.round(2)) * f.usd_per_unit)[x])
s = G.assign(nu=G.net_local * G.usd_per_unit).groupby("settlement_id").agg(net=("net_local", "sum"), nu=("nu", "sum")).join(B.set_index("settlement_id").amount_local); put("Settlement never reached the bank", s[s.amount_local.isna()].nu); z = s[(s.net - s.amount_local).abs() > .05]; put("Bank received less than the settlement", z.nu * (1 - z.amount_local / z.net))
L["at"] = pd.to_datetime(L.start_utc); L["st"] = L.status.str.lower().str.strip(); L["ok"] = L.st.isin(["completed", "done", "sns", "student no show"])
C = pd.concat([O.assign(day=O["at"].dt.normalize())[["order_id", "day", "lessons", "unit"]], C0.assign(day=pd.to_datetime(C0.purchased_date)).rename(columns={"lessons_left_1_apr_2025": "lessons", "price_per_lesson_usd": "unit"})[["order_id", "day", "lessons", "unit"]]]).set_index("order_id"); C["lapse"] = C.day + pd.DateOffset(months=12)
U = L[L.ok].sort_values(["order_id", "at", "lesson_id"]).copy(); U["no"] = U.groupby("order_id").cumcount() + 1; U = U.join(C[["lessons", "unit", "lapse"]], on="order_id"); rf = set(R.order_id); ex = U[(U.no > U.lessons) & ~U.order_id.isin(rf)]; put("Lesson taught with no credit left", ex.unit)
R = R.merge(O[["order_id", "at", "lessons", "unit"]], on="order_id"); R["used"] = R.order_id.map(U.groupby("order_id").size()).fillna(0); late = pd.to_datetime(R.requested_at_utc) > R["at"] + pd.Timedelta(days=15); over = ~late & (R.lessons_refunded > R.lessons - R.used); fee = ~late & ~over & (R.refund_usd > R.lessons_refunded * R.unit * .925 + .02)
put("Refund requested after the 15-day limit", R[late].refund_usd); put("Refund paid for lessons already taught", (R.refund_usd - (R.lessons - R.used) * R.unit * .925)[over]); put("7.5% platform fee not withheld", (R.refund_usd - R.lessons_refunded * R.unit * .925)[fee])
p = P.merge(L[["lesson_id", "at", "ok"]], on="lesson_id").sort_values(["lesson_id", "pay_month", "pay_line_id"]); p["copy"] = p.groupby("lesson_id").cumcount(); TR["valid_from"] = pd.to_datetime(TR.valid_from); p = pd.merge_asof(p.sort_values("at"), TR.sort_values("valid_from"), left_on="at", right_on="valid_from", by="tutor_id")
put("Tutor paid for a lesson the tutor missed", p[~p.ok & (p["copy"] == 0)].amount_usd); put("Same lesson paid twice to the tutor", p[p["copy"] > 0].amount_usd); e = p[p.ok & (p["copy"] == 0) & (p.amount_usd > p.rate_usd + .005)]; put("New pay rate used before its start date", e.amount_usd - e.rate_usd)
q = pd.read_csv(QR / "q03_exception_summary.csv").set_index("exception_type"); out = []
def add(k, a, b, tol): out.append(dict(kpi=k, sql=b, pandas=round(float(a), 2), match=abs(a - b) <= tol))
for k, (c, v) in E.items(): add(f"{k}: cases", c, q.cases[k], 0); add(f"{k}: USD", v, q.value_usd[k], max(.05, q.cases[k] * .0051))
# deferred revenue at each quarter end
V = U[(U.no <= U.lessons) & (U["at"].dt.normalize() < U.lapse)]; C["used"] = V.groupby("order_id").size(); C["used"] = C.used.fillna(0); r = R.set_index("order_id"); C["ref"] = r.lessons_refunded; C["ref"] = C.ref.fillna(0).clip(upper=C.lessons - C.used); C["paid"] = pd.to_datetime(r.paid_at_utc); dr = pd.read_csv(QR / "q18_deferred_roll_forward.csv").set_index("month").closing_usd
for mth in ("2025-06", "2025-09", "2025-12", "2026-03"):
    end = pd.Timestamp(mth) + pd.offsets.MonthBegin(1); n = V[V["at"] < end].groupby("order_id").size().reindex(C.index).fillna(0); bal = C.lessons - n - C.ref.where(C.paid < end, 0); bal = bal.where((C.lapse >= end) & (C.day < end), 0); add(f"deferred revenue at the end of {mth}", (bal * C.unit).sum(), dr[mth], .02)
out = pd.DataFrame(out); out.to_csv(QR / "py02_sql_vs_pandas.csv", index=False); print(f"{out.match.sum()} of {len(out)} values match")
if not out.match.all(): print(out[~out.match].to_string()); sys.exit(1)
