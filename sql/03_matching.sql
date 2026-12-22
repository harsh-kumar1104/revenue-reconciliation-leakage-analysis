-- 03_matching.sql
-- Orders against gateway charges, in three passes. Each pass only sees what the earlier ones left over.
SET timezone = 'UTC';
DROP SCHEMA IF EXISTS recon CASCADE; CREATE SCHEMA recon;
CREATE TABLE recon.order_match AS
SELECT o.order_id, t.txn_id, '1 Exact reference' AS match_tier FROM core.orders o JOIN core.txns t ON t.type = 'charge' AND t.raw_ref = o.raw_ref;
INSERT INTO recon.order_match SELECT o.order_id, t.txn_id, '2 Reference after clean-up' FROM core.orders o JOIN core.txns t ON t.type = 'charge' AND t.ref_key = o.ref_key WHERE NOT EXISTS (SELECT 1 FROM recon.order_match m WHERE m.order_id = o.order_id);
-- No reference at all: same gateway, currency and amount, charged within 5 minutes, and only when exactly one candidate exists on both sides.
INSERT INTO recon.order_match
SELECT order_id, txn_id, '3 Amount, currency and time' FROM (
    SELECT o.order_id, t.txn_id, count(*) OVER (PARTITION BY o.order_id) AS c1, count(*) OVER (PARTITION BY t.txn_id) AS c2
    FROM core.orders o JOIN core.txns t ON t.type = 'charge' AND t.gateway = o.gateway AND t.currency = o.currency AND abs(t.amount_local - o.amount_local) <= 0.01 AND t.created_at BETWEEN o.created_at AND o.created_at + interval '5 minutes'
    WHERE o.ref_key IS NULL AND NOT EXISTS (SELECT 1 FROM recon.order_match m WHERE m.txn_id = t.txn_id)) c WHERE c1 = 1 AND c2 = 1;
-- An order without a reference where the customer was charged a different amount: accept the only charge inside 5 minutes for that gateway and currency.
INSERT INTO recon.order_match
SELECT order_id, txn_id, '3 Amount, currency and time' FROM (
    SELECT o.order_id, t.txn_id, count(*) OVER (PARTITION BY o.order_id) AS c1, count(*) OVER (PARTITION BY t.txn_id) AS c2
    FROM core.orders o JOIN core.txns t ON t.type = 'charge' AND t.gateway = o.gateway AND t.currency = o.currency AND abs(t.amount_local - o.amount_usd) <= 0.01 AND t.created_at BETWEEN o.created_at AND o.created_at + interval '5 minutes'
    WHERE o.ref_key IS NULL AND NOT EXISTS (SELECT 1 FROM recon.order_match m WHERE m.txn_id = t.txn_id OR m.order_id = o.order_id)) c WHERE c1 = 1 AND c2 = 1;
ALTER TABLE recon.order_match ADD PRIMARY KEY (order_id), ADD UNIQUE (txn_id);

-- Lessons numbered inside each order, so a lesson beyond the credits bought is easy to see.
CREATE TABLE recon.lesson_credit AS
SELECT l.*, c.credits, c.unit_usd, c.source, c.lapses_on, row_number() OVER (PARTITION BY l.order_id ORDER BY l.start_at, l.lesson_id) AS credit_no, r.refund_id IS NOT NULL AS was_refunded
FROM core.lessons l JOIN core.credits c USING (order_id) LEFT JOIN core.refunds r USING (order_id) WHERE l.uses_credit;
CREATE TABLE recon.settlements AS
SELECT t.settlement_id, min(t.gateway) AS gateway, min(t.currency) AS currency, max(t.month) AS month, count(*) AS txns, sum(t.net_local) AS net_local, sum(t.net_usd) AS net_usd, min(d.amount_local) AS bank_local, coalesce(min(d.amount_local), 0) / nullif(sum(t.net_local), 0) AS bank_ratio, min(d.deposit_date) AS deposit_date
FROM core.txns t LEFT JOIN core.deposits d USING (settlement_id) GROUP BY 1;

