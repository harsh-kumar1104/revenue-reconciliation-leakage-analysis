-- 02_cleaning.sql
-- Typed tables with keys. Raw data is never changed; every fix is visible here.
SET timezone = 'UTC';
DROP SCHEMA IF EXISTS core CASCADE; CREATE SCHEMA core;
CREATE TABLE core.fx AS SELECT rate_month::date, currency, usd_per_unit::numeric AS usd_per_unit FROM raw.fx_rates; ALTER TABLE core.fx ADD PRIMARY KEY (rate_month, currency);
CREATE TABLE core.contract AS SELECT gateway, card_region, fee_pct::numeric AS fee_pct, fixed_fee_usd::numeric AS fixed_fee_usd FROM raw.gateway_contract; ALTER TABLE core.contract ADD PRIMARY KEY (gateway, card_region);

CREATE TABLE core.orders AS
SELECT DISTINCT order_id, student_id, CASE trim(country) WHEN 'USA' THEN 'United States' WHEN 'UK' THEN 'United Kingdom' WHEN 'UAE' THEN 'United Arab Emirates' ELSE trim(country) END AS country, created_at_utc::timestamp AT TIME ZONE 'UTC' AS created_at,
       date_trunc('month', created_at_utc::timestamp)::date AS month, lessons::int, amount_usd::numeric AS amount_usd, currency, replace(amount_local, ',', '')::numeric AS amount_local, amount_usd::numeric / lessons::int AS unit_usd,
       CASE lower(gateway) WHEN 'stripe' THEN 'Stripe' WHEN 'paypal' THEN 'PayPal' WHEN 'razorpay' THEN 'Razorpay' END AS gateway, gateway_ref AS raw_ref, nullif(lower(trim(gateway_ref)), '') AS ref_key, status FROM raw.orders;
ALTER TABLE core.orders ADD PRIMARY KEY (order_id); CREATE INDEX ON core.orders (ref_key);

-- The same gateway report was exported twice for some days, so exact copies are dropped.
CREATE TABLE core.txns AS
SELECT DISTINCT t.txn_id, t.gateway_ref AS raw_ref, lower(trim(t.gateway_ref)) AS ref_key, t.gateway, t.type, t.created_at_utc::timestamp AT TIME ZONE 'UTC' AS created_at, date_trunc('month', t.created_at_utc::timestamp)::date AS month,
       t.amount_local::numeric AS amount_local, t.currency, t.card_region, t.fee_local::numeric AS fee_local, t.net_local::numeric AS net_local, t.settlement_id, f.usd_per_unit,
       round(t.amount_local::numeric * f.usd_per_unit, 4) AS amount_usd, round(t.fee_local::numeric * f.usd_per_unit, 4) AS fee_usd, round(t.net_local::numeric * f.usd_per_unit, 4) AS net_usd
FROM raw.gateway_txns t JOIN core.fx f ON f.currency = t.currency AND f.rate_month = date_trunc('month', t.created_at_utc::timestamp)::date;
ALTER TABLE core.txns ADD PRIMARY KEY (txn_id); CREATE INDEX ON core.txns (ref_key); CREATE INDEX ON core.txns (settlement_id);

CREATE TABLE core.deposits AS SELECT settlement_id, gateway, deposit_date::date, amount_local::numeric AS amount_local, currency FROM raw.bank_deposits; ALTER TABLE core.deposits ADD PRIMARY KEY (settlement_id);
CREATE TABLE core.refunds AS SELECT refund_id, order_id, requested_at_utc::timestamp AT TIME ZONE 'UTC' AS requested_at, paid_at_utc::timestamp AT TIME ZONE 'UTC' AS paid_at, lessons_refunded::int, refund_usd::numeric AS refund_usd, fee_withheld_usd::numeric AS fee_withheld_usd, agent_id FROM raw.refunds;
ALTER TABLE core.refunds ADD PRIMARY KEY (refund_id), ADD FOREIGN KEY (order_id) REFERENCES core.orders;

CREATE TABLE core.lessons AS
SELECT DISTINCT lesson_id, student_id, order_id, tutor_id, start_utc::timestamp AT TIME ZONE 'UTC' AS start_at, date_trunc('month', start_utc::timestamp)::date AS month,
       CASE lower(trim(status)) WHEN 'done' THEN 'Completed' WHEN 'completed' THEN 'Completed' WHEN 'sns' THEN 'Student No Show' WHEN 'student no show' THEN 'Student No Show' WHEN 'tns' THEN 'Tutor No Show' WHEN 'tutor no show' THEN 'Tutor No Show'
            WHEN 'canceled by student' THEN 'Cancelled by Student' WHEN 'cancelled by student' THEN 'Cancelled by Student' WHEN 'cancelled by tutor' THEN 'Cancelled by Tutor' END AS status FROM raw.lessons;
ALTER TABLE core.lessons ADD PRIMARY KEY (lesson_id), ADD COLUMN uses_credit boolean; UPDATE core.lessons SET uses_credit = status IN ('Completed', 'Student No Show'); CREATE INDEX ON core.lessons (order_id, start_at);
CREATE TABLE core.pay_lines AS SELECT pay_line_id, lesson_id, tutor_id, to_date(pay_month, 'YYYY-MM') AS pay_month, amount_usd::numeric AS amount_usd FROM raw.tutor_pay_lines; ALTER TABLE core.pay_lines ADD PRIMARY KEY (pay_line_id); CREATE INDEX ON core.pay_lines (lesson_id);
CREATE TABLE core.tutor_rates AS SELECT tutor_id, rate_usd::numeric AS rate_usd, valid_from::date, lead(valid_from::date, 1, date '2100-01-01') OVER (PARTITION BY tutor_id ORDER BY valid_from::date) AS valid_to FROM raw.tutor_rates; ALTER TABLE core.tutor_rates ADD PRIMARY KEY (tutor_id, valid_from);

-- Credits: packages sold this year plus the lessons still owed on 1 April 2025. Credits lapse 12 months after purchase.
CREATE TABLE core.credits AS
SELECT order_id, student_id, created_at::date AS purchased_date, lessons AS credits, unit_usd, 'Sold this year' AS source FROM core.orders
UNION ALL SELECT order_id, student_id, purchased_date::date, lessons_left::int, price_per_lesson_usd::numeric, 'Opening balance' FROM raw.opening_credits;
ALTER TABLE core.credits ADD PRIMARY KEY (order_id), ADD COLUMN lapses_on date; UPDATE core.credits SET lapses_on = (purchased_date + interval '12 months')::date;
ANALYZE;
