/* ============================================================================
   8-Week SQL Challenge | Week 7 - Obra Viva: Merchandising Analysis
   Script  : 02_business_analysis.sql
   Purpose : Answer 5 business questions: revenue and discounts by
             category, segment share, leading products, product
             penetration, and product pairs.
   Database: ObraViva
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE ObraViva;
GO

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
