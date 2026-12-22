# Query index

Run the files in number order. `python/02_run_sql.py` does this and saves each named query to `analysis/query_results/`.

| File | Purpose |
|---|---|
| `01_schema_and_load.sql` | Loads the exports as plain text |
| `02_cleaning.sql` | Typed tables with primary and foreign keys |
| `03_matching.sql` | Order matching, lesson balance, exception register, deferred revenue |
| `04_quality_checks.sql` | `dq01` defects, `qa01` 15 pass or fail checks |

| Query | Business question |
|---|---|
| `q01_match_tiers` | How were orders matched to payments? |
| `q02_exact_match_trap` | How many paying customers would a simple lookup accuse? |
| `q03_exception_summary` | What goes wrong, how often and at what cost? |
| `q04_headline` | How large is the leak against sales? |
| `q05_pareto` | Which problems hold most of the money? |
| `q06_monthly_leakage` | Is it getting better or worse? |
| `q07_sales_to_bank_bridge` | Can every dollar between sales and the bank be explained? |
| `q08_fee_audit_by_month` | Do gateway fees follow the contract? |
| `q09_gateway_cost` | What does each gateway really cost? |
| `q10_settlement_exceptions` | Which bank deposits are missing or short? |
| `q11_lessons_beyond_credit` | How many lessons are taught for free? |
| `q12_tutor_cost_of_free_lessons` | What did those lessons cost in tutor pay? |
| `q13_refund_errors_by_rule` | Which refund rules are broken? |
| `q14_refund_errors_by_agent` | A few people, or everyone? |
| `q15_tutor_pay_errors` | How often is tutor pay wrong, and why? |
| `q16_local_currency_error` | Which currencies are charged wrongly? |
| `q17_chargebacks` | How large are chargebacks, and do lessons continue? |
| `q18_deferred_roll_forward` | What is still owed to students in lessons? |
| `q19_sales_vs_earned` | How far do sales run ahead of revenue? |
| `q20_lessons_owed_by_age` | Which unused lessons will lapse soon? |
| `q21_control_baseline` | How much came after the first month a problem appeared? |
| `q22_materiality` | Where should the team draw the line? |
| `q23_exception_register` | The working list, largest first |
