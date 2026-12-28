# 🛠️ Week 7 — Obra Viva: Merchandising Analysis

> **8-Week SQL Challenge · Case Study 07**  
> Revenue, discounts, product penetration, and product pairs for a home-improvement retailer in T-SQL.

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

Obra Viva is a fictional home-improvement retailer in Bogotá that sells tools, paint, and electrical products.

The merchandising team assigns shelf space and discounts without sales evidence. It wants to know which categories, segments, and products drive sales, where discounts cost the most, and which products to display together.

**Mission:** Use SQL to measure revenue, discounts, product reach, and product pairs from the retailer's sales lines.

## 🗂️ Dataset Overview

| Attribute | Details |
|---|---|
| Business | Home-improvement retailer |
| Data source | Synthetic, deterministic data created by one T-SQL script (`00_database_setup.sql`) |
| Observation period | 2026-01-01 → 2026-06-30 |
| Currency | USD |
| Database | Microsoft SQL Server (`ObraViva`) |

### Source Tables

| Table | Rows | Description | Key columns |
|---|---:|---|---|
| `products` | 18 | 3 categories → 6 segments → 3 products each | `product_id`, `category`, `segment`, `product_name`, `list_price` |
| `sales` | 2,786 | One row per product per transaction (1,000 transactions, 5,093 units) | `sale_line_id`, `transaction_id`, `sale_date`, `product_id`, `quantity`, `unit_price`, `discount_pct` |
| **Total** | **2,804** | | |

**Note:** `discount_pct` stores 10% as `10.00`. `sales` has no foreign key on purpose, so the orphan check can detect errors.

## 🧹 Data Validation

The checks in [`01_data_validation.sql`](sql/01_data_validation.sql) returned the following results:

| Check | Result | Action |
|---|---|---|
| Duplicate product within a transaction | 0 | None needed |
| Nulls in `sales` columns | 0 | None needed |
| Orphan `product_id` | 0 | None needed |
| Invalid quantity, price, or discount | 0 | None needed |
| `unit_price` different from `list_price` | 0 | None needed |

Each check was tested by temporarily reversing its condition, to confirm that it can return rows.

## 🔎 Business Questions

Expand each section to explore the analytical questions addressed in this case study.

