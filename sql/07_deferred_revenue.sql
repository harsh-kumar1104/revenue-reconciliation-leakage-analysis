-- 07_deferred_revenue.sql
-- Money is received when a package is sold and earned when a lesson is taught.
SET timezone = 'UTC';

-- name: q18_deferred_roll_forward
SELECT to_char(month, 'YYYY-MM') AS month, opening_usd, sold_usd, taught_usd, refunded_usd, lapsed_usd, closing_usd, opening_usd + sold_usd - taught_usd - refunded_usd - lapsed_usd - closing_usd AS check_usd FROM recon.deferred ORDER BY 1;

-- name: q19_sales_vs_earned
SELECT to_char(month, 'YYYY-MM') AS month, sold_usd - refunded_usd AS net_sales_usd, taught_usd + lapsed_usd AS earned_usd, sold_usd - refunded_usd - taught_usd - lapsed_usd AS difference_usd, round(100 * (sold_usd - refunded_usd) / (taught_usd + lapsed_usd) - 100, 1) AS sales_over_earned_pct,
       sum(sold_usd - refunded_usd - taught_usd - lapsed_usd) OVER (ORDER BY month) AS running_difference_usd FROM recon.deferred ORDER BY 1;

-- name: q20_lessons_owed_by_age
SELECT CASE WHEN lapses_on < date '2026-07-01' THEN '1 Lapses April to June 2026' WHEN lapses_on < date '2026-10-01' THEN '2 Lapses July to September 2026' WHEN lapses_on < date '2027-01-01' THEN '3 Lapses October to December 2026' ELSE '4 Lapses January to March 2027' END AS lapse_window,
       count(*) AS packages, sum(lessons_owed) AS lessons_owed, round(sum(lessons_owed * unit_usd), 2) AS owed_usd, round(100 * sum(lessons_owed * unit_usd) / sum(sum(lessons_owed * unit_usd)) OVER (), 1) AS share_pct,
       round(100.0 * count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM core.lessons l WHERE l.order_id = b.order_id AND l.start_at >= date '2026-02-01')) / count(*), 1) AS no_lesson_since_january_pct
FROM recon.credit_balance b WHERE lessons_owed > 0 GROUP BY 1 ORDER BY 1;