-- The exception register: one row per problem, valued in USD, with who owes whom.
CREATE TABLE recon.exceptions AS
WITH usd AS (SELECT m.order_id, m.txn_id, o.amount_usd AS order_usd, t.amount_usd AS charge_usd, o.amount_local, t.amount_local AS charge_local, o.month, o.gateway, o.country FROM recon.order_match m JOIN core.orders o USING (order_id) JOIN core.txns t USING (txn_id)),
spare AS (SELECT t.* FROM core.txns t WHERE t.type = 'charge' AND NOT EXISTS (SELECT 1 FROM recon.order_match m WHERE m.txn_id = t.txn_id)),
-- A spare charge is a double charge when the same amount was matched to an order in the ten minutes before it.
dup AS (SELECT DISTINCT ON (s.txn_id) s.txn_id, m.order_id FROM spare s JOIN core.txns t ON t.type = 'charge' AND t.gateway = s.gateway AND t.currency = s.currency AND t.amount_local = s.amount_local AND s.created_at > t.created_at AND s.created_at <= t.created_at + interval '10 minutes' JOIN recon.order_match m ON m.txn_id = t.txn_id ORDER BY s.txn_id, t.created_at DESC),
taught AS (SELECT order_id, count(*) AS used FROM core.lessons WHERE uses_credit GROUP BY 1),
rf AS (SELECT r.*, o.created_at, o.lessons, o.unit_usd, o.gateway, coalesce(t.used, 0) AS used FROM core.refunds r JOIN core.orders o USING (order_id) LEFT JOIN taught t USING (order_id)),
pay AS (SELECT p.*, l.status, l.uses_credit, l.start_at, r.rate_usd, row_number() OVER (PARTITION BY p.lesson_id ORDER BY p.pay_month, p.pay_line_id) AS copy_no FROM core.pay_lines p JOIN core.lessons l USING (lesson_id) JOIN core.tutor_rates r ON r.tutor_id = p.tutor_id AND l.start_at::date >= r.valid_from AND l.start_at::date < r.valid_to)
SELECT 'Order marked paid, no money captured' AS exception_type, 'Orders to gateway' AS area, 'Money not received' AS direction, o.month, o.gateway, o.order_id AS reference, round(o.amount_usd, 2) AS value_usd FROM core.orders o WHERE NOT EXISTS (SELECT 1 FROM recon.order_match m WHERE m.order_id = o.order_id)
UNION ALL SELECT 'Charged the USD figure in local currency', 'Orders to gateway', 'Money not received', month, gateway, order_id, round(order_usd - charge_usd, 2) FROM usd WHERE abs(charge_local - amount_local) > 0.005 * amount_local
UNION ALL SELECT 'Customer charged twice', 'Orders to gateway', 'We owe a customer', s.month, s.gateway, d.order_id, round(s.amount_usd, 2) FROM spare s JOIN dup d USING (txn_id)
UNION ALL SELECT 'Money captured, no order created', 'Orders to gateway', 'We owe a customer', s.month, s.gateway, s.raw_ref, round(s.amount_usd, 2) FROM spare s WHERE NOT EXISTS (SELECT 1 FROM dup d WHERE d.txn_id = s.txn_id)
UNION ALL SELECT 'Chargeback not posted to the ledger', 'Orders to gateway', 'Money not received', t.month, t.gateway, coalesce(o.order_id, t.raw_ref), round(-t.amount_usd, 2) FROM core.txns t LEFT JOIN core.orders o ON o.ref_key = t.ref_key WHERE t.type = 'chargeback'
UNION ALL SELECT 'International fee charged on a US card', 'Gateway fees', 'Overpaid by us', t.month, t.gateway, t.raw_ref, round((t.fee_local - round(t.amount_local * c.fee_pct + c.fixed_fee_usd / t.usd_per_unit, 2)) * t.usd_per_unit, 2)
          FROM core.txns t JOIN core.contract c USING (gateway, card_region) WHERE t.type = 'charge' AND t.fee_local - (t.amount_local * c.fee_pct + c.fixed_fee_usd / t.usd_per_unit) > 0.02
UNION ALL SELECT 'Settlement never reached the bank', 'Gateway to bank', 'Money not received', month, gateway, settlement_id, round(net_usd, 2) FROM recon.settlements WHERE bank_local IS NULL
UNION ALL SELECT 'Bank received less than the settlement', 'Gateway to bank', 'Money not received', month, gateway, settlement_id, round(net_usd * (1 - bank_ratio), 2) FROM recon.settlements WHERE bank_local IS NOT NULL AND abs(net_local - bank_local) > 0.05
UNION ALL SELECT 'Lesson taught with no credit left', 'Lessons to credits', 'Money not received', month, NULL, lesson_id, round(unit_usd, 2) FROM recon.lesson_credit WHERE credit_no > credits AND NOT was_refunded
UNION ALL SELECT 'Refund requested after the 15-day limit', 'Refunds', 'Overpaid by us', date_trunc('month', paid_at)::date, gateway, refund_id, refund_usd FROM rf WHERE requested_at > created_at + interval '15 days'
UNION ALL SELECT 'Refund paid for lessons already taught', 'Refunds', 'Overpaid by us', date_trunc('month', paid_at)::date, gateway, refund_id, round(refund_usd - (lessons - used) * unit_usd * 0.925, 2) FROM rf WHERE requested_at <= created_at + interval '15 days' AND lessons_refunded > lessons - used
UNION ALL SELECT '7.5% platform fee not withheld', 'Refunds', 'Overpaid by us', date_trunc('month', paid_at)::date, gateway, refund_id, round(refund_usd - lessons_refunded * unit_usd * 0.925, 2) FROM rf WHERE requested_at <= created_at + interval '15 days' AND lessons_refunded <= lessons - used AND refund_usd > lessons_refunded * unit_usd * 0.925 + 0.02
UNION ALL SELECT 'Tutor paid for a lesson the tutor missed', 'Tutor pay', 'Overpaid by us', pay_month, NULL, pay_line_id, amount_usd FROM pay WHERE NOT uses_credit AND copy_no = 1
UNION ALL SELECT 'Same lesson paid twice to the tutor', 'Tutor pay', 'Overpaid by us', pay_month, NULL, pay_line_id, amount_usd FROM pay WHERE copy_no > 1
UNION ALL SELECT 'New pay rate used before its start date', 'Tutor pay', 'Overpaid by us', pay_month, NULL, pay_line_id, round(amount_usd - rate_usd, 2) FROM pay WHERE uses_credit AND copy_no = 1 AND amount_usd > rate_usd + 0.005;
ALTER TABLE recon.exceptions ADD COLUMN exception_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;

