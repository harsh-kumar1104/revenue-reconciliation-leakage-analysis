-- 01_schema_and_load.sql
-- Loads every export as plain text. Run from the repository root:  psql -d revenue_assurance -f sql/01_schema_and_load.sql
SET timezone = 'UTC';
DROP SCHEMA IF EXISTS raw CASCADE; CREATE SCHEMA raw;
CREATE TABLE raw.orders (order_id text, student_id text, country text, created_at_utc text, lessons text, amount_usd text, currency text, amount_local text, gateway text, gateway_ref text, status text);
CREATE TABLE raw.gateway_txns (txn_id text, gateway_ref text, gateway text, type text, created_at_utc text, amount_local text, currency text, card_region text, fee_local text, net_local text, settlement_id text);
CREATE TABLE raw.bank_deposits (settlement_id text, gateway text, deposit_date text, amount_local text, currency text);
CREATE TABLE raw.refunds (refund_id text, order_id text, requested_at_utc text, paid_at_utc text, lessons_refunded text, refund_usd text, fee_withheld_usd text, agent_id text);
CREATE TABLE raw.opening_credits (order_id text, student_id text, purchased_date text, lessons_bought text, lessons_left text, price_per_lesson_usd text);
CREATE TABLE raw.lessons (lesson_id text, student_id text, order_id text, tutor_id text, start_utc text, status text);
CREATE TABLE raw.tutor_pay_lines (pay_line_id text, lesson_id text, tutor_id text, pay_month text, amount_usd text);
CREATE TABLE raw.tutor_rates (tutor_id text, rate_usd text, valid_from text);
CREATE TABLE raw.gateway_contract (gateway text, card_region text, fee_pct text, fixed_fee_usd text);
CREATE TABLE raw.fx_rates (rate_month text, currency text, usd_per_unit text);
\copy raw.orders           FROM 'data/raw/orders_raw.csv' WITH (FORMAT csv, HEADER true)
\copy raw.gateway_txns     FROM 'data/raw/gateway_transactions_raw.csv' WITH (FORMAT csv, HEADER true)
\copy raw.bank_deposits    FROM 'data/raw/bank_deposits_raw.csv' WITH (FORMAT csv, HEADER true)
\copy raw.refunds          FROM 'data/raw/refunds_raw.csv' WITH (FORMAT csv, HEADER true)
\copy raw.opening_credits  FROM 'data/raw/opening_credits.csv' WITH (FORMAT csv, HEADER true)
\copy raw.lessons          FROM PROGRAM 'gzip -dc data/raw/lessons_raw.csv.gz' WITH (FORMAT csv, HEADER true)
\copy raw.tutor_pay_lines  FROM PROGRAM 'gzip -dc data/raw/tutor_pay_lines_raw.csv.gz' WITH (FORMAT csv, HEADER true)
\copy raw.tutor_rates      FROM 'data/raw/tutor_rates.csv' WITH (FORMAT csv, HEADER true)
\copy raw.gateway_contract FROM 'data/raw/gateway_contract.csv' WITH (FORMAT csv, HEADER true)
\copy raw.fx_rates         FROM 'data/raw/fx_rates.csv' WITH (FORMAT csv, HEADER true)
