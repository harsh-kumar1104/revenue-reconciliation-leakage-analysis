-- 08_controls_and_register.sql
-- What a monthly control would have caught, and the list the team works from.
SET timezone = 'UTC';

-- name: q21_control_baseline
-- Cost of finding problems at year end instead of at the first month end. "Repeated" is everything after the first month in which a problem appeared.
WITH m AS (SELECT exception_type, month, sum(value_usd) AS v, count(*) AS n FROM recon.exceptions GROUP BY 1, 2), f AS (SELECT exception_type, min(month) AS first_month FROM m GROUP BY 1)
SELECT m.exception_type, to_char(f.first_month, 'YYYY-MM') AS first_seen, count(*) AS months_with_cases, sum(m.n) AS cases, sum(m.v) AS value_usd, sum(m.v) FILTER (WHERE m.month > f.first_month) AS repeated_usd, round(100 * coalesce(sum(m.v) FILTER (WHERE m.month > f.first_month), 0) / sum(m.v), 1) AS repeated_pct,
       round(sum(m.v) FILTER (WHERE m.month >= date '2025-10-01') * 2, 2) AS second_half_annualised_usd
FROM m JOIN f USING (exception_type) GROUP BY 1, 2 ORDER BY value_usd DESC;

-- name: q22_materiality
-- Small cases are many and cheap. Large ones are few. How much of the value sits above each cut-off?
SELECT cut_off AS min_value_usd, count(*) FILTER (WHERE value_usd >= cut_off) AS cases, round(100.0 * count(*) FILTER (WHERE value_usd >= cut_off) / count(*), 1) AS cases_pct, round(100 * sum(value_usd) FILTER (WHERE value_usd >= cut_off) / sum(value_usd), 1) AS value_pct
FROM recon.exceptions CROSS JOIN (VALUES (0), (5), (20), (50), (100), (250)) c(cut_off) GROUP BY 1 ORDER BY 1;

-- name: q23_exception_register
SELECT row_number() OVER (ORDER BY value_usd DESC, exception_id) AS no, exception_type, area, direction, to_char(month, 'YYYY-MM') AS month, coalesce(gateway, '') AS gateway, reference, value_usd, date '2026-03-31' - (month + interval '1 month' - interval '1 day')::date AS days_open,
       CASE area WHEN 'Orders to gateway' THEN 'Payments' WHEN 'Gateway fees' THEN 'Finance' WHEN 'Gateway to bank' THEN 'Finance' WHEN 'Lessons to credits' THEN 'Student success' WHEN 'Refunds' THEN 'Support' ELSE 'Tutor operations' END AS owner
FROM recon.exceptions ORDER BY value_usd DESC, exception_id;
