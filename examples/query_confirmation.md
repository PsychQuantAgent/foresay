# Query Examples

What happens to a data query: it is asked about when it is unclear, and otherwise
it runs. A query of ordinary cost changes nothing, so it needs no confirmation.

---

## Example 1: A clear query runs directly

**User**: 2024 年 11 月各區的營收總額

**AI**: [執行查詢]

```
transform Sales to RegionReport
as sum(revenue) as 總營收
grouped by region
where date in [2024-11-01, 2024-11-30]
```

[結果表格]

---

## Example 2: An unclear term is asked about

**User**: 找出銷售最好的前10個產品

**AI**: 「銷售」可能指：

1. **營收金額** (sum of revenue)
2. **訂單數量** (count of orders)
3. **銷售件數** (sum of quantity)

您想看的是？

**User**: 訂單數量

**AI**: [執行查詢]

```
transform Sales to TopProducts
as product_name, count(order_id) as order_count
grouped by product_name
ordered by order_count desc
limit 10
```

[結果表格]

---

## Example 3: An earlier statement supports one reading

Earlier in the conversation the user said: 「報表我習慣看日曆月」.

**User**: 上個月各區的營收總額

**AI**: [執行查詢]

```
transform Sales to RegionReport
as sum(revenue) as 總營收
grouped by region
where date in [2024-11-01, 2024-11-30]
```

[結果表格]

[採用的解讀：上個月 = 2024-11-01 至 2024-11-30，因為您說過報表習慣看日曆月。其他解讀：過去 30 天]

The earlier remark was about reports in general, so it favors one reading without
ruling out the other. The query can be run again at no cost, so it runs and says
what it assumed.

---

## Example 4: A correction after the result

**User**: 2023 年各區每月的營收總額

**AI**: [執行查詢]

```
transform Sales to RevenueTrend
as sum(revenue) as monthly_revenue
grouped by region, month(date)
where year(date) = 2023
ordered by month(date) asc
```

[結果表格]

**User**: 改成 2024 年

**AI**: [執行查詢]

```
transform Sales to RevenueTrend
as sum(revenue) as monthly_revenue
grouped by region, month(date)
where year(date) = 2024
ordered by month(date) asc
```

[結果表格]

---

## Example 5: A query that is confirmed first

**User**: 把 2015 年以來的每一筆點擊紀錄依使用者彙總

**AI**: 我理解您要的是：

```
ClickLog
  -> filter(date >= 2015-01-01)
  -> group(user_id)
  -> aggregate(clicks = count(*))
```

無法撤回的原因：會掃描約 40 TB，費用約 US$200，執行後無法退回。要執行嗎？

The request is clear, but the cost is beyond what the host declared as ordinary,
so it is not reversible (RV2) and is confirmed.

---

## Key Points

1. **The user never writes Foresay** - The AI shows what it ran
2. **A question is asked only when readings differ in what they would do**
3. **An assumption is always stated, with the other readings**
4. **A query is confirmed only when its cost cannot be recovered**
