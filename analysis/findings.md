# Findings

Every figure comes from a named query. The matching file is in [`query_results`](query_results).

## 1. From sales to the bank

| Step | USD |
|---|---:|
| Sales in the order system | 2,439,997.47 |
| Orders with no money captured | -10,868.80 |
| Charged the USD figure in local currency | -2,334.15 |
| Customers charged twice | +5,068.09 |
| Money captured with no order | +11,823.22 |
| Refunds | -99,153.32 |
| Chargebacks | -14,682.74 |
| Gateway fees | -93,515.99 |
| Settlements missing or short | -21,207.37 |
| On its way to the bank on 31 March | -38,056.43 |
| **Expected in the bank** | **2,177,069.98** |
| **Received** | **2,177,069.85** |

Source: `q07`. The difference of $0.13 comes from rounding between currencies.

## 2. What goes wrong

| Problem | Cases | Value | Share of value |
|---|---:|---:|---:|
| Lesson taught with no credit left | 635 | $18,832 | 19.4% |
| Settlement never reached the bank | 2 | $17,703 | 18.3% |
| Chargeback not posted to the ledger | 51 | $14,683 | 15.2% |
| Refund requested after the 15-day limit | 57 | $12,646 | 13.1% |
| Order marked paid, no money captured | 39 | $10,869 | 11.2% |
| Tutor paid for a lesson the tutor missed | 302 | $6,241 | 6.4% |
| Bank received less than the settlement | 4 | $3,505 | 3.6% |
| Same lesson paid twice to the tutor | 134 | $2,856 | 2.9% |
| Charged the USD figure in local currency | 30 | $2,334 | 2.4% |
| International fee charged on a US card | 518 | $2,083 | 2.2% |
| New pay rate used before its start date | 881 | $2,063 | 2.1% |
| 7.5% platform fee not withheld | 84 | $1,554 | 1.6% |
| Refund paid for lessons already taught | 44 | $1,516 | 1.6% |
| **Leakage** | **2,781** | **$96,884** | **100%** |
| Money captured, no order created (owed to customers) | 52 | $11,823 | |
| Customer charged twice (owed to customers) | 22 | $5,068 | |

Source: `q03`, `q05`.

## 3. Timing

June 2025 stands out at 15.0% of sales because both missing settlements fall in that month. Every other month is between 1.0% and 4.8% (`q06`). Apart from the settlements, almost all of the loss came after the first month in which each problem appeared (`q21`). A monthly check would have caught it.

## 4. Gateways

| Gateway and card | Fee charged | Contract |
|---|---:|---:|
| Stripe, US card | 3.20% | 2.90% + $0.30 |
| Stripe, international | 4.51% | 4.40% + $0.30 |
| PayPal, US | 3.67% | 3.49% + $0.49 |
| PayPal, international | 5.17% | 4.99% + $0.49 |
| Razorpay | 2.00% | 2.00% |

Source: `q09`. Fixed fees explain the small gaps, except for Stripe US cards. From November 2025, 518 of 1,748 US card charges (30%) were billed at the international rate (`q08`).

## 5. Deferred revenue

| | USD |
|---|---:|
| Owed in lessons on 1 April 2025 | 238,510 |
| Sold | +2,439,997 |
| Taught | -2,120,649 |
| Refunded | -103,898 |
| Lapsed | -65,328 |
| **Owed in lessons on 31 March 2026** | **388,632** |

Source: `q18`. A separate count of every order gives the same figure to the cent. Of this balance, $69,631 sits in 400 packages with no lesson since January that lapse by September 2026 (`q20`).

## 6. Where to draw the line

Exceptions below $5 are 44.5% of all cases and 2.8% of the value (`q22`). They should be prevented by a rule, not worked one by one.
