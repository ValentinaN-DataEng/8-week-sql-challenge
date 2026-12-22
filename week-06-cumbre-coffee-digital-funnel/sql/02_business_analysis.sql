/* ============================================================================
   8-Week SQL Challenge | Week 6 - Cumbre Coffee Co.: Digital Funnel & Campaign Analysis
   Script  : 02_business_analysis.sql
   Purpose : Answer 5 business questions: traffic and engagement, product
             conversion, funnel drop-off, first product viewed and time to
             purchase, and campaign performance.
   Database: CumbreCoffee
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE CumbreCoffee;
GO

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