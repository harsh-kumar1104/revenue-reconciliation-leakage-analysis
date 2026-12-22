# Business requirements document

**Project:** Revenue reconciliation and leakage analysis
**Sponsor:** Head of Finance (illustrative)
**Scope:** Financial year April 2025 to March 2026, all orders, payments, lessons, refunds and tutor pay

## 1. Problem statement

Cash in the bank is lower than sales, and nobody can say exactly why. Errors are found by chance and fixed one at a time.

| Belief | If true, the fix is | Who owns it |
|---|---|---|
| "The gap is fees and refunds" | Nothing to do | Finance |
| "Support agents give money away" | Training | Support |
| "Payroll is the main problem" | A payroll audit | Tutor operations |

## 2. Stakeholders

| Stakeholder | Interest | Decision they own |
|---|---|---|
| Head of Finance | A clean month end, correct revenue | Sponsor, materiality limit |
| Payments | Orders, charges, chargebacks | Checkout and gateway rules |
| Support | Refund speed and fairness | Refund form |
| Product | Booking flow | Balance check |
| Tutor operations | Tutor pay and trust | Payroll rules |
| Auditor | Evidence | None, reviewer |

## 3. Objectives

| ID | Objective | Done when |
|---|---|---|
| O1 | Explain the gap between sales and the bank | Less than $1 unexplained |
| O2 | List every exception with a value and an owner | One register, no double counting |
| O3 | Find the cause of each type | Each cause backed by a query |
| O4 | Separate cash, sales and earned revenue | Roll-forward agrees with a count of every order |
| O5 | Stop it from coming back | One control for each type |

## 4. Business requirements

| ID | Requirement | Priority |
|---|---|---|
| BR1 | Never report a paying customer as unpaid | Must |
| BR2 | Show money owed to customers apart from money lost | Must |
| BR3 | Each exception can be traced to a source record | Must |
| BR4 | The check can be repeated every month | Must |
| BR5 | Finance can record what was recovered | Must |

## 5. Business rules

| Rule | Value |
|---|---|
| Refund window | 15 days from purchase |
| Refund amount | Unused lessons x price, less a 7.5% platform fee |
| Lesson uses a credit | Completed, or missed by the student |
| Tutor is paid | For the same two results, at the rate valid on the lesson date |
| Credits lapse | 12 months after purchase |
| Revenue is earned | When a lesson is taught, or when it lapses |
| Gateway fees | As in `data/raw/gateway_contract.csv` |

## 6. Functional and analytical requirements

| ID | Requirement | Delivered in |
|---|---|---|
| FR1 | Match in three passes, strict first | `sql/03_matching.sql` |
| FR2 | One exception register for all areas | `q23`, Excel |
| FR3 | Status and recovered amount for each exception | Excel, Exception Register |
| FR4 | Filter by month and owner | HTML dashboard, Excel Summary |
| AR1 | A bridge that ends at zero | `q07` |
| AR2 | Deferred revenue calculated in two ways | `q18`, check 12 |
| AR3 | Test if errors come from a few people | `q14` |

## 7. KPI definitions

| KPI | Definition |
|---|---|
| Leakage | Money not received plus money overpaid. Money owed to customers is not included |
| Leakage rate | Leakage divided by sales |
| Unexplained difference | Bank deposits minus the sum of all known steps |
| Deferred revenue | Lessons still owed x price paid |
| Earned revenue | Value of lessons taught plus lessons lapsed |
| Overrun | A lesson that used a credit after the balance reached zero |

## 8. Acceptance

All validation checks pass, SQL and pandas agree, the unexplained difference is below $1, and both check cells in the workbook show OK.

## 9. Out of scope

Tax, currency gains and losses, tutor contracts and lead conversion.