-- Deferred revenue: what each order still owes in lessons, month by month.
CREATE TABLE recon.deferred AS
WITH m AS (SELECT g::date AS month FROM generate_series('2025-04-01'::date, '2026-03-01'::date, interval '1 month') g),
used AS (SELECT order_id, month, count(*) AS n FROM recon.lesson_credit WHERE credit_no <= credits AND start_at::date < lapses_on GROUP BY 1, 2), tot AS (SELECT order_id, sum(n) AS n FROM used GROUP BY 1),
ref AS (SELECT r.order_id, date_trunc('month', r.paid_at)::date AS month, least(r.lessons_refunded, c.credits - coalesce(t.n, 0)) AS n FROM core.refunds r JOIN core.credits c USING (order_id) LEFT JOIN tot t USING (order_id)),
lap AS (SELECT c.order_id, date_trunc('month', c.lapses_on)::date AS month, c.credits - coalesce(t.n, 0) - coalesce(r.n, 0) AS n FROM core.credits c LEFT JOIN tot t USING (order_id) LEFT JOIN ref r USING (order_id) WHERE c.lapses_on < date '2026-04-01'),
s AS (SELECT m.month, (SELECT coalesce(sum(credits * unit_usd), 0) FROM core.credits WHERE source = 'Sold this year' AND date_trunc('month', purchased_date)::date = m.month) AS sold, (SELECT coalesce(sum(u.n * c.unit_usd), 0) FROM used u JOIN core.credits c USING (order_id) WHERE u.month = m.month) AS taught,
       (SELECT coalesce(sum(r.n * c.unit_usd), 0) FROM ref r JOIN core.credits c USING (order_id) WHERE r.month = m.month) AS refunded, (SELECT coalesce(sum(l.n * c.unit_usd), 0) FROM lap l JOIN core.credits c USING (order_id) WHERE l.month = m.month) AS lapsed FROM m),
o AS (SELECT sum(credits * unit_usd) AS opening FROM core.credits WHERE source = 'Opening balance')
SELECT s.month, round(o.opening + coalesce(sum(sold - taught - refunded - lapsed) OVER (ORDER BY s.month ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0), 2) AS opening_usd, round(sold, 2) AS sold_usd, round(taught, 2) AS taught_usd, round(refunded, 2) AS refunded_usd, round(lapsed, 2) AS lapsed_usd,
       round(o.opening + sum(sold - taught - refunded - lapsed) OVER (ORDER BY s.month), 2) AS closing_usd FROM s CROSS JOIN o;
CREATE TABLE recon.credit_balance AS   -- the same closing figure, built from the bottom up: one row per order at 31 March 2026
SELECT c.order_id, c.source, c.credits, c.unit_usd, c.lapses_on, coalesce(u.n, 0) AS used, coalesce(r.n, 0) AS refunded, CASE WHEN c.lapses_on < date '2026-04-01' THEN 0 ELSE c.credits - coalesce(u.n, 0) - coalesce(r.n, 0) END AS lessons_owed
FROM core.credits c LEFT JOIN (SELECT order_id, count(*) AS n FROM recon.lesson_credit WHERE credit_no <= credits AND start_at::date < lapses_on GROUP BY 1) u USING (order_id)
LEFT JOIN (SELECT rr.order_id, least(rr.lessons_refunded, cc.credits - coalesce((SELECT count(*) FROM recon.lesson_credit x WHERE x.order_id = rr.order_id AND x.credit_no <= x.credits AND x.start_at::date < x.lapses_on), 0)) AS n FROM core.refunds rr JOIN core.credits cc USING (order_id)) r USING (order_id);
ANALYZE;
