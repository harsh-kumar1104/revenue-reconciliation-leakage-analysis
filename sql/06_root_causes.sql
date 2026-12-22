-- 06_root_causes.sql
-- Why each leak happens. One or two queries per area.
SET timezone = 'UTC';

-- name: q08_fee_audit_by_month
-- US cards on Stripe: the fee rate charged against the contract, and the share of charges billed at the international rate.
SELECT to_char(t.month, 'YYYY-MM') AS month, count(*) AS us_card_charges, count(e.*) AS billed_as_international, round(100.0 * count(e.*) / count(*), 1) AS wrong_rate_pct, round(100 * sum(t.fee_usd) / sum(t.amount_usd), 3) AS effective_fee_pct,
       round(100 * sum(t.amount_usd * c.fee_pct + c.fixed_fee_usd) / sum(t.amount_usd), 3) AS contract_fee_pct, coalesce(sum(e.value_usd), 0) AS overcharge_usd
FROM core.txns t JOIN core.contract c USING (gateway, card_region) LEFT JOIN recon.exceptions e ON e.exception_type = 'International fee charged on a US card' AND e.reference = t.raw_ref
WHERE t.type = 'charge' AND t.gateway = 'Stripe' AND t.card_region = 'domestic' GROUP BY 1 ORDER BY 1;

-- name: q09_gateway_cost
SELECT t.gateway, t.card_region, count(*) AS charges, round(sum(t.amount_usd), 2) AS charged_usd, round(sum(t.fee_usd), 2) AS fees_usd, round(100 * sum(t.fee_usd) / sum(t.amount_usd), 2) AS effective_fee_pct, round(100 * min(c.fee_pct), 2) AS contract_pct, min(c.fixed_fee_usd) AS contract_fixed_usd
FROM core.txns t JOIN core.contract c USING (gateway, card_region) WHERE t.type = 'charge' GROUP BY 1, 2 ORDER BY fees_usd DESC;

-- name: q10_settlement_exceptions
SELECT settlement_id, gateway, currency, txns, round(net_usd, 2) AS settlement_usd, round(net_usd * bank_ratio, 2) AS bank_usd, round(net_usd * (1 - bank_ratio), 2) AS missing_usd, CASE WHEN bank_local IS NULL THEN 'Never arrived' ELSE 'Short' END AS problem,
       (SELECT max(created_at)::date FROM core.txns t WHERE t.settlement_id = s.settlement_id) AS last_payment, date '2026-03-31' - (SELECT max(created_at)::date FROM core.txns t WHERE t.settlement_id = s.settlement_id) AS days_open_at_year_end
FROM recon.settlements s WHERE bank_local IS NULL OR abs(net_local - bank_local) > 0.05 ORDER BY missing_usd DESC;

-- name: q11_lessons_beyond_credit
-- Which students are taught past their balance, and whether they had bought again.
WITH o AS (SELECT order_id, student_id, count(*) FILTER (WHERE credit_no > credits AND NOT was_refunded) AS extra, sum(unit_usd) FILTER (WHERE credit_no > credits AND NOT was_refunded) AS usd, count(*) >= max(credits) AS finished FROM recon.lesson_credit GROUP BY 1, 2)
SELECT count(*) FILTER (WHERE finished) AS packages_finished, count(*) FILTER (WHERE extra > 0) AS packages_overrun, round(100.0 * count(*) FILTER (WHERE extra > 0) / count(*) FILTER (WHERE finished), 1) AS overrun_pct, sum(extra) AS free_lessons, round(sum(usd), 2) AS value_usd, max(extra) AS most_on_one_package,
       (SELECT count(*) FROM recon.lesson_credit x WHERE x.credit_no = x.credits + 1 AND NOT x.was_refunded AND EXISTS (SELECT 1 FROM core.orders n WHERE n.student_id = x.student_id AND n.order_id <> x.order_id AND n.created_at BETWEEN x.start_at - interval '30 days' AND x.start_at + interval '30 days')) AS had_another_purchase_nearby
FROM o;

-- name: q12_tutor_cost_of_free_lessons
SELECT count(*) AS lessons, round(sum(p.amount_usd), 2) AS tutor_pay_usd, round(sum(l.unit_usd), 2) AS price_usd FROM recon.lesson_credit l JOIN core.pay_lines p USING (lesson_id) WHERE l.credit_no > l.credits AND NOT l.was_refunded AND NOT EXISTS (SELECT 1 FROM core.pay_lines q WHERE q.lesson_id = p.lesson_id AND q.pay_line_id < p.pay_line_id);

