
# 🏗️ Week 4 — Andes Equipment Rental: Growth & Fleet Allocation

> **8-Week SQL Challenge · Case Study 04**  
> Analyzing branch growth, fleet utilization, and revenue trends for an equipment rental company using Microsoft SQL Server.

[![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)](https://learn.microsoft.com/en-us/sql/sql-server/)
![Dataset](https://img.shields.io/badge/Dataset-Synthetic-blue)
![Status](https://img.shields.io/badge/Status-Completed-success)

---

## 📚 Table of Contents

- [Business Scenario](#-business-scenario)
- [Dataset Overview](#-dataset-overview)
- [Business Questions](#-business-questions)
- [SQL Solutions](#-sql-solutions)
- [Key Findings](#-key-findings)
- [Data Quality and Limitations](#-data-quality-and-limitations)
- [Skills Practiced](#-skills-practiced)
- [Project Structure](#-project-structure)
- [Future Improvements](#-future-improvements)

---

## 🎯 Business Scenario

Andes Equipment Rental is a fictional company that rents construction equipment (excavators, aerial lifts, generators, compactors, and scaffolding) from 6 branches in Colombia.

Management wants to know which branches and equipment categories drive growth, where the fleet is under- or over-used, and where capacity should be added or reallocated.

**Mission:** Use SQL to measure revenue, fleet utilization, and growth by branch and category, and identify where equipment capacity should be added or moved.

## 🗂️ Dataset Overview

| Attribute | Details |
|---|---|
| Business | Construction equipment rental |
| Data source | Synthetic data generated with one deterministic T-SQL script (`00_database_setup.sql`) |
| Observation period | Rentals starting January 2024 – December 2025 |
| Observation cutoff | December 31, 2025 (70 rentals end in January 2026) |
| Currency | USD |
| Database | Microsoft SQL Server (`AndesRental`) |

The data is generated entirely in SQL Server: no CSV files and no Python. The script produces the same result on every run.

### Source Tables

| Dataset | Records | Description | Key columns |
|---|---:|---|---|
| `branches` | 6 | Rental branches | branch_id, branch_name, city, opened_date |
| `equipment` | 120 | Fleet units | equipment_id, branch_id, category, daily_rate, acquired_date |
| `rentals` | 5,709 | Rental transactions | rental_id, equipment_id, customer_segment, start_date, end_date, revenue |

### Fleet Events

- Cartagena opened on 2024-07-01 with 12 units.
- Bogotá and Medellín added 4 units each on 2025-03-01.
- All other units were acquired before the analysis period.

## 🔎 Business Questions

Expand each section to explore the analytical questions addressed in this case study.

<details>
<summary><strong>Q1 — What are the revenue, rental count, and rental days by branch and category?</strong></summary>

**Business objective:** Set the baseline: which branches and equipment categories drive revenue.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
;WITH  branches_equipment_info AS (
SELECT
	e.equipment_id,
	e.branch_id,
	b.branch_name,
	e.category
FROM dbo.equipment e
LEFT JOIN dbo.branches b
	ON e.branch_id = b.branch_id
),

equipment_rentals_info AS (
SELECT
	r.rental_id,
	b.equipment_id,
	b.branch_id,
	b.branch_name,
	b.category,
	r.start_date,
	r.end_date,
	DATEDIFF (DAY,r.start_date,r.end_date) + 1 AS dif_rental_days,
	r.revenue
FROM dbo.rentals r
LEFT JOIN branches_equipment_info b
	ON r.equipment_id = b.equipment_id
)

SELECT
	CASE WHEN GROUPING(branch_name) = 1 THEN 'All branches'   ELSE branch_name END AS branch_name,
    CASE WHEN GROUPING(category)    = 1 THEN 'All categories' ELSE category    END AS category,
	COUNT (*) AS total_rentals,
	SUM (dif_rental_days) AS rental_days,
	SUM (revenue) AS total_revenue
FROM equipment_rentals_info
GROUP BY ROLLUP (branch_name, category)
ORDER BY GROUPING (branch_name), branch_name, GROUPING(category), category;
```

**Result:** Branch subtotals shown; the full 37-row output is in the script.

| branch_name | total_rentals | rental_days | total_revenue |
|---|---:|---:|---:|
| Andes Bogotá | 1,775 | 14,793 | 1,809,016.11 |
| Andes Medellín | 1,103 | 9,218 | 1,077,342.42 |
| Andes Cali | 877 | 7,512 | 877,630.17 |
| Andes Barranquilla | 866 | 6,999 | 795,748.43 |
| Andes Cartagena | 633 | 5,614 | 701,436.34 |
| Andes Bucaramanga | 455 | 4,130 | 465,742.06 |
| **All branches** | **5,709** | **48,266** | **5,726,915.53** |

**Insight:** Bogotá generates 31.6% of revenue. Excavators are 19% of rentals but 50.9% of revenue. Cartagena opened in mid-2024 with 12 units and already outearns Bucaramanga, which has 15 units and a full two years of data.

</details>

<details>
<summary><strong>Q2 — What is each branch's fleet utilization?</strong></summary>

**Business objective:** Find under- and over-used fleets to guide where equipment should go.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
;WITH  unit_availability AS (
SELECT
	e.equipment_id,
	b.branch_name,
	DATEDIFF(DAY,
                 CASE WHEN e.acquired_date > '2024-01-01' THEN e.acquired_date ELSE '2024-01-01' END,
                 '2025-12-31') + 1 AS available_days
FROM dbo.equipment e
JOIN dbo.branches b
	ON e.branch_id = b.branch_id
),

unit_rented_days AS (
SELECT
	equipment_id,
	SUM(DATEDIFF(DAY,
                     start_date,
                     CASE WHEN end_date > '2025-12-31' THEN '2025-12-31' ELSE end_date END) + 1) AS rented_days
FROM dbo.rentals
GROUP BY equipment_id
),

rented_availability_info AS (
SELECT
	a.branch_name,
	a.equipment_id,
	a.available_days,
	r.rented_days
FROM unit_availability a
LEFT JOIN unit_rented_days r
	ON a.equipment_id = r.equipment_id
)

SELECT
	branch_name,
	COUNT (*) AS fleet_units,
	SUM (available_days) AS available_days,
	SUM (COALESCE(rented_days,0)) AS rented_days,
	CAST(SUM(COALESCE(rented_days,0))*100.0 / SUM (available_days) AS DECIMAL (5,1)) AS utilization_pct
FROM rented_availability_info
GROUP BY branch_name
ORDER BY utilization_pct DESC;
```

**Result:**

| branch_name | fleet_units | available_days | rented_days | utilization_pct |
|---|---:|---:|---:|---:|
| Andes Cartagena | 12 | 6,588 | 5,539 | 84.1 |
| Andes Bogotá | 30 | 20,230 | 14,678 | 72.6 |
| Andes Medellín | 25 | 16,575 | 9,109 | 55.0 |
| Andes Barranquilla | 18 | 13,158 | 6,946 | 52.8 |
| Andes Cali | 20 | 14,620 | 7,435 | 50.9 |
| Andes Bucaramanga | 15 | 10,965 | 4,068 | 37.1 |

**Insight:** Cartagena runs at 84.1% with the smallest fleet, so it is under-supplied. Bucaramanga sits at 37.1%, so it has idle capacity that could be reallocated.

</details>

<details>
<summary><strong>Q3 — For each equipment category, which branches earn the most revenue per available day?</strong></summary>

**Business objective:** Find where each type of equipment is most productive, to guide where new units go.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
WITH unit_availability AS (      
    SELECT
        e.equipment_id,
        e.category,
        b.branch_name,
        DATEDIFF(DAY,
                 CASE WHEN e.acquired_date > '2024-01-01' THEN e.acquired_date ELSE '2024-01-01' END,
                 '2025-12-31') + 1 AS available_days
    FROM dbo.equipment AS e
    JOIN dbo.branches  AS b
        ON e.branch_id = b.branch_id
),

unit_revenue AS (                
    SELECT
        equipment_id,
        SUM(revenue) AS revenue
    FROM dbo.rentals
    GROUP BY equipment_id
),

values_category_branch AS (
    SELECT
        a.category,
        a.branch_name,
        COUNT(*)                     AS fleet_units,
        SUM(COALESCE(r.revenue, 0))  AS total_revenue,
        CAST(SUM(COALESCE(r.revenue, 0)) / SUM(a.available_days) AS DECIMAL(10, 2)) AS revenue_per_day
    FROM unit_availability AS a
    LEFT JOIN unit_revenue AS r
        ON a.equipment_id = r.equipment_id
    GROUP BY a.category, a.branch_name
)

SELECT
    category,
    branch_name,
    fleet_units,
    total_revenue,
    revenue_per_day,
    RANK() OVER (PARTITION BY category ORDER BY revenue_per_day DESC) AS branch_rank
FROM values_category_branch
ORDER BY category, branch_rank;
```

**Result:** Top and bottom branch per category; the full 30-row output is in the script.

| category | rank 1 | revenue_per_day | rank 6 | revenue_per_day |
|---|---|---:|---|---:|
| Excavator | Andes Cartagena | 254.06 | Andes Bucaramanga | 114.50 |
| Aerial Lift | Andes Cartagena | 140.66 | Andes Bucaramanga | 53.52 |
| Generator | Andes Cartagena | 57.71 | Andes Bucaramanga | 22.20 |
| Compactor | Andes Cartagena | 35.53 | Andes Bucaramanga | 11.78 |
| Scaffolding | Andes Cartagena | 15.90 | Andes Bucaramanga | 10.37 |

**Insight:** Cartagena ranks 1st and Bucaramanga 6th in every category, so the gap comes from branch demand, not from the equipment mix. An excavator earns 2.2× more per day in Cartagena than in Bucaramanga.

</details>

<details>
<summary><strong>Q4 — How did monthly revenue change month over month, and what is the 3-month moving average?</strong></summary>

**Business objective:** Track the revenue trend and find when growth happened.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
;WITH revenue_month AS (
SELECT
	DATEFROMPARTS(YEAR(start_date), MONTH(start_date), 1) AS month_start,
	SUM (revenue) revenue
FROM dbo.rentals
GROUP BY DATEFROMPARTS(YEAR(start_date), MONTH(start_date), 1)
),

previous_revenue AS (
SELECT
	month_start,
	revenue,
	LAG (revenue) OVER (
		ORDER BY month_start ASC) AS prev_month_revenue,
	CAST ((revenue- LAG (revenue) OVER (ORDER BY month_start ASC))*100 / LAG (revenue) OVER (ORDER BY month_start ASC) AS decimal (5,1))AS mom_growth_pct
FROM revenue_month
)

SELECT
	month_start,
	revenue,
	prev_month_revenue,
	mom_growth_pct,
	CAST (COALESCE(AVG(revenue) OVER (ORDER BY month_start ROWS BETWEEN 2 PRECEDING AND CURRENT ROW),0) AS DECIMAL (10,2)) AS moving_avg_3m
FROM previous_revenue
ORDER BY month_start ASC;
```

**Result:** Key months; the full 24-row output is in the script.

| month_start | revenue | mom_growth_pct | moving_avg_3m |
|---|---:|---:|---:|
| 2024-01-01 | 183,632.75 | NULL | 183,632.75 |
| 2024-06-01 | 200,815.44 | 9.9 | 194,095.30 |
| 2024-07-01 | 228,011.78 | 13.5 | 203,830.49 |
| 2024-12-01 | 235,470.68 | 1.0 | 236,617.69 |
| 2025-02-01 | 236,707.44 | -1.8 | 237,756.38 |
| 2025-03-01 | 275,637.70 | 16.4 | 251,145.39 |
| 2025-09-01 | 271,422.99 | -2.5 | 275,217.45 |
| 2025-12-01 | 286,715.25 | 5.4 | 278,224.00 |

*The moving averages for Jan and Feb 2024 cover only 1–2 months.*

**Insight:** Revenue grew in two steps, each tied to fleet expansion: July 2024 (+13.5%, Cartagena opened) and March 2025 (+16.4%, 8 new units in Bogotá and Medellín). Since mid-2025 the moving average has flattened at about $270–278K, so growth now depends on adding capacity.

</details>

<details>
<summary><strong>Q5 — How much did each branch grow from 2024 to 2025, and what share of 2025 revenue does each branch add to the cumulative total?</strong></summary>

**Business objective:** Compare growth across branches and measure how concentrated revenue is.

**SQL file:** [`02_business_analysis.sql`](sql/02_business_analysis.sql)

```sql
;WITH branch_equipment AS (      
SELECT
	e.equipment_id,
    b.branch_name
FROM dbo.equipment AS e
JOIN dbo.branches  AS b
	ON e.branch_id = b.branch_id
),

unit_revenue AS (          
SELECT
	equipment_id,
    SUM (CASE WHEN start_date >= '2024-01-01' AND start_date < '2025-01-01'
		THEN revenue 
		ELSE 0
	END) AS revenue_2024,
	SUM (CASE WHEN start_date >= '2025-01-01' AND start_date < '2026-01-01'
		THEN revenue 
		ELSE 0
	END) AS revenue_2025
FROM dbo.rentals
GROUP BY equipment_id
),

branch_revenue AS (
SELECT
	b.branch_name,
	SUM (r.revenue_2024) AS revenue_2024,
	SUM (r.revenue_2025) AS revenue_2025,
	CAST ((SUM (r.revenue_2025) - SUM (r.revenue_2024))*100 / SUM (r.revenue_2024) AS DECIMAL (6,1))AS yoy_growth_pct
FROM branch_equipment b
LEFT JOIN unit_revenue r 
	ON b.equipment_id = r.equipment_id
GROUP BY b.branch_name
)

SELECT 
	branch_name,
	revenue_2024,
	revenue_2025,
	yoy_growth_pct,
	SUM(revenue_2025) OVER (ORDER BY revenue_2025 DESC ROWS UNBOUNDED PRECEDING) AS cumulative_revenue_2025,
	CAST( SUM(revenue_2025) OVER (ORDER BY revenue_2025 DESC ROWS UNBOUNDED PRECEDING)* 100.0 / SUM(revenue_2025) OVER () AS DECIMAL(5, 1) ) AS cumulative_share_pct
FROM branch_revenue
ORDER BY revenue_2025 DESC;
```

**Result:**

| branch_name | revenue_2024 | revenue_2025 | yoy_growth_pct | cumulative_revenue_2025 | cumulative_share_pct |
|---|---:|---:|---:|---:|---:|
| Andes Bogotá | 820,048.26 | 988,967.85 | 20.6 | 988,967.85 | 30.8 |
| Andes Medellín | 476,363.45 | 600,978.97 | 26.2 | 1,589,946.82 | 49.5 |
| Andes Cartagena | 225,410.91 | 476,025.43 | 111.2 | 2,065,972.25 | 64.3 |
| Andes Cali | 411,406.44 | 466,223.73 | 13.3 | 2,532,195.98 | 78.8 |
| Andes Barranquilla | 368,747.63 | 427,000.80 | 15.8 | 2,959,196.78 | 92.1 |
| Andes Bucaramanga | 212,429.93 | 253,312.13 | 19.2 | 3,212,508.91 | 100.0 |

**Insight:** Total revenue grew 27.8%, and every branch grew. Bogotá and Medellín generate half of 2025 revenue (49.5%). Cartagena's +111.2% compares a full year with a half year (it opened in July 2024). Without Cartagena, the other branches grew 19.5%.

</details>

## 💻 SQL Solutions

The analysis is organized into three SQL scripts:

| File | Purpose |
|---|---|
| [`00_database_setup.sql`](sql/00_database_setup.sql) | Database and table creation, and deterministic generation of the synthetic data |
| [`01_data_validation.sql`](sql/01_data_validation.sql) | Data quality checks: NULLs, duplicates, date ranges, date logic, and revenue values |
| [`02_business_analysis.sql`](sql/02_business_analysis.sql) | Business questions Q1–Q5: revenue baseline, utilization, productivity, monthly trend, and YoY growth |

The project applies SQL Server techniques including:

- Multi-step Common Table Expressions (CTEs)
- `GROUP BY ROLLUP` and `GROUPING()` for subtotals
- Conditional aggregation with `CASE WHEN`
- Window functions: `RANK()`, `LAG()`, `AVG() OVER`, and `SUM() OVER`
- Date functions: `DATEDIFF()`, `DATEADD()`, and `DATEFROMPARTS()`
- Set-based data generation with `ROW_NUMBER()` and running totals

## 📊 Key Findings

The findings below are based on the query results obtained during this case study.

### 1. Revenue Baseline

| Metric | Result |
|---|---|
| Total revenue (2024–2025) | $5.73M |
| Total rentals / rental days | 5,709 / 48,266 |
| Top branch | Bogotá — $1.81M (31.6%) |
| Lowest branch | Bucaramanga — $0.47M (8.1%) |
| Top category | Excavator — 50.9% of revenue, 19.0% of rentals |
| Lowest-value category | Scaffolding — 26.2% of rental days, 3.7% of revenue |

### 2. Fleet Utilization

| Metric | Result |
|---|---|
| Network utilization (2024–2025) | 58.2% |
| Highest utilization | Cartagena — 84.1% (12 units) |
| Lowest utilization | Bucaramanga — 37.1% (15 units) |
| Gap between highest and lowest | 47.0 pp |

### 3. Branch Productivity by Category

| Metric | Result |
|---|---|
| Top branch in all 5 categories | Cartagena |
| Bottom branch in all 5 categories | Bucaramanga |
| Excavator revenue/day (best vs worst) | $254.06 vs $114.50 (2.2×) |
| Bogotá rank across categories | 2nd in all 5 |

### 4. Monthly Revenue Trend

| Metric | Result |
|---|---|
| Monthly revenue, Jan 2024 → Dec 2025 | $183.6K → $286.7K (+56.1%) |
| 3-month moving average, Mar 2024 → Dec 2025 | $180.1K → $278.2K (+54.5%) |
| Months with positive MoM growth | 13 of 23 |
| Biggest MoM jumps | Mar 2025 (+16.4%), Jul 2024 (+13.5%) |
| Moving average since mid-2025 | Flat at ~$270–278K |

### 5. Year-over-Year Growth

| Metric | Result |
|---|---|
| Total revenue 2024 → 2025 | $2.51M → $3.21M (+27.8%) |
| Growth excluding Cartagena (opened Jul 2024) | +19.5% |
| Fastest-growing mature branch | Medellín — +26.2% |
| Slowest-growing branch | Cali — +13.3% |
| Revenue share of top 2 branches (2025) | 49.5% (Bogotá + Medellín) |

**Recommendation:** Move part of Bucaramanga's idle capacity (37.1% utilization) to Cartagena (84.1%), and put any new excavators and aerial lifts in Cartagena and Bogotá first.

## 🧹 Data Quality and Limitations

### Data validation

The checks in [`01_data_validation.sql`](sql/01_data_validation.sql) returned the following results:

| Check | Result |
|---|---|
| NULLs in key columns | 0 |
| Duplicate rentals (unit + start date) | 0 |
| Rental start range | 2024-01-02 → 2025-12-31 |
| End date before start date | 0 |
| Rentals before unit was acquired | 0 |
| Rentals ending in 2026 | 70 (rented days capped at 2025-12-31 in Q2) |
| Non-positive revenue | 0 |

### Remaining limitations

- The data is synthetic; its patterns are designed, not observed.
- Revenue is credited to the month and year of `start_date`. The 70 rentals that end in January 2026 count fully in 2025 revenue; their rented days are capped at 2025-12-31 in Q2.
- Cartagena has only 6 months of 2024 data, which inflates its year-over-year growth.
- Utilization does not account for maintenance downtime or transfers between branches.

## 🧠 Skills Practiced

- Subtotals and grand totals with `GROUP BY ROLLUP` and `GROUPING()`
- Multi-step CTEs, pre-aggregating to one row per unit to avoid join fan-out
- Window functions: `RANK() OVER (PARTITION BY)`, `LAG()` for MoM growth, and a moving average with `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW`
- Conditional aggregation, plus running totals and shares with `SUM() OVER ()`
- Deterministic synthetic data generation in T-SQL

## 🗃️ Project Structure

```text
week-04-equipment-rental-growth/
├── README.md
└── sql/
    ├── 00_database_setup.sql
    ├── 01_data_validation.sql
    └── 02_business_analysis.sql
```

## 🚀 Future Improvements

- [ ] Forecast Q1 2026 revenue by branch from the recent average growth rate (planned as Q6, cut for time).
- [ ] Simulate reallocating units from Bucaramanga to Cartagena and estimate the revenue impact.
- [ ] Add a maintenance and downtime table to measure utilization against truly available days.

---

*Part of an original 8-Week SQL Challenge portfolio focused on solving business problems through SQL and data analysis.*
