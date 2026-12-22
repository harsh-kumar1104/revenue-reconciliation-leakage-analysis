# How the synthetic data was made

Code: [`python/01_generate_dataset.py`](../python/01_generate_dataset.py). Fixed seed, so every run gives the same files.

## Principle

First a set of books is built that agrees perfectly. Then known errors are added, one type at a time, each with a cause that happens in practice. Every error is counted in [`planted_exceptions.csv`](../data/data_dictionary/planted_exceptions.csv), so the reconciliation can be marked.

## Steps

1. **Orders.** About 700 packages a month with a school-year pattern, in seven countries and currencies.
2. **Payments.** Each order is charged through Stripe, PayPal or Razorpay. Fees follow a contract table.
3. **Lessons.** Each package is used lesson by lesson. Some lessons are cancelled or missed.
4. **Tutor pay.** One line per payable lesson, at the tutor's rate on that date. One in three tutors gets a raise during the year.
5. **Refunds.** Agents apply the refund rules.
6. **Bank.** Each gateway pays out once a week per currency.
7. **Errors.** 15 types are added.
8. **Mess.** Defects common in real exports are added and counted separately in [`injected_defects.csv`](../data/data_dictionary/injected_defects.csv).

## Built in, and emerged

| Built in | Emerged |
|---|---|
| How often each error happens | Its value, its rank and its share of the loss |
| Refund errors are random across agents | That a table by agent still shows a "worst" agent |
| Some payment references are damaged | How many paying customers a simple lookup would accuse |
| Lessons are used over months | The gap between sales and earned revenue |

## Answer key and result

The SQL found 2,855 exceptions and the key lists 2,854. The extra one is correct. An order was charged twice and also billed at the wrong fee, so its second charge has a wrong fee as well. Small differences in value come from the exchange rate: the key uses the rate of the order month, the SQL uses the rate of the payment month.

Because the errors were built in, finding them is not a discovery about a real business. The value is in the method.
