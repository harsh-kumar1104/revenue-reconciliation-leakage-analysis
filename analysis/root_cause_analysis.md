# Root cause analysis

## The question

Is money lost because of a few careless people, or because the systems allow it?

## Refunds: everyone makes the same errors

185 of 413 refunds (44.8%) contain an error, worth $15,715 (`q13`). If a few agents were careless, their rates would stand far apart. They do not.

| | Lowest | Team | Highest |
|---|---:|---:|---:|
| Refunds with an error | 30.2% | 44.8% | 61.5% |

With 14 agents and about 30 refunds each, one agent two standard errors from the average is expected by chance, and that is what `q14` shows. All 14 make errors. The refund form asks for the number of lessons and the amount by hand, and does not show the purchase date.

## Free lessons: the balance is not checked

329 of 7,384 finished packages (4.5%) ran over, by up to three lessons (`q11`). In 103 of them the student bought another package within 30 days. Those lessons can probably be moved to the new package. The rest were simply taught for free, and tutors were paid $13,310 for all of them (`q12`).

## Tutor pay: three different causes

| Problem | How often | Cause |
|---|---|---|
| Paid for a missed lesson | 302 of 3,594 lessons the tutor missed (8.4%) | Payroll reads the booking, not the result |
| New rate too early | 881 of 2,961 lessons in the 45 days before a change (29.8%) | Payroll uses today's rate |
| Paid twice | 134 of 74,163 lessons (0.2%) | A late correction is added again |

Source: `q15`.

## Payments: orders trust the browser

| Problem | Evidence | Cause |
|---|---|---|
| Paid orders without money | 39 orders | The order is marked paid before the gateway confirms |
| Money without an order | 52 charges | The page closed before the order was saved |
| Charged twice | 22 customers | No single payment key per order |
| Wrong currency | 30 orders, only in AUD, CAD and SGD (`q16`) | One checkout path skips conversion |
| Lessons after a chargeback | 251 lessons (`q17`) | The event does not change the order |

## Five whys: the missing settlements

1. **Why is $17,703 missing?** Two weekly payouts from the gateway never arrived.
2. **Why did nobody claim it?** Nobody knew.
3. **Why?** Finance compares monthly totals, and the gap looked like fees and timing.
4. **Why?** There is no list of expected deposits to compare with.
5. **Why?** Each team owns its own system, and nobody owns the steps between them.

**Root cause:** systems are never compared with each other, record by record.

## Beliefs tested

| Belief | Test | Verdict |
|---|---|---|
| "The gap is fees and refunds" | Bridge, `q07` | Mostly true, but it hides $96,884 |
| "Support agents give money away" | Error rate by agent, `q14` | It is the form, not the people |
| "Payroll is the main problem" | Value by type, `q05` | 47% of the cases, 11.5% of the value |
