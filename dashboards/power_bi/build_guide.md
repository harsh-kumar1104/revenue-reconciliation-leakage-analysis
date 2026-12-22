# Power BI build guide

A build kit for Power BI Desktop (Windows). A finished `.pbix` file is not included. The working dashboard in this repository is [`revenue_reconciliation_dashboard.html`](../revenue_reconciliation_dashboard.html).

## 1. Load

Load `exception_register.csv` and `deferred_revenue_monthly.csv` with Get data > Text/CSV. For the orders use Blank query > Advanced editor, and change the folder path:

```powerquery
let
    Source = Csv.Document(Binary.Decompress(File.Contents("C:\revenue-reconciliation-leakage-analysis\data\processed\orders_reconciled.csv.gz"), Compression.GZip), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Typed = Table.TransformColumnTypes(Headers, {{"month", type date}, {"lessons", Int64.Type}, {"amount_usd", type number}, {"charged_usd", type number}, {"gateway_fee_usd", type number}, {"lessons_taught", Int64.Type}, {"lessons_owed", Int64.Type}, {"deferred_usd", type number}}, "en-US"),
    Key = Table.AddColumn(Typed, "month_key", each Date.ToText([month], "yyyy-MM"), type text)
in
    Key
```

## 2. Model

Create a table `Month` with one row per month (`2025-04` to `2026-03`, as text). Relate it to `month` in the register, `month_key` in the orders and `month` in the roll-forward. If Power BI reads the month in the register as a date, set the column to text.

## 3. Pages

| Page | Visuals |
|---|---|
| Overview | Cards for each measure, Leakage USD by `exception_type` |
| Pareto | Leakage USD as columns and Cumulative Share as a line, by `exception_type` |
| By owner | Matrix of `owner` and `month` with Leakage USD |
| Deferred revenue | Net Sales USD and Earned Revenue USD by month |

## 4. Check your build

| Measure, full year | Expected |
|---|---:|
| Leakage USD | $96,884 |
| Leakage % of Sales | 3.97% |
| Owed to Customers USD | $16,891 |
| Net Sales USD | $2,336,099 |
| Earned Revenue USD | $2,185,977 |