1. [What are gross revenue, discounts, and net revenue by category?](#q1)
2. [What share of its category's net revenue does each segment have?](#q2)
3. [Which product leads each segment by net revenue?](#q3)
4. [What percentage of transactions include each product?](#q4)
5. [Which 5 product pairs are bought together most often?](#q5)

<a id="q1"></a>
<details>
<summary><strong>Q1 — What are gross revenue, discounts, and net revenue by category?</strong></summary>

**Business objective:** Identify which categories generate the most revenue and where discounts cost the most.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q1. What are gross revenue, discounts, and net revenue by category?
-- grain: 1 row per category
;WITH revenue_cat AS (
SELECT
	p.category AS category,
	SUM (s.quantity * s.unit_price) AS gross_revenue,
	SUM (s.quantity * s.unit_price * (s.discount_pct/100)) AS discount_amount
FROM dbo.products p
JOIN dbo.sales s
	ON p.product_id = s.product_id
GROUP BY p.category
)

SELECT
	category,
	CAST (gross_revenue AS decimal (10,2)) AS gross_revenue,
	CAST (discount_amount AS decimal (10,2)) AS discount_amount,
	CAST (gross_revenue - discount_amount AS decimal (10,2)) AS net_revenue,
	CAST (discount_amount*100/gross_revenue AS decimal (10,2)) AS discount_rate_pct
FROM revenue_cat
ORDER BY net_revenue DESC;
```

**Result:**

| category | gross_revenue | discount_amount | net_revenue | discount_rate_pct |
|---|---:|---:|---:|---:|
| Paint | 48462.00 | 2458.92 | 46003.09 | 5.07 |
| Tools | 41263.75 | 1260.86 | 40002.89 | 3.06 |
| Electrical | 32606.70 | 915.75 | 31690.95 | 2.81 |

**Note:** Paint's discount and net revenue add up to 0.01 more than gross because each value is rounded separately.

**Insight:** Paint leads net revenue but also has the highest discount rate (5.07%). It generates 39.6% of gross revenue and 53.0% of all discounts.

</details>

<a id="q2"></a>
<details>
<summary><strong>Q2 — What share of its category's net revenue does each segment have?</strong></summary>

**Business objective:** Show whether each category depends on one segment or has balanced sales.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q2. What share of its category's net revenue does each segment have?
-- grain: 1 row per segment (with its category)
;WITH revenue_cat_seg AS (
SELECT
	p.category AS category,
	p.segment AS segment,
	SUM (s.quantity * s.unit_price) AS gross_revenue,
	SUM (s.quantity * s.unit_price * (s.discount_pct/100)) AS discount_amount
FROM dbo.products p
JOIN dbo.sales s
	ON p.product_id = s.product_id
GROUP BY p.category, p.segment
)

SELECT
	category,
	segment,
	CAST ((gross_revenue - discount_amount) AS decimal (10,2)) AS net_revenue,
	CAST ((gross_revenue - discount_amount)*100/(SUM (gross_revenue - discount_amount) OVER (PARTITION BY category)) AS decimal (10,2) ) AS category_share_pct
FROM revenue_cat_seg
ORDER BY category,category_share_pct DESC;
```

**Result:**

| category | segment | net_revenue | category_share_pct |
|---|---|---:|---:|
| Electrical | Lighting | 16227.27 | 51.20 |
| Electrical | Wiring | 15463.69 | 48.80 |
| Paint | Wall Paint | 38200.56 | 83.04 |
| Paint | Painting Supplies | 7802.52 | 16.96 |
| Tools | Power Tools | 30572.83 | 76.43 |
| Tools | Hand Tools | 9430.06 | 23.57 |

**Insight:** Paint and Tools each depend on one segment for more than 75% of net revenue, while Electrical is almost evenly split.

</details>

<a id="q3"></a>
<details>
<summary><strong>Q3 — Which product leads each segment by net revenue?</strong></summary>

**Business objective:** Identify the first candidate for the best shelf position in each segment.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q3. Which product leads each segment by net revenue?
-- grain: 1 row per product (with its category and segment)
;WITH revenue_seg_product AS (
SELECT
	p.category AS category,
	p.segment AS segment,
	p.product_name AS product_name,
	SUM (s.quantity * s.unit_price) AS gross_revenue,
	SUM (s.quantity * s.unit_price * (s.discount_pct/100)) AS discount_amount
FROM dbo.products p
JOIN dbo.sales s
	ON p.product_id = s.product_id
GROUP BY p.category, p.segment, p.product_name
),

-- grain: 1 row per product
net_revenue_val AS (
SELECT
	category,
	segment,
	product_name,
	gross_revenue - discount_amount AS net_revenue
FROM revenue_seg_product
),

-- grain: 1 row per product, ranked by net revenue within its segment
rank_net AS (
SELECT
	category,
	segment,
	product_name,
	net_revenue,
	RANK () OVER (PARTITION BY category,segment ORDER BY net_revenue DESC) AS net_revenue_rank
FROM net_revenue_val
)

SELECT
	category,
	segment,
	product_name,
	CAST (net_revenue AS decimal(10,2)) AS net_revenue
FROM rank_net
WHERE net_revenue_rank = 1
ORDER BY net_revenue DESC;
```

**Result:**

| category | segment | product_name | net_revenue |
|---|---|---|---:|
| Paint | Wall Paint | Interior Paint 1 gal | 23243.85 |
| Tools | Power Tools | Cordless Drill | 18236.22 |
| Electrical | Wiring | Electrical Cable 25 m | 11224.17 |
| Electrical | Lighting | LED Bulb 4-Pack | 9371.21 |
| Tools | Hand Tools | Screwdriver Set | 4984.98 |
| Paint | Painting Supplies | Paint Roller Set | 3788.33 |

**Insight:** The six segment leaders generate 60.2% of total net revenue. Interior Paint alone contributes 19.7%.

</details>

<a id="q4"></a>
<details>
<summary><strong>Q4 — What percentage of transactions include each product?</strong></summary>

**Business objective:** Find the products that appear most often in purchases, regardless of price.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q4. What percentage of transactions include each product?
-- grain: 1 row per product
;WITH sales_products AS (
SELECT
	p.product_name,
	COUNT (DISTINCT s.transaction_id) transactions_with_product
FROM dbo.products p
JOIN dbo.sales s
	ON p.product_id = s.product_id
GROUP BY p.product_name
),

-- grain: 1 row in total
transaction_tot AS (
SELECT 
	COUNT(DISTINCT transaction_id) AS tot_transaction
FROM dbo.sales
)

SELECT
	s.product_name,
	s.transactions_with_product,
	CAST ((s.transactions_with_product*100.0 / t.tot_transaction) AS decimal (10,2)) AS penetration_pct
FROM sales_products s
CROSS JOIN transaction_tot t
ORDER BY penetration_pct DESC, product_name;
```

**Result:** Key rows. Full output (18 rows) in the script.

| product_name | transactions_with_product | penetration_pct |
|---|---:|---:|
| Interior Paint 1 gal | 294 | 29.40 |
| LED Bulb 4-Pack | 294 | 29.40 |
| Paint Roller Set | 238 | 23.80 |
| Masking Tape | 218 | 21.80 |
| Screwdriver Set | 188 | 18.80 |
| Circular Saw (lowest) | 58 | 5.80 |

**Insight:** LED Bulb 4-Pack appears in as many transactions as Interior Paint (29.4%) but earns less than half its net revenue. Penetration shows customer reach that revenue rankings hide.

</details>

<a id="q5"></a>
<details>
<summary><strong>Q5 — Which 5 product pairs are bought together most often?</strong></summary>

**Business objective:** Identify products to display together.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
--Q5. Which 5 product pairs are bought together most often?
-- grain: 1 row per product pair per transaction
WITH product_pairs AS (
SELECT
	a.product_id AS product_id_a,
	b.product_id AS product_id_b
FROM dbo.sales a
JOIN dbo.sales b
	ON a.transaction_id = b.transaction_id
	AND a.product_id < b.product_id
),

-- grain: 1 row per product pair
pair_counts AS (
SELECT
	product_id_a,
	product_id_b,
	COUNT(*) AS transactions_together
FROM product_pairs
GROUP BY product_id_a, product_id_b
)

SELECT TOP (5)
    pa.product_name AS product_a,
    pb.product_name AS product_b,
    pc.transactions_together
FROM pair_counts pc
JOIN dbo.products pa
    ON pc.product_id_a = pa.product_id
JOIN dbo.products pb
    ON pc.product_id_b = pb.product_id
ORDER BY pc.transactions_together DESC;
```

**Result:**

| product_a | product_b | transactions_together |
|---|---|---:|
| Interior Paint 1 gal | Paint Roller Set | 162 |
| Interior Paint 1 gal | Masking Tape | 95 |
| Electrical Cable 25 m | Wall Outlet | 91 |
| Cordless Drill | Screwdriver Set | 86 |
| Interior Paint 1 gal | LED Bulb 4-Pack | 73 |

**Insight:** 55.1% of Interior Paint transactions also include a Paint Roller Set, the strongest case for a joint display. Interior Paint + LED Bulb likely ranks fifth because both products are popular, not because customers buy them as a set.

</details>

## 💻 SQL Solutions

The analysis is organized into three SQL scripts:

| File | Purpose |
|---|---|
| [`00_database_setup.sql`](sql/00_database_setup.sql) | Database and table creation, and loading of the synthetic data |
| [`01_data_validation.sql`](sql/01_data_validation.sql) | Data quality checks: duplicates, nulls, orphan products, invalid values, and prices |
| [`02_business_analysis.sql`](sql/02_business_analysis.sql) | Business questions Q1–Q5: category revenue and discounts, segment share, leading products, penetration, and product pairs |

The project applies SQL Server techniques including:

- Common Table Expressions (CTEs), each commented with its grain
- Shares within a group with `SUM() OVER (PARTITION BY …)`
- `RANK()` to find the leading product in each segment
- `COUNT(DISTINCT …)` with a `CROSS JOIN` total for penetration
- A self-join with `a.product_id < b.product_id` for product pairs

## 📊 Key Findings

The findings below are based on the query results obtained during this case study.

### 1. Revenue and Discounts by Category

| Metric | Result |
|---|---|
| Total net revenue | $117,696.92 |
| Total discounts | $4,635.53 (3.79% of gross revenue) |
| Top category by net revenue | Paint ($46,003.09) |
| Highest discount rate | Paint (5.07%) |
| Paint's share of all discounts | 53.0% |

### 2. Segment Share Within Each Category

| Metric | Result |
|---|---|
| Most concentrated category | Paint (Wall Paint: 83.04%) |
| Second most concentrated | Tools (Power Tools: 76.43%) |
| Most balanced category | Electrical (Lighting 51.20%, Wiring 48.80%) |

### 3. Leading Products by Segment

| Metric | Result |
|---|---|
| Top product overall | Interior Paint 1 gal ($23,243.85) |
| Second product overall | Cordless Drill ($18,236.22) |
| Six segment leaders' share of net revenue | 60.2% |

### 4. Product Penetration

| Metric | Result |
|---|---|
| Transactions analyzed | 1,000 |
| Highest penetration | Interior Paint and LED Bulb 4-Pack (29.40% each) |
| Third highest | Paint Roller Set (23.80%) |
| Lowest penetration | Circular Saw (5.80%) |

### 5. Products Bought Together

| Metric | Result |
|---|---|
| Most frequent pair | Interior Paint + Paint Roller Set (162 transactions) |
| Interior Paint transactions that include a roller set | 55.1% |
| Top electrical pair | Electrical Cable + Wall Outlet (91 transactions) |
| Top tools pair | Cordless Drill + Screwdriver Set (86 transactions) |

**Recommendations:**

- Display roller sets and masking tape next to Interior Paint, and wall outlets next to electrical cable.
- Review Paint discounts first: the category takes 53% of all discounts.
- Place LED bulbs where many customers pass, since they reach as many transactions as Interior Paint.

## ⚠️ Limitations

- Synthetic data with built-in sales patterns: the findings demonstrate the method, not real market behavior.
- The data was generated clean, so this case does not show data cleaning (see Week 5).
- There are no product costs, so the analysis covers revenue, not profit.
- Raw pair counts favor popular products and do not prove that one purchase causes another.
- The data covers only 6 months.

## 🧠 Skills Practiced

- Revenue and discount calculations with `DECIMAL`, rounding only in the final `SELECT`.
- Window functions by group: shares with `SUM() OVER (PARTITION BY …)` and leaders with `RANK()`.
- Choosing the correct grain: distinct transactions for penetration, and one row per pair in a self-join.

## 🗃️ Project Structure

```text
week-07-obra-viva-merchandising-analysis/
├── README.md
└── sql/
    ├── 00_database_setup.sql
    ├── 01_data_validation.sql
    └── 02_business_analysis.sql
```

## 🚀 Future Improvements

- [ ] Add product costs to compare discounts with profit margin.
- [ ] Compare pair counts with the count expected by chance (lift).
- [ ] Add member status to compare customer groups.

---

⬅️ [Week 6 — Cumbre Coffee Co.](../week-06-cumbre-coffee-digital-funnel/) · 🏠 [Back to the challenge overview](../README.md)

*Part of an original 8-Week SQL Challenge portfolio focused on solving business problems through SQL and data analysis.*