-- name: q13_refund_errors_by_rule
WITH r AS (SELECT f.*, e.exception_type, e.value_usd FROM core.refunds f LEFT JOIN recon.exceptions e ON e.area = 'Refunds' AND e.reference = f.refund_id)
SELECT coalesce(exception_type, 'Correct') AS outcome, count(*) AS refunds, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS share_pct, round(sum(refund_usd), 2) AS refunded_usd, coalesce(sum(value_usd), 0) AS overpaid_usd FROM r GROUP BY 1 ORDER BY refunds DESC;

-- name: q14_refund_errors_by_agent
-- Is it a few people or everyone? With 14 agents, the spread is compared with what chance alone would give.
WITH a AS (SELECT agent_id, count(*) AS refunds, count(e.*) AS errors, coalesce(sum(e.value_usd), 0) AS overpaid_usd FROM core.refunds f LEFT JOIN recon.exceptions e ON e.area = 'Refunds' AND e.reference = f.refund_id GROUP BY 1), t AS (SELECT sum(errors)::numeric / sum(refunds) AS p FROM a)
SELECT agent_id, refunds, errors, round(100.0 * errors / refunds, 1) AS error_pct, overpaid_usd, round(100 * p, 1) AS team_error_pct, round((errors - refunds * p) / sqrt(refunds * p * (1 - p)), 2) AS z_score FROM a CROSS JOIN t ORDER BY error_pct DESC;

-- name: q15_tutor_pay_errors
WITH pay AS (SELECT p.*, l.status, l.uses_credit, l.start_at, row_number() OVER (PARTITION BY p.lesson_id ORDER BY p.pay_month, p.pay_line_id) AS copy_no FROM core.pay_lines p JOIN core.lessons l USING (lesson_id)),
missed AS (SELECT count(*) AS n FROM core.lessons WHERE status IN ('Cancelled by Tutor', 'Tutor No Show')),
early AS (SELECT count(*) AS n FROM pay p JOIN core.tutor_rates r ON r.tutor_id = p.tutor_id AND r.valid_from > date '2025-01-01' WHERE p.uses_credit AND p.copy_no = 1 AND p.start_at::date < r.valid_from AND r.valid_from - p.start_at::date <= 45)
SELECT exception_type, count(*) AS cases, sum(value_usd) AS overpaid_usd, count(DISTINCT p.tutor_id) AS tutors, CASE exception_type WHEN 'Tutor paid for a lesson the tutor missed' THEN (SELECT n FROM missed) WHEN 'New pay rate used before its start date' THEN (SELECT n FROM early) ELSE (SELECT count(*) FROM core.lessons WHERE uses_credit) END AS out_of,
       CASE exception_type WHEN 'Tutor paid for a lesson the tutor missed' THEN 'lessons the tutor missed' WHEN 'New pay rate used before its start date' THEN 'lessons in the 45 days before a rate change' ELSE 'payable lessons' END AS out_of_what
FROM recon.exceptions e JOIN core.pay_lines p ON p.pay_line_id = e.reference WHERE e.area = 'Tutor pay' GROUP BY 1 ORDER BY 3 DESC;

-- name: q16_local_currency_error
SELECT o.currency, count(*) AS orders, count(e.*) AS wrong, round(100.0 * count(e.*) / count(*), 2) AS wrong_pct, coalesce(sum(e.value_usd), 0) AS undercharged_usd, round(avg(f.usd_per_unit), 3) AS avg_usd_per_unit
FROM core.orders o JOIN core.fx f ON f.currency = o.currency AND f.rate_month = o.month LEFT JOIN recon.exceptions e ON e.exception_type LIKE 'Charged the USD%' AND e.reference = o.order_id GROUP BY 1 ORDER BY undercharged_usd DESC, orders DESC;

-- name: q17_chargebacks
SELECT count(*) AS chargebacks, round(sum(-t.amount_usd), 2) AS value_usd, round(sum(t.fee_usd), 2) AS dispute_fees_usd, round(100.0 * count(*) / (SELECT count(*) FROM core.txns WHERE type = 'charge'), 2) AS chargeback_rate_pct,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM t.created_at - o.created_at) / 86400)::numeric(6, 1) AS median_days_after_purchase, (SELECT count(*) FROM core.lessons l JOIN core.txns c ON c.type = 'chargeback' JOIN core.orders oo ON oo.ref_key = c.ref_key AND oo.order_id = l.order_id WHERE l.uses_credit AND l.start_at > c.created_at) AS lessons_taught_after_chargeback
FROM core.txns t JOIN core.orders o USING (ref_key) WHERE t.type = 'chargeback';
