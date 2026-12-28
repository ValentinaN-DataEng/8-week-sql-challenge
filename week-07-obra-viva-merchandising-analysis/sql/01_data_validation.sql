/* ============================================================================
   8-Week SQL Challenge | Week 7 - Obra Viva: Merchandising Analysis
   Script  : 01_data_validation.sql
   Purpose : Data quality checks on sales before the analysis: duplicate
             products within a transaction, nulls, orphan products, invalid
             values, and prices different from the list price.
   Database: ObraViva
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE ObraViva;
GO

--1. Same product twice in one transaction
SELECT
	transaction_id,
    product_id,
	COUNT (*) AS count_num
FROM dbo.sales
GROUP BY transaction_id, product_id
HAVING COUNT (*)  > 1;


--2. Nulls in any of the 6 nullable sales columns
SELECT
	COUNT (*) AS null_count
FROM dbo.sales
WHERE transaction_id IS NULL 
	OR sale_date IS NULL
	OR product_id  IS NULL
	OR quantity IS NULL
	OR unit_price IS NULL
	OR discount_pct IS NULL;


--3. Orphans: product_id not in products
SELECT
	COUNT (*) AS product_id_not_p
FROM dbo.sales s
LEFT JOIN dbo.products p
	ON s.product_id = p.product_id
WHERE p.product_id IS NULL;


--4. Invalid values: quantity or price ≤ 0, discount outside 0–100
SELECT
	COUNT (*) AS count_invalid_v
FROM dbo.sales
WHERE quantity <= 0 OR unit_price <= 0 OR discount_pct < 0 OR discount_pct > 100;


--5. unit_price different from list_price
SELECT
	COUNT (*) AS count_diff_unit_price
FROM dbo.sales s
INNER JOIN dbo.products p
	ON s.product_id = p.product_id
	AND s.unit_price <> p.list_price;
