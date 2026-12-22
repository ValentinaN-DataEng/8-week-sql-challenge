/* ============================================================================
   8-Week SQL Challenge | Week 6 - Cumbre Coffee Co.: Digital Funnel & Campaign Analysis
   Script  : 01_data_validation.sql
   Purpose : Data quality checks on visits and events before the analysis:
             duplicate keys, product_id consistency, date ranges, orphan
             events, missing or out-of-order checkouts, and visit_start.
   Database: CumbreCoffee
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE CumbreCoffee;
GO

--Overview: events by type
SELECT
	event_type,
	COUNT (*) AS count
FROM dbo.events
GROUP BY event_type;


--Check No. 1: Duplicate keys in visits.visit_id and events.event_id
SELECT
	visit_id,
	COUNT (*) AS totals
FROM dbo.visits
GROUP BY visit_id
HAVING COUNT (*) > 1;

SELECT
	event_id,
	COUNT (*) AS totals
FROM dbo.events
GROUP BY event_id
HAVING COUNT (*) > 1;


--Check No. 2: product_id filled in correctly
SELECT 
	SUM(CASE WHEN (event_type IN ('product_view','add_to_cart') AND product_id IS NULL) 
		OR (event_type IN ('page_view','checkout','purchase') AND product_id IS NOT NULL)
	THEN 1 ELSE 0	
	END) AS incorrect
FROM dbo.events;


--Check No. 3: Date ranges
SELECT
	MIN (v.visit_start) AS visit_start_min,
	MAX (v.visit_start) AS visit_start_max,
	MIN (e.event_time) AS event_time_min,
	MAX (e.event_time) AS event_time_max
FROM dbo.events e
FULL JOIN dbo.visits v
	ON e.visit_id = v.visit_id


--Check No. 4: Orphan events
SELECT
	e.visit_id,
	e.event_type
FROM dbo.events e
LEFT JOIN dbo.visits v
	ON v.visit_id = e.visit_id
WHERE v.visit_id IS NULL


--Check No. 5: Purchase with no checkout
-- grain: 1 row per purchase + checkout pair in the same visit
;WITH purchase_and_checkout AS (
SELECT
	e.visit_id AS visit_id_e,
	e.event_type AS event_type_e,
	f.event_type AS event_type_f
FROM dbo.events e
JOIN dbo.events f
	ON e.visit_id = f.visit_id
	AND e.event_type = 'purchase'
	AND f.event_type = 'checkout'
)

SELECT
	e.visit_id,
	e.event_type
FROM purchase_and_checkout p
RIGHT JOIN dbo.events e
	ON e.visit_id = p.visit_id_e
WHERE p.visit_id_e IS NULL AND e.event_type = 'purchase';


--Check No. 6: Purchase before checkout
SELECT
	p.visit_id
FROM dbo.events p
JOIN dbo.events k
	ON p.visit_id = k.visit_id
	AND p.event_type = 'purchase'
	AND k.event_type = 'checkout'
	AND p.event_time < k.event_time


--Check No. 7: visit_start = first event time
-- grain: 1 row per visit_id in events
;WITH event_time_min AS (
SELECT
	visit_id,
	MIN (event_time) AS event_time_min_visit
FROM dbo.events
GROUP BY visit_id
)

SELECT
	v.visit_id,
	v.visit_start,
	e.event_time_min_visit
FROM event_time_min e
JOIN dbo.visits v
	ON e.visit_id = v.visit_id
WHERE e.event_time_min_visit <> v.visit_start;