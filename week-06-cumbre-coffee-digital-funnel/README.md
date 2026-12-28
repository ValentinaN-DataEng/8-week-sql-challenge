
# ☕ Week 6 — Cumbre Coffee Co.: Digital Funnel & Campaign Analysis

> **8-Week SQL Challenge · Case Study 06**  
> Conversion funnel, product performance, and campaign analysis on an e-commerce event log in T-SQL.

[![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)](https://learn.microsoft.com/en-us/sql/sql-server/)
[![SSMS](https://img.shields.io/badge/Tool-SSMS-5C2D91)](https://learn.microsoft.com/en-us/ssms/)
![Dataset](https://img.shields.io/badge/Dataset-Synthetic-blue)
![Status](https://img.shields.io/badge/Status-Completed-success)

---

## 📚 Table of Contents

- [Business Scenario](#-business-scenario)
- [Dataset Overview](#️-dataset-overview)
- [Data Validation](#-data-validation)
- [Business Questions](#-business-questions)
- [SQL Solutions](#-sql-solutions)
- [Key Findings](#-key-findings)
- [Limitations](#️-limitations)
- [Skills Practiced](#-skills-practiced)
- [Project Structure](#️-project-structure)
- [Future Improvements](#-future-improvements)

---

## 🎯 Business Scenario

Cumbre Coffee Co. is an online shop in Bogotá selling Colombian specialty coffee and brewing gear.

Marketing wants to know where visitors drop off before buying, which products turn views into sales, and whether the three Q3–Q4 campaigns lifted conversion.

**Mission:** Use SQL to measure the conversion funnel, product performance, and campaign results from the site's event log.

## 🗂️ Dataset Overview

| Attribute | Details |
|---|---|
| Business | Online specialty coffee and brewing gear shop |
| Data source | Synthetic, deterministic data created by one T-SQL script (`00_database_setup.sql`) |
| Observation period | 2026-07-01 → 2026-11-30 |
| Currency | COP |
| Database | Microsoft SQL Server (`CumbreCoffee`) |

### Source Tables

| Table | Rows | Description | Key columns |
|---|---:|---|---|
| `products` | 12 | Coffee, brewing gear and accessories (prices in COP) | `product_id`, `product_name`, `category`, `price` |
| `campaigns` | 3 | Marketing campaigns with inclusive date ranges | `campaign_id`, `campaign_name`, `start_date`, `end_date` |
| `visits` | 900 | One row per site visit, Jul 1 – Nov 30, 2026 | `visit_id`, `user_id`, `device`, `visit_start` |
| `events` | 3,375 | One row per event: page_view, product_view, add_to_cart, checkout, purchase | `event_id`, `visit_id`, `event_type`, `product_id`, `event_time` |
| **Total** | **4,290** | | |

**Note:** `checkout` and `purchase` are visit-level events (`product_id = NULL`). A product counts as purchased when it was added to the cart in a visit that has a purchase.

## 🧹 Data Validation

The checks in [`01_data_validation.sql`](sql/01_data_validation.sql) returned the following results:

| Check | Result | Action |
|---|---|---|
| Duplicate keys (`visit_id`, `event_id`) | 0 | None |
| `product_id` consistent with `event_type` | 0 errors | None |
| Date ranges | 2026-07-01 → 2026-11-30 (visits and events) | None |
| `visit_start` = first event time | 0 mismatches | None |
| Orphan events (visit not in `visits`) | 12 events, 4 visits | Excluded via `INNER JOIN visits` (analysis base: 3,363 events) |
| Purchase with no checkout | 5 visits | Kept; visit counts as reaching checkout in the funnel |
| Purchase timestamped before checkout | 8 visits | Kept for counts; excluded from time-between-steps (Q4) |

## 🔎 Business Questions

Expand each section to explore the analytical questions addressed in this case study.

1. [How much traffic and engagement does the site get by month and device?](#q1)
2. [Which products turn views into purchases?](#q2)
3. [Where in the funnel do visits drop off?](#q3)
4. [Which first-viewed products lead to purchases, and how fast?](#q4)
5. [Do campaigns bring better customers or just more traffic?](#q5)

<a id="q1"></a>
<details>
<summary><strong>Q1 — How much traffic and engagement does the site get by month and device?</strong></summary>

**Business objective:** Measure visits, users and events per visit to see whether campaign months (Aug, Sep, Nov) drive more and deeper traffic.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q1: Traffic and engagement by month and device
-- grain: 1 row per event (orphan events excluded)
WITH events_and_visits AS (
SELECT
	v.visit_start,
	v.device,
	v.visit_id,
	v.user_id,
	e.event_id
FROM dbo.visits v
INNER JOIN dbo.events e
	ON v.visit_id = e.visit_id
)

SELECT
	DATEFROMPARTS(YEAR(visit_start), MONTH(visit_start), 1) AS visit_month,
	device,
	COUNT (DISTINCT visit_id) AS visits,
	COUNT (DISTINCT user_id) AS unique_users,
	COUNT (event_id) AS total_events,
	CAST (COUNT (event_id)*1.0 / COUNT (DISTINCT visit_id) AS decimal (5,2)) AS avg_events_per_visit
FROM events_and_visits
GROUP BY DATEFROMPARTS(YEAR(visit_start), MONTH(visit_start), 1), device
ORDER BY visit_month, device;
```

**Result:** Key rows. Full output in the script.

| visit_month | device | visits | unique_users | total_events | avg_events_per_visit |
|---|---|---:|---:|---:|---:|
| 2026-07-01 | mobile | 83 | 70 | 237 | 2.86 |
| 2026-08-01 | mobile | 112 | 98 | 459 | 4.10 |
| 2026-10-01 | mobile | 85 | 71 | 281 | 3.31 |
| 2026-11-01 | mobile | 112 | 91 | 483 | 4.31 |
| 2026-11-01 | tablet | 16 | 15 | 77 | 4.81 |
| **Total** | | **900** | **289 distinct** | **3,363** | **3.74** |

**Insight:** Campaign months bring both more visits and deeper sessions: November reaches 207 visits and 4.23 events per visit, against 137 and 2.91 in July, which had no campaign. Mobile carries 55% of traffic but has the lowest engagement (3.66 vs 3.82 on desktop).

</details>

<a id="q2"></a>
<details>
<summary><strong>Q2 — Which products turn views into purchases?</strong></summary>

**Business objective:** Rank products by how often a view ends in a purchase, to find strong converters and products that attract attention but don't sell.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q2: Product performance (views → cart → purchase)
-- grain: 1 row per visit with a purchase
;WITH purchase_visits AS (
SELECT DISTINCT
	visit_id
FROM dbo.events
WHERE event_type = 'purchase'
),

-- grain: 1 row per product_view or add_to_cart event
product_events AS (
SELECT
	e.visit_id,
	e.product_id,
	e.event_type
FROM dbo.events e
INNER JOIN dbo.visits v
	ON v.visit_id = e.visit_id
WHERE e.event_type IN ('product_view', 'add_to_cart')
),

-- grain: 1 row per product
product_counts AS (
SELECT
	pe.product_id,
	SUM(CASE WHEN pe.event_type = 'product_view' THEN 1 ELSE 0 END) AS views,
	SUM(CASE WHEN pe.event_type = 'add_to_cart'  THEN 1 ELSE 0 END) AS cart_adds,
	SUM(CASE WHEN pe.event_type = 'add_to_cart'
	          AND pv.visit_id IS NOT NULL THEN 1 ELSE 0 END)AS purchases
FROM product_events pe
LEFT JOIN purchase_visits pv
	ON pv.visit_id = pe.visit_id
GROUP BY pe.product_id
)

SELECT
	p.product_id,
	p.product_name,
	p.category,
	c.views,
	c.cart_adds,
	c.purchases,
	CAST(c.purchases * 100.0 / c.views AS DECIMAL(5,2)) AS view_to_purchase_pct
FROM product_counts c
JOIN dbo.products p
	ON p.product_id = c.product_id
ORDER BY view_to_purchase_pct DESC;
```

**Result:** Key rows. Full output in the script.

| product_id | product_name | category | views | cart_adds | purchases | view_to_purchase_pct |
|---:|---|---|---:|---:|---:|---:|
| 12 | Paper Filters x100 | Accessories | 126 | 50 | 30 | 23.81 |
| 1 | Huila Washed 340g | Coffee | 219 | 57 | 41 | 18.72 |
| 2 | Narino Honey 340g | Coffee | 164 | 46 | 30 | 18.29 |
| 8 | Chemex 6-Cup | Brewing Gear | 98 | 16 | 15 | 15.31 |
| 9 | French Press 1L | Brewing Gear | 127 | 16 | 9 | 7.09 |
| 5 | Geisha Reserve 250g | Coffee | 195 | 27 | 13 | 6.67 |
| **Total** | | | **1,706** | **379** | **234** | **13.72** |

**Insight:** Low-price add-ons (Paper Filters, 23.81%) and core coffees convert best. Geisha Reserve is the 2nd most viewed product but converts worst (6.67%), so the issue is getting it into the cart, not getting traffic to it.

</details>

<a id="q3"></a>
<details>
<summary><strong>Q3 — Where in the funnel do visits drop off?</strong></summary>

**Business objective:** Measure how many visits reach each funnel stage and find the step with the largest loss.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q3: Funnel drop-off per visit
-- grain: 1 row per visit, with one 0/1 flag per funnel stage
;WITH visit_flags AS (
SELECT
	v.visit_id,
	MAX (CASE WHEN e.event_type = 'product_view' THEN 1 ELSE 0 END) AS view_flag,
	MAX (CASE WHEN e.event_type = 'add_to_cart' THEN 1 ELSE 0 END) AS add_cart_flag,
	MAX (CASE WHEN e.event_type = 'checkout' OR e.event_type = 'purchase' THEN 1 ELSE 0 END) AS checkout_flag,
	MAX (CASE WHEN e.event_type = 'purchase' THEN 1 ELSE 0 END) AS purchase_flag
FROM dbo.events e
INNER JOIN dbo.visits v
	ON v.visit_id = e.visit_id
GROUP BY v.visit_id
),

-- grain: 1 row in total
flag_totals AS (
SELECT
	COUNT (*) AS total,
	SUM (view_flag) AS view_flag,
	SUM (add_cart_flag) AS add_cart_flag,
	SUM (checkout_flag) AS checkout_flag,
	SUM (purchase_flag) AS purchase_flag
FROM visit_flags
)

SELECT
	1 AS stage_order, 
	'Visit' AS stage,
	total AS visits,
	CAST(100.0 AS DECIMAL(5,2)) AS pct_of_previous,
	CAST(100.0 AS DECIMAL(5,2))  AS pct_of_total
FROM flag_totals
UNION ALL
SELECT
	2,
	'Product view',
	view_flag,
	CAST (view_flag *100.0/total AS decimal (5,2)),
	CAST (view_flag *100.0/total AS decimal (5,2))
FROM flag_totals
UNION ALL
SELECT
	3,
	'Add to cart',
	add_cart_flag,
	CAST (add_cart_flag *100.0/view_flag AS decimal (5,2)),
	CAST (add_cart_flag *100.0/total AS decimal (5,2))
FROM flag_totals
UNION ALL
SELECT
	4,
	'Checkout',
	checkout_flag,
	CAST (checkout_flag *100.0/add_cart_flag AS decimal (5,2)),
	CAST (checkout_flag *100.0/total AS decimal (5,2))
FROM flag_totals
UNION ALL
SELECT
	5,
	'Purchase',
	purchase_flag,
	CAST (purchase_flag *100.0/checkout_flag AS decimal (5,2)),
	CAST (purchase_flag *100.0/total AS decimal (5,2))
FROM flag_totals

ORDER BY stage_order;
```

**Result:**

| stage_order | stage | visits | pct_of_previous | pct_of_total |
|---:|---|---:|---:|---:|
| 1 | Visit | 900 | 100.00 | 100.00 |
| 2 | Product view | 694 | 77.11 | 77.11 |
| 3 | Add to cart | 291 | 41.93 | 32.33 |
| 4 | Checkout | 212 | 72.85 | 23.56 |
| 5 | Purchase | 171 | 80.66 | 19.00 |

**Insight:** The largest leak is product view → cart: 58% of visits that view a product never add one. Once a visit reaches checkout, 80.66% complete the purchase, so product pages, not checkout, are the main lever.

</details>

<a id="q4"></a>
<details>
<summary><strong>Q4 — Which first-viewed products lead to purchases, and how fast?</strong></summary>

**Business objective:** Identify the best entry products (first product viewed in a visit) and how long buyers take from first cart add to purchase.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q4: First product viewed and time to purchase
-- grain: 1 row per product_view event (r_n = 1 is the first product viewed in the visit)
;WITH first_view AS (
SELECT
	e.visit_id,
	e.product_id,
	ROW_NUMBER () OVER (PARTITION BY e.visit_id ORDER BY e.event_time, e.event_ID ASC) r_n
FROM dbo.events e
INNER JOIN dbo.visits v
	ON e.visit_id = v.visit_id
WHERE e.event_type = 'product_view'
),

-- grain: 1 row per visit
visit_times AS (
SELECT
	e.visit_id,
	MIN (CASE WHEN e.event_type = 'add_to_cart' THEN e.event_time END) AS first_cart_time,
	MAX (CASE WHEN e.event_type = 'checkout' THEN e.event_time END) AS checkout_time,
	MAX (CASE WHEN e.event_type = 'purchase' THEN e.event_time END) AS purchase_time
FROM dbo.events e
JOIN dbo.visits v
	ON e.visit_id = v.visit_id 
GROUP BY e.visit_id
),

-- grain: 1 row per visit with a product view
joined AS (
SELECT
	f.visit_id,
	f.product_id,
	v.purchase_time,
	CASE 
		WHEN v.purchase_time IS NOT NULL AND (v.checkout_time IS NULL OR v.purchase_time >= v.checkout_time) 
		THEN DATEDIFF (SECOND, v.first_cart_time, v.purchase_time)/ 60.0 END AS minutes_to_purchase
FROM first_view f
INNER JOIN visit_times v
	ON f.visit_id = v.visit_id
WHERE f.r_n = 1
)

SELECT 
	j.product_id AS first_product_id,
	p.product_name,
	COUNT (*) AS visits,
	COUNT (j.purchase_time) AS purchases,
	CAST(COUNT (j.purchase_time)*100.0 /COUNT (*)AS DECIMAL (5,2)) AS purchase_rate_pct,
	CAST (AVG (j.minutes_to_purchase) AS DECIMAL (5,2)) AS avg_minutes_cart_to_purchase
FROM joined j
INNER JOIN dbo.products p
	ON j.product_id = p.product_id
GROUP BY j.product_id, p.product_name
ORDER BY purchase_rate_pct DESC;
```

**Result:** Key rows. Full output in the script.

| first_product_id | product_name | visits | purchases | purchase_rate_pct | avg_minutes_cart_to_purchase |
|---:|---|---:|---:|---:|---:|
| 11 | Gooseneck Kettle | 49 | 16 | 32.65 | 8.18 |
| 12 | Paper Filters x100 | 47 | 15 | 31.91 | 9.39 |
| 6 | House Espresso Blend 1kg | 68 | 21 | 30.88 | 8.65 |
| 1 | Huila Washed 340g | 100 | 24 | 24.00 | 7.49 |
| 5 | Geisha Reserve 250g | 78 | 12 | 15.38 | 8.27 |
| **Total** | | **694** | **171** | **24.64** | **7.85** |

**Insight:** Visits that start on Gooseneck Kettle (32.65%), Paper Filters (31.91%) or House Espresso Blend (30.88%) convert better than visits that start on the most common entry product, Huila (24.00%). Geisha is the weakest entry point (15.38%). Buyers take about 8 minutes from first cart add to purchase. This excludes 8 visits with a purchase timestamped before checkout.

</details>

<a id="q5"></a>
<details>
<summary><strong>Q5 — Do campaigns bring better customers or just more traffic?</strong></summary>

**Business objective:** Compare conversion, cart abandonment and average order value between campaign periods and normal days.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q5: Campaign comparison
-- grain: 1 row per visit
;WITH visit_summary AS (  
SELECT
	v.visit_id,
	v.visit_start,
	MAX (CASE WHEN e.event_type = 'add_to_cart' THEN 1 ELSE 0 END) AS cart_flag,
	MAX (CASE WHEN e.event_type = 'purchase' THEN 1 ELSE 0 END) AS purchase_flag,
	SUM (CASE WHEN e.event_type = 'add_to_cart' THEN p.price ELSE 0 END) AS cart_value
FROM dbo.visits v
INNER JOIN dbo.events e
	ON e.visit_id = v.visit_id
LEFT JOIN dbo.products p
	ON p.product_id = e.product_id
GROUP BY v.visit_id, v.visit_start
),

-- grain: 1 row per visit, labeled with its campaign or 'No campaign'
visit_campaign AS (
SELECT
	COALESCE (c.campaign_name, 'No campaign') AS campaign_name,
	s.cart_flag,
	s.purchase_flag,
	s.cart_value
FROM visit_summary s
LEFT JOIN dbo.campaigns c
	ON CAST (s.visit_start AS DATE) BETWEEN c.start_date AND c.end_date
)

SELECT
	campaign_name,
	COUNT (*) AS visits,
	SUM (cart_flag) AS cart_visits,
	SUM (purchase_flag) AS purchases,
	CAST (SUM (purchase_flag) * 100.0 / COUNT (*) AS DECIMAL (5,2)) AS conversion_rate_pct,
	CAST ((SUM (cart_flag) - SUM (purchase_flag)) * 100.0 / SUM (cart_flag) AS DECIMAL (5,2)) AS cart_abandonment_pct,
	CAST (SUM (CASE WHEN purchase_flag = 1 THEN cart_value ELSE 0 END) / SUM (purchase_flag) AS DECIMAL (10,2)) AS aov_cop
FROM visit_campaign
GROUP BY campaign_name
ORDER BY conversion_rate_pct DESC;
```

**Result:**

| campaign_name | visits | cart_visits | purchases | conversion_rate_pct | cart_abandonment_pct | aov_cop |
|---|---:|---:|---:|---:|---:|---:|
| Black Friday Brew | 119 | 61 | 44 | 36.97 | 27.87 | 121045.45 |
| Amor y Amistad Gifts | 157 | 60 | 34 | 21.66 | 43.33 | 112147.06 |
| New Harvest Launch | 141 | 45 | 28 | 19.86 | 37.78 | 110642.86 |
| No campaign | 483 | 125 | 65 | 13.46 | 48.00 | 109507.69 |

**Insight:** All three campaigns convert better than normal days, and Black Friday Brew converts at 2.7× the no-campaign rate (36.97% vs 13.46%), with the lowest cart abandonment and the highest AOV. New Harvest Launch increased conversion but barely moved basket size (+1% AOV).

</details>

## 💻 SQL Solutions

The analysis is organized into three SQL scripts:

| File | Purpose |
|---|---|
| [`00_database_setup.sql`](sql/00_database_setup.sql) | Database and table creation, and loading of the synthetic data |
| [`01_data_validation.sql`](sql/01_data_validation.sql) | Data quality checks: duplicate keys, `product_id` consistency, date ranges, orphan events, checkout gaps, and `visit_start` |
| [`02_business_analysis.sql`](sql/02_business_analysis.sql) | Business questions Q1–Q5: traffic, product conversion, funnel drop-off, entry products, and campaigns |

The project applies SQL Server techniques including:

- Multi-step Common Table Expressions (CTEs), each commented with its grain
- Funnel flags per visit with `MAX(CASE …)`
- `ROW_NUMBER()` with a deterministic tie-breaker
- `DATEDIFF(SECOND, …)` for time between steps
- Date-range joins with `CAST(… AS DATE) BETWEEN`
- `UNION ALL` to reshape one summary row into funnel stages

## 📊 Key Findings

The findings below are based on the query results obtained during this case study.

### 1. Traffic & Engagement

| Metric | Result |
|---|---|
| Total visits / unique users | 900 / 289 |
| Avg events per visit | 3.74 |
| Busiest month | November — 207 visits, 4.23 events/visit |
| Quietest month (no campaign) | July — 137 visits, 2.91 events/visit |
| Mobile share of visits | 55% (497 of 900) |
| Events per visit by device | Tablet 3.89 · Desktop 3.82 · Mobile 3.66 |

### 2. Product Conversion

| Metric | Result |
|---|---|
| Overall view → purchase rate | 13.72% (234 of 1,706 views) |
| Overall cart → purchase rate | 61.74% (234 of 379 cart adds) |
| Best converter | Paper Filters x100 — 23.81% |
| Worst converter | Geisha Reserve 250g — 6.67% (195 views, only 13 purchases) |
| Most viewed product | Huila Washed 340g — 219 views, 18.72% conversion |
| Conversion by category | Accessories 23.81% · Coffee 13.64% · Brewing Gear 11.76% |

### 3. Funnel Drop-off

| Metric | Result |
|---|---|
| Overall visit → purchase conversion | 19.00% (171 of 900 visits) |
| Visits leaving before any product view | 22.89% (206 visits) |
| Largest drop-off | Product view → Add to cart — 58.07% lost |
| Cart → checkout | 72.85% |
| Checkout → purchase | 80.66% |

### 4. Entry Products & Time to Purchase

| Metric | Result |
|---|---|
| Visits with a product view → purchase | 24.64% (171 of 694) |
| Best entry product | Gooseneck Kettle — 32.65% |
| Most common entry product | Huila Washed 340g — 100 visits, 24.00% |
| Weakest entry product | Geisha Reserve 250g — 15.38% |
| Avg time first cart add → purchase | 7.85 min (163 purchases; 8 out-of-order excluded) |
| Fastest / slowest buyers by entry product | Narino Honey 5.71 min · Paper Filters 9.39 min |

### 5. Campaign Performance

| Metric | Result |
|---|---|
| Conversion — campaign vs no campaign | 25.42% (106 of 417) vs 13.46% (65 of 483) |
| Best campaign | Black Friday Brew — 36.97% conversion, 27.87% abandonment |
| Cart abandonment — no campaign | 48.00% (highest) |
| AOV — Black Friday vs no campaign | 121,045 vs 109,508 COP (+10.5%) |
| Revenue share of campaign periods | 63.2% of revenue (12.24M of 19.36M COP) in 53 of 153 days |

**Recommendations:**

- Fix the product page → cart step first (58% drop-off), starting with Geisha Reserve and the high-price gear.
- Use Gooseneck Kettle, Paper Filters and House Espresso Blend as entry points in ads and on the home page; they open the best-converting visits.
- Repeat the Black Friday Brew format (short window, lowest abandonment, highest AOV) for future campaigns.

## ⚠️ Limitations

- Synthetic, deterministic data; results show the method, not a real business.
- Purchases are attributed through cart adds (quantity 1, no order-line table).
- Campaign attribution is by visit date only (no UTM source or channel).
- `user_id` isn't deduplicated across devices; visits are treated as independent sessions.
- 8 visits with a purchase timestamped before checkout are excluded from the timing metric.
- Only 5 months of data, with 3 campaigns.

## 🧠 Skills Practiced

- Event-log validation: orphan rows, missing funnel steps, out-of-order timestamps.
- Funnel analysis with per-visit flags (`MAX(CASE…)`) and stage conversion.
- Indirect attribution: linking visit-level purchases to products through cart adds.
- Window functions: `ROW_NUMBER()` for the first-touch product, with a deterministic tie-breaker.
- Time between steps with `DATEDIFF(SECOND, …) / 60.0` and NULL-aware `AVG`.
- Date-range joins (`CAST(datetime AS DATE) BETWEEN`) with `LEFT JOIN` + `COALESCE`.
- Reshaping one summary row into stage rows with `UNION ALL`.
- Fan-out control: explicit CTE grain, `DISTINCT` lookup CTEs, `COUNT(*)` vs `COUNT(column)`.

## 🗃️ Project Structure

```text
week-06-cumbre-coffee-digital-funnel/
├── README.md
└── sql/
    ├── 00_database_setup.sql
    ├── 01_data_validation.sql
    └── 02_business_analysis.sql
```

## 🚀 Future Improvements

- [ ] Add UTM source/medium to attribute traffic by channel, not just by date.
- [ ] Add an order-lines table (quantity, discounts) for exact revenue and AOV.
- [ ] Test whether campaign lift is statistically significant.
- [ ] Add repeat-visit and cohort analysis per user.

---

⬅️ [Week 5 — Ruta Fresca](../week-05-ruta-fresca-delivery-threshold/) · 🏠 [Back to the challenge overview](../README.md)

*Part of an original 8-Week SQL Challenge portfolio focused on solving business problems through SQL and data analysis.*
