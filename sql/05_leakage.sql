-- 05_leakage.sql
-- How much is missing, where, and what the total hides.
SET timezone = 'UTC';

-- name: q01_match_tiers
SELECT match_tier, count(*) AS orders, round(100.0 * count(*) / sum(count(*)) OVER (), 2) AS orders_pct, round(sum(o.amount_usd), 2) AS value_usd
FROM core.orders o LEFT JOIN recon.order_match m USING (order_id) GROUP BY 1 ORDER BY match_tier NULLS LAST;

-- name: q02_exact_match_trap
-- What a simple lookup on the payment reference would report as unpaid, against what is really unpaid.
SELECT 'Exact reference only' AS method, count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM core.txns t WHERE t.type = 'charge' AND t.raw_ref = o.raw_ref)) AS flagged_unpaid, round(sum(o.amount_usd) FILTER (WHERE NOT EXISTS (SELECT 1 FROM core.txns t WHERE t.type = 'charge' AND t.raw_ref = o.raw_ref)), 2) AS flagged_usd FROM core.orders o
UNION ALL SELECT 'Three-pass matching', count(*), round(sum(value_usd), 2) FROM recon.exceptions WHERE exception_type = 'Order marked paid, no money captured';

-- name: q03_exception_summary
SELECT rank() OVER (ORDER BY sum(value_usd) DESC) AS value_rank, exception_type, area, direction, count(*) AS cases, round(sum(value_usd), 2) AS value_usd, round(avg(value_usd), 2) AS avg_usd,
       round(100 * sum(value_usd) / (SELECT sum(amount_usd) FROM core.orders), 3) AS pct_of_sales
FROM recon.exceptions GROUP BY 2, 3, 4 ORDER BY 1;

-- name: q04_headline
WITH s AS (SELECT sum(amount_usd) AS sales, count(*) AS orders FROM core.orders)
SELECT s.orders, round(s.sales, 2) AS sales_usd, count(e.*) AS exceptions, round(sum(e.value_usd) FILTER (WHERE direction <> 'We owe a customer'), 2) AS leakage_usd, round(100 * sum(e.value_usd) FILTER (WHERE direction <> 'We owe a customer') / s.sales, 2) AS leakage_pct_of_sales,
       round(sum(e.value_usd) FILTER (WHERE direction = 'Money not received'), 2) AS not_received_usd, round(sum(e.value_usd) FILTER (WHERE direction = 'Overpaid by us'), 2) AS overpaid_usd,
       round(sum(e.value_usd) FILTER (WHERE direction = 'We owe a customer'), 2) AS owed_to_customers_usd, count(e.*) FILTER (WHERE direction = 'We owe a customer') AS customers_affected
FROM s CROSS JOIN recon.exceptions e GROUP BY s.orders, s.sales;

-- name: q05_pareto
SELECT exception_type, cases, value_usd, round(100 * value_usd / sum(value_usd) OVER (), 1) AS share_pct, round(100 * sum(value_usd) OVER (ORDER BY value_usd DESC) / sum(value_usd) OVER (), 1) AS cumulative_pct,
       round(100.0 * cases / sum(cases) OVER (), 1) AS share_of_cases_pct
FROM (SELECT exception_type, count(*) AS cases, sum(value_usd) AS value_usd FROM recon.exceptions WHERE direction <> 'We owe a customer' GROUP BY 1) x ORDER BY value_usd DESC;

-- name: q06_monthly_leakage
SELECT to_char(o.month, 'YYYY-MM') AS month, round(o.sales, 2) AS sales_usd, coalesce(e.gateway_orders, 0) AS orders_to_gateway_usd, coalesce(e.fees, 0) AS gateway_fees_usd, coalesce(e.bank, 0) AS gateway_to_bank_usd, coalesce(e.credits, 0) AS lessons_to_credits_usd, coalesce(e.refunds, 0) AS refunds_usd, coalesce(e.pay, 0) AS tutor_pay_usd,
       e.total AS total_usd, round(100 * e.total / o.sales, 2) AS pct_of_sales, e.cases
FROM (SELECT month, sum(amount_usd) AS sales FROM core.orders GROUP BY 1) o
LEFT JOIN (SELECT month, count(*) AS cases, sum(value_usd) AS total, sum(value_usd) FILTER (WHERE area = 'Orders to gateway') AS gateway_orders, sum(value_usd) FILTER (WHERE area = 'Gateway fees') AS fees, sum(value_usd) FILTER (WHERE area = 'Gateway to bank') AS bank,
                  sum(value_usd) FILTER (WHERE area = 'Lessons to credits') AS credits, sum(value_usd) FILTER (WHERE area = 'Refunds') AS refunds, sum(value_usd) FILTER (WHERE area = 'Tutor pay') AS pay
           FROM recon.exceptions WHERE direction <> 'We owe a customer' GROUP BY 1) e USING (month) ORDER BY 1;

-- name: q07_sales_to_bank_bridge
-- Every step between what was sold and what reached the bank. The last line has to be close to zero, or something is missing from the register.
WITH x AS (SELECT exception_type, sum(value_usd) AS v FROM recon.exceptions GROUP BY 1), t AS (SELECT type, sum(amount_usd) AS a, sum(fee_usd) AS f FROM core.txns GROUP BY 1),
b AS (SELECT sum(net_usd * bank_ratio) AS bank, sum(net_usd * bank_ratio) FILTER (WHERE deposit_date > date '2026-03-31') AS late FROM recon.settlements),
s(n, step, usd) AS (
 SELECT 1, 'Sales in the order system', (SELECT sum(amount_usd) FROM core.orders)
 UNION ALL SELECT 2, 'Orders with no money captured', -(SELECT v FROM x WHERE exception_type LIKE 'Order marked paid%')
 UNION ALL SELECT 3, 'Charged the USD figure in local currency', -(SELECT v FROM x WHERE exception_type LIKE 'Charged the USD%')
 UNION ALL SELECT 4, 'Customers charged twice', (SELECT v FROM x WHERE exception_type LIKE 'Customer charged%')
 UNION ALL SELECT 5, 'Money captured with no order', (SELECT v FROM x WHERE exception_type LIKE 'Money captured%')
 UNION ALL SELECT 6, 'Refunds', (SELECT a FROM t WHERE type = 'refund')
 UNION ALL SELECT 7, 'Chargebacks', (SELECT a FROM t WHERE type = 'chargeback')
 UNION ALL SELECT 8, 'Gateway fees', -(SELECT sum(f) FROM t)
 UNION ALL SELECT 9, 'Settlements missing or short', -(SELECT sum(v) FROM x WHERE exception_type IN ('Settlement never reached the bank', 'Bank received less than the settlement'))
 UNION ALL SELECT 10, 'On its way to the bank on 31 March', -(SELECT late FROM b)
 UNION ALL SELECT 11, 'Expected in the bank', NULL
 UNION ALL SELECT 12, 'Received in the bank by 31 March', (SELECT bank - late FROM b))
SELECT n, step, round(CASE WHEN n = 11 THEN (SELECT sum(usd) FROM s WHERE n <= 10) ELSE usd END, 2) AS usd FROM s
UNION ALL SELECT 13, 'Unexplained difference (currency rounding)', round((SELECT usd FROM s WHERE n = 12) - (SELECT sum(usd) FROM s WHERE n <= 10), 2) ORDER BY n;
