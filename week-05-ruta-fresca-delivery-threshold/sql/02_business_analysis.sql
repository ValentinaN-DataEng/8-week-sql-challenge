/* ============================================================================
   8-Week SQL Challenge | Week 5 - Ruta Fresca: Free-Delivery Threshold Impact
   Script  : 02_business_analysis.sql
   Purpose : Answer 5 business questions on the 2025-06-02 change from a
             flat COP 6,000 delivery fee to free delivery on orders
             >= COP 80,000: zone/channel baseline, weekly KPIs per zone,
             weekly AOV trend, before vs after impact, and impact by zone.
             All queries use delivered orders from dbo.clean_orders.
   Author  : Valentina Niño
   Database: RutaFrescaDB
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE RutaFrescaDB;
GO

-- ============================================================================
--Q1. Baseline:performance by zone and by channel
-- Approach: delivered orders aggregated by zone, then by channel; pct_orders uses
-- SUM(COUNT(*)) OVER () as the grand total.
-- ============================================================================

-- grain: 1 row per zone
SELECT
	zone_name,
	COUNT (*) AS orders,
	SUM (order_value)AS sales,
	SUM (delivery_fee) AS fee_revenue,
	CAST (SUM (order_value)*1.0 / COUNT (*) AS DECIMAL (10,0)) AS aov,
	CAST (COUNT (*) *100.0/ SUM (COUNT (*)) OVER () AS DECIMAL (5,1)) AS pct_orders
FROM dbo.clean_orders
WHERE status = 'Delivered'
GROUP BY zone_name
ORDER BY sales DESC;

-- grain: 1 row per channel
SELECT
	channel,
	COUNT (*) AS orders,
	SUM (order_value)AS sales,
	SUM (delivery_fee) AS fee_revenue,
	CAST (SUM (order_value)*1.0 / COUNT (*) AS DECIMAL (10,0)) AS aov,
	CAST (COUNT (*) *100.0/ SUM (COUNT (*)) OVER () AS DECIMAL (5,1)) AS pct_orders
FROM dbo.clean_orders
WHERE status = 'Delivered'
GROUP BY channel
ORDER BY sales DESC;


-- ============================================================================
--Q2. Weekly KPIs per zone
-- Approach: number weeks from 2025-03-10 (week 13 = first week of the policy), flag
-- orders >= COP 80,000, then aggregate by zone and week.
-- ============================================================================

-- grain: 1 row per delivered order, with zone and week_num
;WITH week_calculation AS (
SELECT
	zone_name,
	DATEDIFF(DAY, '2025-03-10', order_date) / 7 + 1 AS week_num,
	order_value
FROM dbo.clean_orders
WHERE status = 'Delivered'
),

-- grain: 1 row per delivered order, with week_start and the >= COP 80k flag
order_flags AS (
SELECT
	zone_name,
	week_num,
	CAST (DATEADD(WEEK,week_num -1, '2025-03-10') AS DATE) AS week_start,
	order_value,
	CASE WHEN order_value>=80000 THEN 1 ELSE 0 END AS flag
FROM week_calculation
)

-- grain: 1 row per zone per week
SELECT
	zone_name,
	week_num,
	week_start,
	COUNT(*) AS orders,
	CAST (SUM (order_value)*1.0 / COUNT (*) AS DECIMAL (10,0)) AS aov,
	CAST (SUM (flag)*100.0/ COUNT (*) AS DECIMAL (5,1)) pct_over_threshold
FROM order_flags
GROUP BY zone_name,week_num,week_start
ORDER BY zone_name,week_num;


-- ============================================================================
--Q3. Weekly AOV trend: week-over-week change and 4-week moving average
-- Approach: weekly AOV for all zones, LAG() for week-over-week change, and
-- AVG() OVER (ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) for the moving
-- average (weeks 1-3 cover fewer than 4 weeks).
-- ============================================================================

-- grain: 1 row per delivered order, with week_num
;WITH week_calculation AS (
SELECT
	DATEDIFF(DAY, '2025-03-10', order_date) / 7 + 1 AS week_num,
	order_value
FROM dbo.clean_orders
WHERE status = 'Delivered'
),

-- grain: 1 row per week
orders_calculation AS (
SELECT
	week_num,
	CAST (DATEADD(WEEK,week_num -1, '2025-03-10') AS DATE) AS week_start,
	COUNT(*) AS orders,
	CAST (SUM (order_value)*1.0 / COUNT (*) AS DECIMAL (10,0)) AS aov
FROM week_calculation
GROUP BY week_num
),

-- grain: 1 row per week, with previous week's AOV
week_change AS (
SELECT
	week_num,
	week_start,
	orders,
	aov,
	LAG (aov) OVER (ORDER BY week_num ASC) AS aov_prev_week,
	CAST ((aov - LAG (aov) OVER (ORDER BY week_num ASC) ) *100.0/ LAG (aov) OVER (ORDER BY week_num ASC) AS DECIMAL (10,1)) AS wow_change_pct
FROM orders_calculation
)

-- grain: 1 row per week
SELECT
	week_num,
	week_start,
	orders,
	aov,
	aov_prev_week,
	wow_change_pct,
	CAST (AVG(aov) OVER (ORDER BY week_num ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS DECIMAL (10,0)) AS aov_4wk_ma
FROM week_change
ORDER BY week_num;


-- ============================================================================
--Q4. Before vs after: 12 weeks vs 12 weeks
-- Approach: weekly totals split into Before (weeks 1-12) and After (weeks 13-24),
-- pivoted to one row with conditional aggregation, then unpivoted into a
-- metrics table with CROSS APPLY (VALUES ...). The % orders row shows
-- the change in percentage points; the other rows show % change.
-- ============================================================================

-- grain: 1 row per delivered order, with week_num and the >= COP 80k flag
;WITH week_calculation AS (
SELECT
	DATEDIFF(DAY, '2025-03-10', order_date) / 7 + 1 AS week_num,
	order_value,
	delivery_fee,
	CASE WHEN order_value >=80000 THEN 1 ELSE 0 END AS flag_over_80k
FROM dbo.clean_orders
WHERE status = 'Delivered'
),

-- grain: 1 row per week
orders_calculation AS (
SELECT
	week_num,
	CASE WHEN week_num <= 12 THEN 'Before' ELSE 'After' END AS flag_week,
	COUNT(*) AS orders,
	SUM (order_value) AS sales,
	SUM (flag_over_80k) totals_over_80k,
	SUM (delivery_fee) AS fee_revenue,
	SUM (order_value + delivery_fee) AS total_revenue
FROM week_calculation
GROUP BY week_num
),

-- grain: 1 row per period (Before / After)
metric_weeks AS (
SELECT
	flag_week,
	SUM (orders) AS orders,
	CAST (SUM (sales)*1.0 / SUM (orders) AS DECIMAL (10,0)) AS aov,
	CAST (SUM (totals_over_80k) *100.0 / SUM (orders) AS decimal (10,1)) AS pct_orders_over_80k,
	SUM (sales) AS sales,
	SUM (fee_revenue) AS fee_revenue,
	SUM (total_revenue) AS total_revenue
FROM orders_calculation
GROUP BY flag_week
),

-- grain: 1 row in total (Before and After side by side)
rename_columns AS (
SELECT
	MAX (CASE WHEN flag_week = 'Before' THEN orders ELSE 0 END) AS orders_before,
	MAX (CASE WHEN flag_week = 'After' THEN orders ELSE 0 END) AS orders_after,
	MAX (CASE WHEN flag_week = 'Before' THEN aov ELSE 0 END) AS aov_before,
	MAX (CASE WHEN flag_week = 'After' THEN aov ELSE 0 END) AS aov_after,
	MAX (CASE WHEN flag_week = 'Before' THEN pct_orders_over_80k ELSE 0 END) AS pct_orders_over_80k_before,
	MAX (CASE WHEN flag_week = 'After' THEN pct_orders_over_80k ELSE 0 END) AS pct_orders_over_80k_after,
	MAX (CASE WHEN flag_week = 'Before' THEN sales ELSE 0 END) AS sales_before,
	MAX (CASE WHEN flag_week = 'After' THEN sales ELSE 0 END) AS sales_after,
	MAX (CASE WHEN flag_week = 'Before' THEN fee_revenue ELSE 0 END) AS fee_revenue_before,
	MAX (CASE WHEN flag_week = 'After' THEN fee_revenue ELSE 0 END) AS fee_revenue_after,
	MAX (CASE WHEN flag_week = 'Before' THEN total_revenue ELSE 0 END) AS total_revenue_before,
	MAX (CASE WHEN flag_week = 'After' THEN total_revenue ELSE 0 END) AS total_revenue_after
FROM metric_weeks
)

-- grain: 1 row per metric
SELECT
    v.metric AS Metric,
    v.before_val AS Before,
    v.after_val AS After,
    CASE WHEN v.metric = '% orders >= COP 80k'
         THEN CAST(v.after_val - v.before_val AS DECIMAL(10,1))                        
         ELSE CAST((v.after_val - v.before_val) * 100.0 / v.before_val AS DECIMAL(10,1))
    END AS Change 
FROM rename_columns p
CROSS APPLY (
    VALUES
        ('Orders',              p.orders_before,    p.orders_after),
        ('AOV',                 p.aov_before,       p.aov_after),
        ('% orders >= COP 80k', p.pct_orders_over_80k_before,   p.pct_orders_over_80k_after),
        ('Sales',               p.sales_before,     p.sales_after),
        ('Fee revenue',         p.fee_revenue_before,       p.fee_revenue_after),
        ('Total revenue',       p.total_revenue_before, p.total_revenue_after)
) AS v(metric, before_val, after_val);


-- ============================================================================
--Q5. Impact by zone (cut 1: zone only)
-- Approach: the Q4 before/after split per zone, Before and After joined side by
-- side, then RANK() by % change in total revenue.
-- ============================================================================

-- grain: 1 row per delivered order, with zone, week_num and the >= COP 80k flag
;WITH week_calculation AS (
SELECT
	DATEDIFF(DAY, '2025-03-10', order_date) / 7 + 1 AS week_num,
	zone_name,
	order_value,
	delivery_fee,
	CASE WHEN order_value >=80000 THEN 1 ELSE 0 END AS flag_over_80k
FROM dbo.clean_orders
WHERE status = 'Delivered'
),

-- grain: 1 row per zone per week
orders_calculation AS (
SELECT
	week_num,
	zone_name,
	CASE WHEN week_num <= 12 THEN 'Before' ELSE 'After' END AS flag_week,
	COUNT(*) AS orders,
	SUM (order_value) AS sales,
	SUM (flag_over_80k) totals_over_80k,
	SUM (delivery_fee) AS fee_revenue,
	SUM (order_value + delivery_fee) AS total_revenue
FROM week_calculation
GROUP BY week_num,zone_name
),

-- grain: 1 row per zone per period (Before / After)
metrics_zone AS (
SELECT
	zone_name,
	flag_week,
	SUM (orders) AS orders,
	CAST (SUM (sales)*1.0 / SUM (orders) AS DECIMAL (10,0)) AS aov,
	SUM (totals_over_80k) AS totals_over_80,
	SUM (fee_revenue) AS fee_revenue,
	SUM (total_revenue) AS total_revenue
FROM orders_calculation
GROUP BY zone_name, flag_week
),

-- grain: 1 row per zone (Before)
metrics_before AS (
SELECT
	zone_name,
	orders AS orders_before,
	aov AS aov_before,
	totals_over_80 AS totals_over_80_before,
	fee_revenue AS fee_revenue_before,
	total_revenue AS total_revenue_before
FROM metrics_zone
WHERE flag_week = 'Before'
),

-- grain: 1 row per zone (After)
metrics_after AS (
SELECT
	zone_name,
	orders AS orders_after,
	aov AS aov_after,
	totals_over_80 AS totals_over_80_after,
	fee_revenue AS fee_revenue_after,
	total_revenue AS total_revenue_after
FROM metrics_zone
WHERE flag_week = 'After'
),

-- grain: 1 row per zone, Before and After side by side
metrics_join AS (
SELECT
	b.zone_name,
	b.orders_before,
	a.orders_after,
	b.aov_before,
	a.aov_after,
	CAST ((a.aov_after - b.aov_before)*100.0 /b.aov_before AS DECIMAL (10,1)) AS aov_chg_pct,
	CAST (b.totals_over_80_before*100.0 / b.orders_before AS DECIMAL (10,1)) AS pct_thr_before,
	CAST (a.totals_over_80_after*100.0 / a.orders_after AS DECIMAL (10,1)) AS pct_thr_after,
	a.fee_revenue_after - b.fee_revenue_before  AS fee_change,
	CAST ((a.total_revenue_after - b.total_revenue_before)*100.0 /b.total_revenue_before AS DECIMAL (10,1)) AS total_rev_chg_pct
FROM metrics_before b
JOIN metrics_after a
	ON b.zone_name = a.zone_name
)

-- grain: 1 row per zone, ranked by total revenue change
SELECT
	zone_name,
	orders_before,
	orders_after,
	aov_before,
	aov_after,
	aov_chg_pct,
	pct_thr_before,
	pct_thr_after,
	fee_change,
	total_rev_chg_pct,
	RANK () OVER (ORDER BY total_rev_chg_pct DESC)AS impact_rank
FROM metrics_join
ORDER BY impact_rank;