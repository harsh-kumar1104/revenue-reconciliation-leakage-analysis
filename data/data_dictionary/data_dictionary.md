# Data dictionary

All tables are synthetic. Two files are gzip-compressed CSV; their first 200 rows are in [`data/raw/samples`](../raw/samples).

## Relationships

```mermaid
erDiagram
    ORDERS ||--o{ GATEWAY_TRANSACTIONS : "gateway_ref"
    GATEWAY_TRANSACTIONS }o--|| BANK_DEPOSITS : "settlement_id"
    ORDERS ||--o| REFUNDS : "order_id"
    ORDERS ||--o{ LESSONS : "order_id"
    OPENING_CREDITS ||--o{ LESSONS : "order_id"
    LESSONS ||--o{ TUTOR_PAY_LINES : "lesson_id"
    TUTOR_RATES }|--o{ TUTOR_PAY_LINES : "tutor_id and date"
    ORDERS { text order_id PK
             text gateway_ref }
    GATEWAY_TRANSACTIONS { text txn_id PK
                           text gateway_ref
                           text settlement_id }
    BANK_DEPOSITS { text settlement_id PK }
    REFUNDS { text refund_id PK
              text order_id FK }
    LESSONS { text lesson_id PK
              text order_id FK
              text tutor_id }
    OPENING_CREDITS { text order_id PK }
    TUTOR_PAY_LINES { text pay_line_id PK
                      text lesson_id FK }
    TUTOR_RATES { text tutor_id PK
                  date valid_from PK }
```

## Raw tables

### `orders_raw.csv` (9,229 rows)

| Column | Meaning | Known issues |
|---|---|---|
| `order_id` | Order ID | Exact duplicates |
| `student_id`, `country` | Buyer | Country has spelling variants |
| `created_at_utc` | Time of purchase | None |
| `lessons` | Lessons bought: 4, 8, 12 or 20 | None |
| `amount_usd` | Price after discount in USD | None |
| `currency`, `amount_local` | What the customer should be charged | Commas in some large amounts |
| `gateway` | Stripe, PayPal or Razorpay | Mixed case |
| `gateway_ref` | Payment reference | Lower case, spaces, or missing |
| `status` | Paid or Refunded | Not changed after a chargeback |

### `gateway_transactions_raw.csv` (9,702 rows)

| Column | Meaning | Known issues |
|---|---|---|
| `txn_id` | Transaction ID | Exact duplicates |
| `gateway_ref` | Payment reference. Refunds and chargebacks carry the reference of the charge | None |
| `type` | `charge`, `refund` or `chargeback` | None |
| `amount_local`, `fee_local`, `net_local` | Amount, fee and net in local currency | None |
| `card_region` | `domestic` or `international` | The fee does not always follow it |
| `settlement_id` | The weekly payout that contains this row | None |

### `lessons_raw.csv.gz` (83,358 rows)

`lesson_id`, `student_id`, `order_id`, `tutor_id`, `start_utc`, `status`. Status is Completed, Student No Show, Tutor No Show, Cancelled by Student or Cancelled by Tutor, with spelling variants. There are exact duplicates.

### `tutor_pay_lines_raw.csv.gz` (74,599 rows)

`pay_line_id`, `lesson_id`, `tutor_id`, `pay_month`, `amount_usd`.

### Smaller tables

| File | Rows | Columns |
|---|---:|---|
| `bank_deposits_raw.csv` | 653 | `settlement_id`, `gateway`, `deposit_date`, `amount_local`, `currency` |
| `refunds_raw.csv` | 413 | `refund_id`, `order_id`, `requested_at_utc`, `paid_at_utc`, `lessons_refunded`, `refund_usd`, `fee_withheld_usd`, `agent_id` |
| `opening_credits.csv` | 1,050 | Packages bought before 1 April 2025, with the lessons left on that day |
| `tutor_rates.csv` | 1,521 | `tutor_id`, `rate_usd`, `valid_from` |
| `gateway_contract.csv` | 6 | Agreed fee by gateway and card region |
| `fx_rates.csv` | 84 | USD per unit of currency, by month |

## Processed tables

| File | One row is |
|---|---|
| `exception_register.csv` | an exception, with type, area, month, reference, value and owner |
| `orders_reconciled.csv.gz` | an order, with match pass, amount charged, fee, lessons taught and lessons owed |
| `deferred_revenue_monthly.csv` | a month of the roll-forward |

## Answer key

`planted_exceptions.csv` lists the errors the generator introduced. It is only used by `python/03_detection_score.py`.
