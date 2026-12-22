-- 04_quality_checks.sql

-- name: dq01_defect_summary
SELECT * FROM (VALUES
 (1, 'orders', 'Exact duplicate rows', (SELECT count(*) - count(DISTINCT o.*) FROM raw.orders o), 'Keep one row'),
 (2, 'orders', 'Gateway reference in lower case or with spaces', (SELECT count(DISTINCT order_id) FROM raw.orders WHERE gateway_ref <> trim(gateway_ref)), 'Match on a cleaned key'),
 (3, 'orders', 'Gateway reference missing', (SELECT count(DISTINCT order_id) FROM raw.orders WHERE gateway_ref IS NULL), 'Match on amount, currency and time'),
 (4, 'orders', 'Amount with thousands separators', (SELECT count(DISTINCT order_id) FROM raw.orders WHERE amount_local LIKE '%,%'), 'Remove commas, cast to number'),
 (5, 'gateway_transactions', 'Exact duplicate rows', (SELECT count(*) - count(DISTINCT t.*) FROM raw.gateway_txns t), 'Keep one row'),
 (6, 'lessons', 'Exact duplicate rows', (SELECT count(*) - count(DISTINCT l.*) FROM raw.lessons l), 'Keep one row')) v(n, table_name, defect, affected, treatment) ORDER BY n;

-- name: qa01_validation_checks
WITH c(n, check_name, expected, actual) AS (VALUES
 (1, 'Unique raw orders = clean orders', (SELECT count(DISTINCT order_id) FROM raw.orders)::numeric, (SELECT count(*) FROM core.orders)::numeric),
 (2, 'Unique raw gateway rows = clean rows', (SELECT count(DISTINCT txn_id) FROM raw.gateway_txns), (SELECT count(*) FROM core.txns)),
 (3, 'Orders matched + orders without money = all orders', (SELECT count(*) FROM core.orders), (SELECT count(*) FROM recon.order_match) + (SELECT count(*) FROM recon.exceptions WHERE exception_type LIKE 'Order marked paid%')),
 (4, 'Charges matched + double charges + charges without an order = all charges', (SELECT count(*) FROM core.txns WHERE type = 'charge'), (SELECT count(*) FROM recon.order_match) + (SELECT count(*) FROM recon.exceptions WHERE exception_type IN ('Customer charged twice', 'Money captured, no order created'))),
 (5, 'Net = amount - fee on every gateway row', 0, (SELECT count(*) FROM core.txns WHERE abs(net_local - (amount_local - fee_local)) > 0.011)),
 (6, 'Refunds in the ledger = refunds at the gateway', (SELECT count(*) FROM core.refunds), (SELECT count(*) FROM core.txns WHERE type = 'refund')),
 (7, 'Deposits without a settlement', 0, (SELECT count(*) FROM core.deposits d WHERE NOT EXISTS (SELECT 1 FROM core.txns t WHERE t.settlement_id = d.settlement_id))),
 (8, 'Unmapped lesson statuses', 0, (SELECT count(*) FROM core.lessons WHERE status IS NULL)),
 (9, 'Lessons without a package', 0, (SELECT count(*) FROM core.lessons l WHERE NOT EXISTS (SELECT 1 FROM core.credits c WHERE c.order_id = l.order_id))),
 (10, 'Pay lines without a lesson', 0, (SELECT count(*) FROM core.pay_lines p WHERE NOT EXISTS (SELECT 1 FROM core.lessons l WHERE l.lesson_id = p.lesson_id))),
 (11, 'Taught lessons without a pay line', 0, (SELECT count(*) FROM core.lessons l WHERE uses_credit AND NOT EXISTS (SELECT 1 FROM core.pay_lines p WHERE p.lesson_id = l.lesson_id))),
 (12, 'Deferred revenue: monthly roll-forward = sum of every order (cents)', (SELECT round(closing_usd * 100) FROM recon.deferred WHERE month = '2026-03-01'), (SELECT round(sum(lessons_owed * unit_usd) * 100) FROM recon.credit_balance)),
 (13, 'Orders that owe a negative number of lessons', 0, (SELECT count(*) FROM recon.credit_balance WHERE lessons_owed < 0)),
 (14, 'Exceptions with a value of zero or less', 0, (SELECT count(*) FROM recon.exceptions WHERE value_usd <= 0)),
 (15, 'Exceptions dated outside the financial year', 0, (SELECT count(*) FROM recon.exceptions WHERE month < date '2025-04-01' OR month > date '2026-03-01')))
SELECT n, check_name, expected, actual, CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS result FROM c ORDER BY n;
