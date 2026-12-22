"""
01_generate_dataset.py
Synthetic finance data for the revenue reconciliation case study: financial year April 2025 to March 2026.
No real company, bank, gateway or customer data is used.

A clean set of books is built first. Then a known list of errors is introduced, each with a reason that happens in practice.
data/data_dictionary/planted_exceptions.csv records what was introduced, so the reconciliation can be marked like an exam.

Run:  python python/01_generate_dataset.py
"""
import csv, math
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path
import numpy as np
from gen_util import Exporter
rng = np.random.default_rng(20260331); ROOT = Path(__file__).resolve().parents[1]; X = Exporter(ROOT, rng); UTC = timezone.utc
D = lambda y, m, d=1, h=0: datetime(y, m, d, h, tzinfo=UTC); FY0, FY1 = D(2025, 4), D(2026, 4); MONTHS = [D(2025 + (3 + i) // 12, (3 + i) % 12 + 1) for i in range(12)]
CUR = {"United States": "USD", "Canada": "CAD", "United Kingdom": "GBP", "Australia": "AUD", "India": "INR", "United Arab Emirates": "AED", "Singapore": "SGD"}; SHARE = [.55, .11, .11, .08, .07, .05, .03]; FX0 = {"USD": 1, "CAD": .73, "GBP": 1.33, "AUD": .66, "INR": .0115, "AED": .2723, "SGD": .77}
CONTRACT = {("Stripe", "domestic"): (.029, .30), ("Stripe", "international"): (.044, .30), ("PayPal", "domestic"): (.0349, .49), ("PayPal", "international"): (.0499, .49), ("Razorpay", "domestic"): (.02, 0), ("Razorpay", "international"): (.03, 0)}
SEASON = [1.02, .96, .80, .80, 1.08, 1.24, 1.12, .98, .78, 1.12, 1.04, 1.02]; planted = defaultdict(lambda: [0, 0.0])
def plant(k, usd): planted[k][0] += 1; planted[k][1] += usd
iso = lambda t: t.strftime("%Y-%m-%d %H:%M:%S") if t else ""; hexid = lambda n: f"{int(rng.integers(16 ** n)):0{n}X}"
fx = {(i, c): (v if c == "USD" else float(f"{v * (1 + rng.normal(0, .010)):.4g}")) for i in range(12) for c, v in FX0.items()}; mi = lambda t: (t.year - 2025) * 12 + t.month - 4
tutors = []
for i in range(1150): r0 = round(float(np.clip(rng.normal(20.5, 4.2), 9, 38)), 2); ch = FY0 + timedelta(days=int(rng.integers(60, 330))) if rng.random() < .34 else None; tutors.append(dict(id=f"T{i+1:05d}", r0=r0, ch=ch, r1=round(r0 * float(rng.uniform(1.05, 1.18)), 2) if ch else None))
rate_at = lambda t, when: t["r1"] if t["ch"] and when >= t["ch"] else t["r0"]

orders, txns, lessons, refunds, opening, pays = [], [], [], [], [], []
def teach(sid, oid, t, n_left, price, tutor, start, stop_p):
    """Weekly lessons that draw down a package. Returns lessons used inside the year."""
    used, when, misses = 0, start, 0
    while used < n_left and when < FY1:
        r = rng.random(); st = "Completed" if r < .862 else "Student No Show" if r < .892 else "Cancelled by Student" if r < .957 else "Cancelled by Tutor" if r < .988 else "Tutor No Show"; at = when.replace(minute=0, second=0)
        lessons.append(dict(sid=sid, oid=oid, tid=tutor["id"], at=at, st=st, tutor=tutor)); used += st in ("Completed", "Student No Show")
        if rng.random() < stop_p: break
        when += timedelta(days=max(1, float(rng.normal(5.3, 1.4))))
    return used, when
for k in range(1050):                                            # packages sold before the year starts, partly used
    n = int(rng.choice([8, 12, 20, 40], p=[.35, .33, .24, .08])); left = int(rng.integers(1, n)); bought = FY0 - timedelta(days=int(min(rng.exponential(75) + 2, 360))); price = round(float(np.clip(rng.normal(31, 6), 9, 55)), 2); t = tutors[int(rng.integers(len(tutors)))]; oid, sid = f"ORD{k+1:06d}", f"S{int(rng.integers(1, 3000)):05d}"; opening.append([oid, sid, bought, n, left, price]); 
    if rng.random() < .82: teach(sid, oid, None, left, price, t, FY0 + timedelta(days=float(rng.uniform(0, 9))), .02)
oid_n = 1050; student_n = 3000
for i, m0 in enumerate(MONTHS):
    days = (MONTHS[i + 1] if i < 11 else FY1) - m0
    for _ in range(rng.poisson(690 * 1.017 ** i * SEASON[i])):
        oid_n += 1; oid = f"ORD{oid_n:06d}"; at = m0 + timedelta(seconds=float(rng.uniform(0, days.total_seconds()))); c = str(rng.choice(list(CUR), p=np.array(SHARE) / sum(SHARE))); cur = CUR[c]
        if rng.random() < .52 or student_n < 3100: student_n += 1; sid = f"S{student_n:05d}"
        else: sid = f"S{int(rng.integers(3001, student_n + 1)):05d}"
        n = int(rng.choice([4, 8, 12, 20], p=[.28, .37, .23, .12])); price = round(float(np.clip(rng.normal(32, 6.5) * (.46 if c == "India" else 1), 8, 60)), 2); disc = {4: 0, 8: .05, 12: .08, 20: .12}[n]; usd = round(n * price * (1 - disc), 2); r = fx[(i, cur)]; loc = round(usd / r, 2)
        gw = "Razorpay" if c == "India" else ("Stripe" if rng.random() < .78 else "PayPal"); reg = "domestic" if c in ("United States", "India") else "international"; ref = f"{ {'Stripe': 'ch_', 'PayPal': 'PP-', 'Razorpay': 'pay_'}[gw] }{hexid(12)}"
        o = dict(id=oid, sid=sid, c=c, at=at, n=n, usd=usd, cur=cur, loc=loc, gw=gw, ref=ref, reg=reg, status="Paid"); orders.append(o); charged = loc; u = rng.random()
        if u < .0042: plant("order marked paid, no money captured", usd); o["nocap"] = True
        elif u < .0068 and cur in ("CAD", "AUD", "SGD"): pass
        if not o.get("nocap") and cur in ("CAD", "AUD", "SGD") and rng.random() < .017: charged = round(usd, 2); plant("charged the USD figure in local currency", usd - charged * r)
        if not o.get("nocap"):
            pct, fix = CONTRACT[(gw, reg)]; wrong = gw == "Stripe" and c == "United States" and at >= D(2025, 11) and rng.random() < .30; p2 = CONTRACT[(gw, "international")][0] if wrong else pct; fee = round(charged * p2 + fix / r, 2)
            if wrong: plant("international fee charged on a US card", charged * r * (p2 - pct))
            txns.append(dict(ref=ref, gw=gw, type="charge", at=at + timedelta(seconds=float(rng.uniform(2, 90))), amt=charged, cur=cur, fee=fee, reg=reg))
            if rng.random() < .0030: txns.append(dict(ref=f"{ref[:3]}{hexid(12)}", gw=gw, type="charge", at=at + timedelta(minutes=float(rng.uniform(1, 9))), amt=charged, cur=cur, fee=fee, reg=reg, dup=oid)); plant("customer charged twice", usd)
            cb = at + timedelta(days=float(rng.uniform(12, 45)))
            if rng.random() < .0052 and cb < FY1: txns.append(dict(ref=ref, gw=gw, type="chargeback", at=cb, amt=-charged, cur=cur, fee=round(15 / r, 2), reg=reg)); plant("chargeback not posted to the ledger", usd)
        t = tutors[int(rng.integers(len(tutors)))]; refund = rng.random() < .046 and not o.get("nocap")
        if refund:
            used = int(rng.choice([0, 1, 2], p=[.72, .20, .08])); used = min(used, n - 1); before = len(lessons)
            if used: teach(sid, oid, None, used, price, t, at + timedelta(days=2), 0)
            used = sum(l["st"] in ("Completed", "Student No Show") for l in lessons[before:]); late = rng.random() < .16; day = float(rng.uniform(16, 70) if late else rng.uniform(1, 14.5)); req = at + timedelta(days=day)
            if used and lessons[-1]["at"] + timedelta(hours=6) > req: req = lessons[-1]["at"] + timedelta(hours=6); late = (req - at).total_seconds() > 15 * 86400
            unit = usd / n; right = round((n - used) * unit * .925, 2); why = None
            if req < FY1 - timedelta(days=3):
                amt, held = right, round((n - used) * unit * .075, 2)
                if late: plant("refund requested after the 15-day limit", right); why = "late"
                elif used and rng.random() < .42: amt = round(n * unit * .925, 2); held = round(n * unit * .075, 2); plant("refund paid for lessons already taught", amt - right); why = "used"
                elif rng.random() < .30: amt = round((n - used) * unit, 2); held = 0; plant("7.5% platform fee not withheld", amt - right); why = "fee"
                refunds.append(dict(oid=oid, req=req, done=req + timedelta(days=float(rng.uniform(.5, 3))), lessons=n - (0 if why == "used" else used), usd=amt, held=held, by=f"AG{int(rng.integers(1, 15)):02d}")); txns.append(dict(ref=ref, gw=gw, type="refund", at=refunds[-1]["done"], amt=-round(amt / r, 2), cur=cur, fee=0, reg=reg)); o["status"] = "Refunded"; o["used"] = used
        else:
            stop = float(rng.choice([.004, .03], p=[.7, .3])); used, when = teach(sid, oid, None, n, price, t, at + timedelta(days=float(rng.exponential(4)) + 1), stop)
            if used == n and rng.random() < .055 and when < FY1 - timedelta(days=20):
                for _ in range(int(rng.integers(1, 4))): lessons.append(dict(sid=sid, oid=oid, tid=t["id"], at=when.replace(minute=0, second=0), st="Completed", tutor=t)); when += timedelta(days=5); plant("lesson taught with no credit left", usd / n)
for _ in range(52):                                              # the gateway took the money, the order was never created
    t0 = FY0 + timedelta(days=float(rng.uniform(3, 358))); c = str(rng.choice(list(CUR), p=np.array(SHARE) / sum(SHARE))); cur = CUR[c]; r = fx[(mi(t0), cur)]; usd = round(float(np.clip(rng.lognormal(5.45, .5), 60, 900)), 2); gw = "Razorpay" if c == "India" else "Stripe"; reg = "domestic" if c in ("United States", "India") else "international"; pct, fix = CONTRACT[(gw, reg)]; loc = round(usd / r, 2)
    txns.append(dict(ref=f"{'pay_' if gw == 'Razorpay' else 'ch_'}{hexid(12)}", gw=gw, type="charge", at=t0, amt=loc, cur=cur, fee=round(loc * pct + fix / r, 2), reg=reg)); plant("money captured, no order created", usd)

# weekly settlements to the bank
txns.sort(key=lambda t: t["at"]); batch = defaultdict(list)
for t in txns: t["net"] = round(t["amt"] - t["fee"], 2); w = t["at"].isocalendar(); t["po"] = f"PO-{ {'Stripe': 'ST', 'PayPal': 'PY', 'Razorpay': 'RZ'}[t['gw']] }-{t['cur']}-{w[0]}W{w[1]:02d}"; batch[t["po"]].append(t)
deposits = []; big = [p for p, v in batch.items() if sum(x["net"] for x in v) * FX0[v[0]["cur"]] > 2500 and v[0]["at"] < D(2026, 2, 15)]; lost = set(rng.choice(sorted(big), 2, replace=False)); short = set(rng.choice(sorted(set(big) - lost), 4, replace=False))
for p, v in sorted(batch.items(), key=lambda kv: kv[1][-1]["at"]):
    net = round(sum(x["net"] for x in v), 2); cur = v[0]["cur"]; last = v[-1]["at"]; when = last + timedelta(days=7 - last.weekday() + int(rng.integers(0, 3)))
    if when >= FY1 + timedelta(days=14): continue
    if p in lost: plant("settlement never reached the bank", net * FX0[cur]); continue
    if p in short: cut = round(net * float(rng.uniform(.03, .07)), 2); plant("bank received less than the settlement", cut * FX0[cur]); net -= cut
    deposits.append([p, v[0]["gw"], when.date(), f"{net:.2f}", cur])

# tutor pay, one line per lesson
lessons = [l for l in lessons if FY0 <= l["at"] < FY1]; lessons.sort(key=lambda l: l["at"])
for k, l in enumerate(lessons):
    l["id"] = f"L{k+1:07d}"; t = l["tutor"]; r = rate_at(t, l["at"]); ok = l["st"] in ("Completed", "Student No Show"); amt = r
    if not ok:
        if l["st"] in ("Cancelled by Tutor", "Tutor No Show") and rng.random() < .085: plant("tutor paid for a lesson the tutor missed", r)
        else: continue
    elif t["ch"] and l["at"] < t["ch"] and (t["ch"] - l["at"]).days < 45 and rng.random() < .30: amt = t["r1"]; plant("new pay rate used before its start date", amt - r)
    pays.append([l["id"], l["tid"], l["at"].strftime("%Y-%m"), amt])
    if rng.random() < .0019: pays.append([l["id"], l["tid"], min(l["at"] + timedelta(days=28), FY1 - timedelta(days=1)).strftime("%Y-%m"), amt]); plant("same lesson paid twice to the tutor", amt)

# ---------------------------------------------------------------- messy exports
rows = []
for o in orders:
    ref = o["ref"]
    if rng.random() < .02: ref = f" {ref.lower()} "; X.hit("orders: gateway reference in lower case or with spaces")
    elif rng.random() < .009 and not o.get("nocap"): ref = ""; X.hit("orders: gateway reference missing")
    amt = f'{o["loc"]:.2f}'
    if rng.random() < .03 and o["loc"] >= 1000: X.hit("orders: amount stored with thousands separators"); amt = f'{o["loc"]:,.2f}'
    rows.append([o["id"], o["sid"], X.variant(o["c"], {"United States": ["USA"], "United Kingdom": ["UK"], "United Arab Emirates": ["UAE"]}, .1), iso(o["at"]), o["n"], f'{o["usd"]:.2f}', o["cur"], amt, X.variant(o["gw"], {"Stripe": ["stripe", "STRIPE"], "PayPal": ["Paypal"], "Razorpay": ["razorpay"]}, .08), ref, o["status"]])
X.duplicate(rows, .007, "orders: exact duplicate rows"); X.write("orders_raw", ["order_id", "student_id", "country", "created_at_utc", "lessons", "amount_usd", "currency", "amount_local", "gateway", "gateway_ref", "status"], rows)
rows = [[f"TX{k+1:06d}", t["ref"], t["gw"], t["type"], iso(t["at"]), f'{t["amt"]:.2f}', t["cur"], t["reg"], f'{t["fee"]:.2f}', f'{t["net"]:.2f}', t["po"]] for k, t in enumerate(txns)]; X.duplicate(rows, .004, "gateway: exact duplicate rows (report exported twice)")
X.write("gateway_transactions_raw", ["txn_id", "gateway_ref", "gateway", "type", "created_at_utc", "amount_local", "currency", "card_region", "fee_local", "net_local", "settlement_id"], rows)
X.write("bank_deposits_raw", ["settlement_id", "gateway", "deposit_date", "amount_local", "currency"], deposits); X.write("refunds_raw", ["refund_id", "order_id", "requested_at_utc", "paid_at_utc", "lessons_refunded", "refund_usd", "fee_withheld_usd", "agent_id"], [[f"RF{k+1:05d}", r["oid"], iso(r["req"]), iso(r["done"]), r["lessons"], f'{r["usd"]:.2f}', f'{r["held"]:.2f}', r["by"]] for k, r in enumerate(refunds)])
X.write("opening_credits", ["order_id", "student_id", "purchased_date", "lessons_bought", "lessons_left_1_apr_2025", "price_per_lesson_usd"], [[o[0], o[1], o[2].date(), o[3], o[4], f"{o[5]:.2f}"] for o in opening])
LV = {"Completed": ["completed", "Done"], "Student No Show": ["SNS"], "Tutor No Show": ["TNS"], "Cancelled by Student": ["Canceled by student"]}; rows = [[l["id"], l["sid"], l["oid"], l["tid"], iso(l["at"]), X.variant(l["st"], LV, .08)] for l in lessons]; X.duplicate(rows, .004, "lessons: exact duplicate rows"); X.write("lessons_raw", ["lesson_id", "student_id", "order_id", "tutor_id", "start_utc", "status"], rows, gz=True)
X.write("tutor_pay_lines_raw", ["pay_line_id", "lesson_id", "tutor_id", "pay_month", "amount_usd"], [[f"PL{k+1:07d}", p[0], p[1], p[2], f"{p[3]:.2f}"] for k, p in enumerate(sorted(pays, key=lambda p: p[2]))], gz=True)
X.write("tutor_rates", ["tutor_id", "rate_usd", "valid_from"], sum([[[t["id"], f'{t["r0"]:.2f}', "2024-01-01"]] + ([[t["id"], f'{t["r1"]:.2f}', t["ch"].date()]] if t["ch"] else []) for t in tutors], []))
X.write("gateway_contract", ["gateway", "card_region", "fee_pct", "fixed_fee_usd"], [[g, r, p, f] for (g, r), (p, f) in CONTRACT.items()]); X.write("fx_rates", ["rate_month", "currency", "usd_per_unit"], [[MONTHS[i].date(), c, v] for (i, c), v in fx.items()]); X.save_defects()
with open(ROOT / "data/data_dictionary/planted_exceptions.csv", "w", newline="") as fh: w = csv.writer(fh, lineterminator="\n"); w.writerow(["exception", "count", "value_usd"]); w.writerows([k, v[0], round(v[1], 2)] for k, v in sorted(planted.items()))
if __name__ == "__main__":
    print("orders", len(orders), "sales", round(sum(o["usd"] for o in orders)), "lessons", len(lessons), "tutor pay", round(sum(p[3] for p in pays))); print(open(ROOT / "data/data_dictionary/planted_exceptions.csv").read())
