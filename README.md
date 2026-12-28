# 🧠 8-Week SQL Challenge

> A business-driven SQL portfolio exploring real-world and synthetic datasets through data analysis, problem-solving, and actionable insights.

[![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)](https://learn.microsoft.com/en-us/sql/sql-server/)
![Case Studies](https://img.shields.io/badge/Case%20Studies-8-blue)
![Progress](https://img.shields.io/badge/Progress-7%2F8%20Weeks-orange)

Welcome! This repository documents my **8-week SQL challenge**, where I solve original business cases using Microsoft SQL Server, real-world datasets, and synthetic data.

Rather than focusing only on SQL syntax, each case study follows a business-driven analytical workflow: understanding the problem, profiling the data, developing queries, validating results, and communicating meaningful findings.

The goal is to strengthen my SQL skills while developing the analytical thinking required to transform raw data into actionable business insights.

## 🎯 Challenge Objectives

- Strengthen SQL skills through practical business questions.
- Practice data cleaning, transformation, aggregation, and analysis.
- Develop the ability to translate query results into business insights.
- Work with real-world datasets and understand their limitations.
- Build a portfolio demonstrating analytical thinking and technical skills.
- Progress from foundational SQL techniques toward more advanced analysis.

## 🗺️ Challenge Roadmap

| Week | Case Study | Focus Areas | Status |
|---|---|---|---|
| [01](./week-01-customer-analytics/) | Customer Analytics | Data profiling, transaction analysis, customer revenue, purchasing behavior | ✅ Completed |
| [02](./week-02-service-request-operations/) | NYC 311 Service Request Operations & Performance | Data quality, service demand, geographic analysis, window functions, resolution times | ✅ Completed |
| [03](./week-03-subscription-analytics/) | StreamFlow Subscription Analytics & Customer Lifecycle | Subscription conversion, churn, plan transitions, retention, payment generation, revenue analysis | ✅ Completed |
| [04](./week-04-equipment-rental-growth/) | Andes Equipment Rental — Growth & Fleet Allocation | Business growth · Fleet utilization · Performance trends | ✅ Completed |
| [05](./week-05-ruta-fresca-delivery-threshold/) | Ruta Fresca — Free-Delivery Threshold Impact | Data cleaning, before/after impact analysis | ✅ Completed |
| [06](./week-06-cumbre-coffee-digital-funnel/) | Cumbre Coffee Co. — Digital Funnel & Campaign Analysis | Digital analytics, conversion funnel, product conversion, campaign performance | ✅ Completed |
| [07](./week-07-obra-viva-merchandising-analysis/) | Obra Viva — Merchandising Analysis | Revenue and discounts, segment share, product penetration, product pairs | ✅ Completed |
| 08 | To be announced | Capstone analysis and business recommendations | 🔜 Planned |

*The roadmap is provisional. Upcoming case studies will be defined around their business scenarios, datasets, and analytical objectives.*

## 🔍 Featured Case Studies

### Week 1 — Customer Analytics

**Business question:** Which customers contribute the most transaction value, and what can purchasing behavior tell us about customer value?

**Dataset:** [UCI Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail)

Using 541,909 raw transaction records, I explored transaction quality, customer-level revenue, purchasing quantities, and invoice counts.

**Key activities:**
- Profiled and validated raw transaction data.
- Checked data types, missing values, and conversion issues.
- Compared positive-quantity transaction value with net transaction value.
- Ranked customers by net transaction value.
- Examined purchasing frequency and revenue-per-net-unit metrics.

**Key takeaway:** Customer transaction value and purchasing frequency provide complementary perspectives for understanding customer contribution.

📂 **[Explore Week 1 — Customer Analytics](./week-01-customer-analytics/)**

---

### Week 2 — NYC 311 Service Request Operations & Performance

**Business question:** Where is demand for public services concentrated, how is the workload distributed across agencies, and what can resolution times reveal about service operations?

**Dataset:** [NYC 311 Service Requests — NYC Open Data](https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2020-to-Present/erm2-nwe9)

Using the Socrata API, I extracted **348,180 service request records** for January 2025 and analyzed service demand, geographic distribution, agency workload, and resolution patterns.

**Key activities:**
- Imported and profiled 348,180 records in SQL Server.
- Evaluated missing values, duplicate identifiers, and date inconsistencies.
- Identified the most frequent complaint categories and their demand shares.
- Compared service request volumes across NYC boroughs.
- Analyzed workload distribution across government agencies.
- Calculated average and median resolution times overall and by agency.
- Investigated inconsistencies between request status and closure dates.

**Key findings:**
- The three most frequent complaint categories account for approximately **52.04%** of all requests.
- The Bronx and Brooklyn account for approximately **59.74%** of requests.
- NYPD and HPD handle approximately **75.76%** of the requests.
- Average resolution time is **242.21 hours**, compared with a median of **15.65 hours**, indicating a strongly right-skewed distribution.

**Key takeaway:** Operational demand is concentrated across specific complaint categories, boroughs, and agencies. Resolution-time analysis also demonstrates why averages, medians, and data-quality checks should be considered together.

📂 **[Explore Week 2 — NYC 311 Service Request Operations & Performance](./week-02-service-request-operations/)**

---

### Week 3 — StreamFlow Subscription Analytics & Customer Lifecycle

**Business question:** How effectively does a subscription business convert trial users, retain customers, manage subscription changes, and generate revenue?

**Dataset:** Synthetic subscription data generated using Python and pandas.

The project simulates a digital audio streaming company with 1,000 customers, seven subscription plans, 1,150 subscription lifecycles, and 3,000 subscription events.

Using SQL Server, I analyzed customer acquisition, trial conversion, subscription churn, plan transitions, retention, and simulated revenue. I also generated a payment history using SQL based on defined subscription billing rules.

**Key activities:**
- Generated and imported synthetic datasets using Python and pandas.
- Designed relational tables with primary keys, foreign keys, and constraints.
- Profiled source data and validated referential integrity.
- Analyzed monthly customer acquisition and cohort conversion.
- Calculated trial-to-paid conversion and subscription churn.
- Used window functions to identify plan transitions and historical subscription states.
- Evaluated repeat subscription lifecycles and 90-day retention.
- Generated recurring payment records and analyzed revenue by plan and billing frequency.

**Key findings:**
- Trial-to-paid conversion reached **94.87%**, representing 1,091 converted subscription lifecycles.
- Lifecycle churn was **31.39%**, based on 361 ended subscriptions.
- **15%** of customers had multiple subscription lifecycles.
- 90-day lifecycle retention reached **90.32%**.
- Monthly-to-annual billing transitions accounted for **95 events**.
- Total simulated revenue reached **$180,144.09** across 6,191 payment records.
- Family Annual generated the highest revenue, contributing **$49,317.26**.

**Key takeaway:** Subscription analytics requires connecting customer behavior, lifecycle events, billing rules, and revenue metrics. The case study also highlights the importance of documenting assumptions and data limitations when working with synthetic business data.

📂 **[Explore Week 3 — StreamFlow Subscription Analytics & Customer Lifecycle](./week-03-subscription-analytics/)**

---

### Week 4 — Andes Equipment Rental — Growth & Fleet Allocation

**Business question:** Which branches and equipment drive growth, and where should fleet capacity be added or reallocated?

**Dataset:** Synthetic equipment rental data generated in T-SQL.

The project simulates a construction equipment rental company in Colombia with 3 tables and approximately 5,800 rows: 6 branches, 120 fleet units, and 5,709 rentals from 2024 to 2025.

**Key activities:**
- Generated deterministic synthetic data with a single T-SQL script.
- Validated key columns, duplicates, date ranges, and revenue values.
- Measured fleet utilization and revenue per available day by branch and category.
- Analyzed monthly and year-over-year revenue trends using window functions.

**Key findings:**
- Excavators drive **50.9% of revenue** from only 19% of rentals; Bogotá alone contributes **31.6%** of the $5.73M total.
- Fleet utilization ranges from **84.1% (Cartagena)** to **37.1% (Bucaramanga)**, which points to reallocating units between branches.
- An excavator earns **2.2× more per available day** in Cartagena ($254) than in Bucaramanga ($115); the same ranking holds in all 5 categories.
- Monthly revenue grew **56%** in two steps that match fleet expansions (Jul 2024 +13.5%, Mar 2025 +16.4%), then flattened at about $275K per month.
- Revenue grew **27.8% YoY** to $3.21M; Bogotá and Medellín make up **half of 2025 revenue**, and every branch grew.

**Key takeaway:** Growth follows capacity — moving idle units to high-demand branches is the fastest lever.

📂 **[Explore Week 4 — Andes Equipment Rental — Growth & Fleet Allocation](./week-04-equipment-rental-growth/)**

---

### Week 5 — Ruta Fresca — Free-Delivery Threshold Impact

**Business question:** Did replacing a flat delivery fee with free delivery over COP 80,000 increase total revenue, and in which zones?

**Dataset:** Synthetic grocery delivery orders (5,754 raw → 5,589 clean), 24 weeks, 5 Bogotá zones.

I cleaned a messy raw export (mixed date formats, inconsistent text, duplicates, invalid values), then measured the policy's impact overall and by zone.

**Key activities:**
- Cleaned the raw data with documented row counts for every issue.
- Built a weekly KPI series with CTEs.
- Used window functions: `LAG`, a moving average, and `RANK`.
- Compared before vs after with conditional aggregation.

**Key findings:**
- AOV is set by zone, not by channel: Kennedy and Engativa run about **11% below** the other zones, while all channels sit within 1% of each other.
- The effect was immediate and lasting in Chapinero, Usaquen and Suba: the share of orders at or above the free-delivery threshold rose from about **25%** to **43–56%** every week after the change. In Kennedy and Engativa it was large but volatile week to week, with the 12-week average rising from about **9%** to about **25%**.
- The AOV jump in week 13 (**+18.4%**) was three times the normal weekly swing, and the 4-week moving average rose about **11%** by week 24.
- The free-delivery threshold paid off: **COP 5.5M** in fees given up was outweighed by **COP 33.9M** in extra sales, for **+16.1% total revenue**.
- The policy worked in all 5 zones (**+15% to +19.5%** total revenue); lower-AOV zones gained the most, so no zone needs a rollback.

**Key takeaway:** Clean first, then measure. A verified clean table made the before/after comparison trustworthy, and the result supports keeping the threshold everywhere.

📂 **[Explore Week 5 — Ruta Fresca — Free-Delivery Threshold Impact](./week-05-ruta-fresca-delivery-threshold/)**

---

### Week 6 — Cumbre Coffee Co. — Digital Funnel & Campaign Analysis

**Business question:** Where do online visitors drop off before buying, which products convert, and do campaigns bring better customers or just more traffic?

**Dataset:** Synthetic e-commerce event log — 4 tables, 4,290 rows (900 visits, 3,375 events), Jul–Nov 2026.

I validated the event log of a fictional online coffee shop in Bogotá, then measured its conversion funnel, product performance, entry products, and three marketing campaigns.

**Key activities:**
- Validated the event log: orphan events, missing checkouts, and out-of-order timestamps.
- Built a conversion funnel with per-visit flags.
- Measured product conversion with indirect attribution through cart adds.
- Identified the first product viewed in each visit with `ROW_NUMBER`.
- Compared campaigns with normal days using date-range joins.

**Key findings:**
- Campaign months lifted traffic up to **51%** above July (207 vs 137 visits) and deepened sessions from **2.91 to 4.23** events per visit; mobile drives **55%** of visits but has the lowest engagement.
- **13.7%** of product views end in a purchase; Paper Filters convert at **23.8%** while the premium Geisha Reserve, the 2nd most viewed product, converts at only **6.7%**.
- **19%** of visits end in a purchase; the biggest leak is product view → cart (**58% drop-off**), while **81%** of visits that reach checkout complete the order.
- Visits that start on Gooseneck Kettle, Paper Filters or House Espresso Blend convert at **31–33%**, against **24.0%** for the most common entry product; buyers take about **7.9 minutes** from first cart add to purchase.
- Campaign periods (35% of days) generated **63% of revenue**; Black Friday Brew converted at **2.7×** the no-campaign rate (37.0% vs 13.5%) with **10.5% higher AOV**.

**Key takeaway:** The checkout works; the money is lost on product pages, and well-timed campaigns nearly triple conversion.

📂 **[Explore Week 6 — Cumbre Coffee Co. — Digital Funnel & Campaign Analysis](./week-06-cumbre-coffee-digital-funnel/)**

---

### Week 7 — Obra Viva — Merchandising Analysis

**Business question:** Which categories, segments, and products drive sales, where do discounts cost the most, and which products should be displayed together?

**Dataset:** Synthetic retail sales — 2 tables, 2,804 rows (18 products, 1,000 transactions), Jan–Jun 2026.

I validated the sales lines of a fictional home-improvement retailer in Bogotá, then measured revenue, discounts, segment shares, product penetration, and product pairs.

**Key activities:**
- Validated duplicates, nulls, orphan products, value ranges, and prices.
- Calculated gross revenue, discounts, and net revenue by category.
- Measured each segment's share of its category with window aggregates.
- Ranked products within each segment.
- Calculated product penetration and the most frequent product pairs.

**Key findings:**
- Paint led net revenue (**$46.0K**) but accounted for **53%** of all discounts, compared with **39.6%** of gross revenue.
- Wall Paint generated **83%** of Paint's net revenue and Power Tools **76%** of Tools', while Electrical was almost evenly split.
- The six segment-leading products generated **60%** of net revenue, led by Interior Paint (**$23.2K**).
- Interior Paint and LED Bulb 4-Pack each appeared in **29.4%** of transactions, although LED bulbs earned less than half the net revenue.
- Interior Paint and Paint Roller Set were the most frequent pair (**162 transactions**): **55%** of Interior Paint purchases included a roller set.

**Key takeaway:** Revenue shows what sells, penetration shows what reaches customers, and pairs show what to place together. Shelf decisions need all three.

📂 **[Explore Week 7 — Obra Viva — Merchandising Analysis](./week-07-obra-viva-merchandising-analysis/)**

---

## 🛠️ Tools & Techniques

**Database and development environment**
- Microsoft SQL Server
- SQL Server Management Studio (SSMS)
- Python and pandas
- Socrata API for public data extraction
- Git and GitHub

**SQL techniques practiced**
- Data profiling and quality validation
- `SELECT`, `WHERE`, `ORDER BY`, and `TOP`
- `CASE WHEN` and conditional aggregation
- `GROUP BY`, `HAVING`, `SUM`, `AVG`, and `COUNT`
- `COUNT(DISTINCT)` and duplicate identification
- Common Table Expressions (CTEs)
- Data type conversion using `TRY_CAST` and `TRY_CONVERT`
- NULL and blank-value handling
- Date calculations using `DATEDIFF` and `DATEADD`
- Window functions: `ROW_NUMBER()` and `LAG()`
- Median calculation using `PERCENTILE_CONT`
- Subqueries and `CROSS APPLY`
- Iterative processing using `WHILE` loops
- Subtotals with `GROUP BY ROLLUP` and `GROUPING()`
- Pre-aggregating to one row per unit to avoid join fan-out
- Ranking within groups using `RANK() OVER (PARTITION BY)`
- Moving averages with `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW`
- Running totals and shares with `SUM() OVER ()`
- Deterministic synthetic data generation in T-SQL
- Parsing mixed date formats with `CONVERT` style codes
- Text-to-number cleaning with `REPLACE` + `CAST`
- Case-sensitive checks with `COLLATE`
- Deduplication with verification (distinct IDs = distinct full rows)
- Unpivoting metrics with `CROSS APPLY (VALUES …)`
- Funnel flags per visit with `MAX(CASE …)`
- Indirect attribution of purchases through cart events
- Date-range joins with `CAST(… AS DATE) BETWEEN`
- Reshaping a summary row into stages with `UNION ALL`
- Shares within a group with `SUM() OVER (PARTITION BY)`
- Product penetration with `COUNT(DISTINCT)` and a `CROSS JOIN` total
- Product pairs with a self-join (`a.id < b.id`)
- Percentage calculations and analytical metrics
- Percentage points vs percent change

Additional SQL techniques and tools will be introduced as the challenge progresses.

## 📈 My Analytical Workflow

Each case study follows a consistent process:

1. **Understand** — Define the business scenario and analytical questions.
2. **Profile** — Inspect the dataset, identify missing values, and validate data types.
3. **Analyze** — Write SQL queries to calculate relevant metrics and investigate business questions.
4. **Validate** — Check assumptions, conversion failures, duplicates, and analytical limitations.
5. **Interpret** — Translate query results into evidence-based business findings.
6. **Document** — Publish SQL scripts, methodology, findings, and limitations in a case-study README.

## 📁 Repository Structure

```text
8-week-sql-challenge/
│
├── README.md
│
├── week-01-customer-analytics/
│   ├── README.md
│   └── SQL scripts
│
├── week-02-service-request-operations/
│   ├── README.md
│   └── SQL scripts
│
├── week-03-subscription-analytics/
│   ├── README.md
│   ├── data/
│   │   ├── README
│   │   ├── customers.csv
│   │   ├── plans.csv
│   │   ├── subscription_events.csv
│   │   └── subscriptions.csv
│   ├── python/
│   │   └── generate_data.py
│   └── sql/
│       ├── README
│       ├── 00_database_setup.sql
│       ├── 01_data_validation.sql
│       ├── 02_customer_acquisition.sql
│       ├── 03_subscription_conversion_and_churn.sql
│       ├── 04_plan_analysis_and_transitions.sql
│       ├── 05_customer_lifecycle_and_retention.sql
│       ├── 06_payments_generation.sql
│       └── 07_revenue_analysis.sql
│
├── week-04-equipment-rental-growth/
│   ├── README.md
│   └── sql/
│       ├── 00_database_setup.sql
│       ├── 01_data_validation.sql
│       └── 02_business_analysis.sql
│
├── week-05-ruta-fresca-delivery-threshold/
│   ├── README.md
│   └── sql/
│       ├── 00_database_setup.sql
│       ├── 01_data_cleaning.sql
│       └── 02_business_analysis.sql
│
├── week-06-cumbre-coffee-digital-funnel/
│   ├── README.md
│   └── sql/
│       ├── 00_database_setup.sql
│       ├── 01_data_validation.sql
│       └── 02_business_analysis.sql
│
├── week-07-obra-viva-merchandising-analysis/
│   ├── README.md
│   └── sql/
│       ├── 00_database_setup.sql
│       ├── 01_data_validation.sql
│       └── 02_business_analysis.sql
│
└── week-08/
```

Future week folders will be added as their case studies are completed.

## 👩‍💻 About This Project

This is an original, self-directed SQL portfolio challenge created to strengthen my practical data analytics skills.

The case studies use business-oriented questions and publicly available datasets wherever appropriate. Synthetic data is also used when a business scenario requires a controlled dataset to explore specific analytical concepts.

Each project is developed independently, with an emphasis on analytical reasoning, data validation, and communicating findings.

The challenge is inspired by the broader practice of SQL case-study challenges, while its scenarios, queries, and analytical work are developed independently.

---

**Thanks for visiting!** Explore the completed case studies and follow the repository as the challenge progresses.
