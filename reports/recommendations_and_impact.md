# Recommendations and expected impact

Observed results are in [findings](../analysis/findings.md). Everything about the future on this page is a projection.

## 1. Claim the missing bank deposits, then match every week

**Why.** Two settlements worth $17,703 never arrived and four were short by $3,505.
**How.** Send the gateway the settlement IDs from the register this week. From then on, run `q10` every Monday.
**Risk.** Gateways limit how far back they investigate. Both missing payouts are more than nine months old.

## 2. Stop bookings at zero balance

**Why.** 635 lessons were taught for free, and tutors were paid $13,310 for them.
**How.** Show the balance at booking. At zero, offer the next package in the same screen. For the 103 students who bought again within 30 days, move the extra lessons to the new package.
**Risk.** A student in the middle of exam preparation could lose a lesson. Allow one lesson on credit.

## 3. Let the system calculate refunds

**Why.** 45% of refunds contain an error, from every agent.
**How.** The form reads purchase date, lessons used and price, and shows one amount. After day 15 a manager has to approve.
**Risk.** Some late refunds are goodwill and good business. Keep them, but record the reason.

## 4. Trust the gateway, not the browser

**Why.** 39 orders were marked paid without money, and 52 charges have no order.
**How.** The gateway's confirmation creates and closes the order. One payment key per order stops double charges. A chargeback changes the status and pauses lessons.

## 5. Pay tutors from the lesson result

**Why.** Three payroll errors cost $11,160. They also hurt trust when they are corrected later.
**How.** One pay line per lesson ID, only for payable results, at the rate valid on the lesson date.
**Risk.** Taking money back from tutors is sensitive. Give notice, and write off differences below $5.

## 6. Give customers their money back

**Why.** 74 customers paid $16,891 that they did not owe. This is not optional and it is not a cost saving.

## Expected impact

| | Conservative | Base | Stretch |
|---|---:|---:|---:|
| Recovered once | $22,265 | $37,108 | $41,894 |
| Cost to build | $2,400 | $2,400 | $2,400 |
| **One-time gain** | **$19,865** | **$34,708** | **$39,494** |
| Saved per year | $29,748 | $49,581 | $55,712 |
| Cost to run per year | $1,200 | $1,200 | $1,200 |
| **Net gain per year** | **$28,548** | **$48,381** | **$54,512** |

**What has to be true**

- Recovery and prevention rates hold. Each one is an assumption in a yellow cell of the workbook. Conservative uses 60% of the base rates, stretch uses 120% with a ceiling of 95%.
- Next year looks like this year in volume and in types of error.
- Building the rules takes about 200 hours, and the checks take 20 hours a month.

**What is left out on purpose**

- Missing and short settlements in the yearly saving. Six events are too few to project.
- Free lessons at full price. Only the tutor pay is counted, because not every student would have bought more.

## Monitoring

| Signal | Check | Act when |
|---|---|---|
| Unexplained difference between sales and bank | Monthly | Above $1 |
| Settlements without a deposit | Weekly | Older than 7 days |
| Effective gateway fee against contract | Monthly | Gap above 0.05 points |
| Lessons on a zero balance | Weekly | More than 1 |
| Refunds with an error | Monthly | Above 5% |
| Leakage as a share of sales | Monthly | Above 1.5% |
