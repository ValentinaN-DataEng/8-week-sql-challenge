/* ============================================================================
   8-Week SQL Challenge | Week 4 - Andes Equipment Rental
   Script  : 02_business_analysis.sql
   Purpose : Answer 5 business questions on growth and fleet allocation:
             revenue baseline, fleet utilization, branch productivity by
             category, monthly revenue trend, and year-over-year growth.
   Database: AndesRental
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE AndesRental;
GO

-- ============================================================================
--Q1. What are the revenue, rental count, and rental days by branch and category?
-- Approach: join each rental to its unit, branch and category, then aggregate with
-- GROUP BY ROLLUP to get category rows, branch subtotals and a grand total.
-- GROUPING() labels the subtotal rows ('All branches' / 'All categories').
-- ============================================================================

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


-- ============================================================================
--Q2. What is each branch’s fleet utilization?
-- Approach: aggregate to one row per unit (available days and rented days) before
-- joining, to avoid double counting. Rented days are capped at 2025-12-31, and
-- units with no rentals count as 0 rented days.
-- ============================================================================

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


-- ============================================================================
--Q3. For each equipment category, which branches earn the most revenue per available day?
-- Approach: pre-aggregate revenue to one row per unit to avoid join fan-out, divide
-- by available days per category and branch, then RANK() branches within each category.
-- ============================================================================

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


-- ============================================================================
--Q4. How did monthly revenue change month over month, and what is the 3-month moving average?
-- Approach: sum revenue by the month of start_date, use LAG() for month-over-month
-- growth, and AVG() OVER (ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) for the
-- 3-month moving average (Jan and Feb 2024 cover only 1-2 months).
-- ============================================================================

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


-- ============================================================================
--Q5. How much did each branch grow from 2024 to 2025, and what share of 2025 revenue does each branch add to the cumulative total?
-- Approach: split revenue into 2024 and 2025 per unit with conditional aggregation,
-- roll it up to branch, then a running SUM() OVER (ORDER BY revenue_2025 DESC)
-- gives each branch's cumulative 2025 revenue and its share of the total.
-- ============================================================================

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