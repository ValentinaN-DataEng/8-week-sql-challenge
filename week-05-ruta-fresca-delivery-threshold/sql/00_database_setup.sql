/* ============================================================================
   8-Week SQL Challenge | Week 5 - Ruta Fresca: Free-Delivery Threshold Impact
   Script  : 00_database_setup.sql
   Purpose : Create RutaFrescaDB (zones, customers, raw_orders) and load
             deterministic synthetic raw data with known data-quality
             issues (same result on every run).
   Change  : 2025-06-02 (flat COP 6,000 fee -> free delivery >= COP 80,000)
   Period  : 2025-03-10 to 2025-08-24 (12 weeks before / 12 weeks after)
   Author  : Valentina Niño
   Database: RutaFrescaDB
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

IF DB_ID('RutaFrescaDB') IS NULL
    CREATE DATABASE RutaFrescaDB;
GO

USE RutaFrescaDB;
GO

DROP TABLE IF EXISTS dbo.raw_orders;
DROP TABLE IF EXISTS dbo.customers;
DROP TABLE IF EXISTS dbo.zones;
GO

/* ---------- 1. zones (clean lookup) ---------- */
CREATE TABLE dbo.zones (
    zone_id   INT         NOT NULL PRIMARY KEY,
    zone_name VARCHAR(30) NOT NULL
);

INSERT INTO dbo.zones (zone_id, zone_name) VALUES
(1, 'Chapinero'), (2, 'Usaquen'), (3, 'Suba'), (4, 'Kennedy'), (5, 'Engativa');
GO

/* ---------- 2. customers (clean) ---------- */
CREATE TABLE dbo.customers (
    customer_id INT  NOT NULL PRIMARY KEY,
    signup_date DATE NOT NULL
);

-- grain: 1 row per customer_id (1 to 800)
WITH nums AS (
    SELECT TOP (800) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS c
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.customers (customer_id, signup_date)
SELECT c,
       CASE WHEN c <= 600
            THEN DATEADD(DAY, -((c * 53) % 400) - 1, CAST('2025-03-10' AS DATE))   -- existing base
            ELSE DATEADD(DAY, ((c - 600) * 41) % 140, CAST('2025-03-10' AS DATE))  -- signed up in period
       END
FROM nums;
GO

/* ---------- 3. raw_orders (messy: everything as text) ---------- */
CREATE TABLE dbo.raw_orders (
    order_id     INT          NOT NULL,   -- no PK on purpose: duplicates exist
    order_date   VARCHAR(10)  NULL,       -- mixed formats
    customer_id  VARCHAR(10)  NULL,       -- includes 'TEST'
    zone         VARCHAR(30)  NULL,       -- casing / spaces / spelling variants
    channel      VARCHAR(10)  NULL,       -- some NULLs
    order_value  VARCHAR(20)  NULL,       -- text, some '$85,300', some invalid
    delivery_fee INT          NULL,
    status       VARCHAR(15)  NULL
);
GO

/* 3a. Clean base orders: 30-34/day before, 32-38/day after */
-- grain: 1 row per day offset (0 to 167 = 24 weeks)
WITH days AS (
    SELECT TOP (168) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS d
    FROM sys.all_objects
),
-- grain: 1 row per order slot within a day (0 to 39)
slots AS (
    SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS s
    FROM sys.all_objects
),
-- grain: 1 row per day per used order slot
grid AS (
    SELECT d.d, s.s
    FROM days d
    CROSS JOIN slots s
    WHERE s.s < CASE WHEN d.d < 84 THEN 30 + d.d % 5 ELSE 32 + d.d % 7 END
),
-- grain: 1 row per base order (n) with its order date
base AS (
    SELECT ROW_NUMBER() OVER (ORDER BY d, s) AS n,
           DATEADD(DAY, d, CAST('2025-03-10' AS DATE)) AS od
    FROM grid
),
-- grain: 1 row per base order, with zone, before/after flag and customer
calc AS (
    SELECT b.n, b.od,
           z.zone_id,
           CASE WHEN b.od >= '2025-06-02' THEN 1 ELSE 0 END AS is_after,
           c1.cust
    FROM base b
    CROSS APPLY (SELECT CASE (b.n * 3) % 7
                          WHEN 0 THEN 1 WHEN 1 THEN 1 WHEN 2 THEN 2
                          WHEN 3 THEN 3 WHEN 4 THEN 3 WHEN 5 THEN 4 ELSE 5 END AS zone_id) z
    CROSS APPLY (SELECT (b.n * 37) % 800 + 1 AS c0) c0
    CROSS APPLY (SELECT CASE WHEN c0.c0 > 600
                              AND b.od < DATEADD(DAY, ((c0.c0 - 600) * 41) % 140, CAST('2025-03-10' AS DATE))
                             THEN (b.n * 37) % 600 + 1
                             ELSE c0.c0 END AS cust) c1
),
-- grain: 1 row per base order, with its base order value
val AS (
    SELECT c.*,
           v1.v_base
    FROM calc c
    CROSS APPLY (SELECT CASE WHEN c.zone_id >= 4 THEN 30000 + (c.n * 7919) % 55000
                             ELSE 35000 + (c.n * 7919) % 60000 END
                        + 5000 * c.is_after AS v_base) v1
),
-- grain: 1 row per base order, with the final value rounded to COP 100
val2 AS (
    SELECT v.*,
           p.v_pad - p.v_pad % 100 AS v
    FROM val v
    CROSS APPLY (SELECT CASE WHEN v.is_after = 1
                              AND v.v_base BETWEEN 65000 AND 79999
                              AND ( (v.zone_id <= 2 AND v.n % 3 <> 0)
                                 OR (v.zone_id = 3  AND v.n % 2 = 0)
                                 OR (v.zone_id >= 4 AND v.n % 4 = 0) )
                             THEN 80000 + (v.n * 31) % 9000
                             ELSE v.v_base END AS v_pad) p
)
INSERT INTO dbo.raw_orders
    (order_id, order_date, customer_id, zone, channel, order_value, delivery_fee, status)
SELECT
    10000 + x.n,
    -- Issue: mixed date formats
    CASE WHEN x.n % 10 = 3 THEN CONVERT(VARCHAR(10), x.od, 103)   -- dd/mm/yyyy
         WHEN x.n % 10 = 7 THEN CONVERT(VARCHAR(10), x.od, 112)   -- yyyymmdd
         ELSE CONVERT(VARCHAR(10), x.od, 23) END,                 -- yyyy-mm-dd
    CAST(x.cust AS VARCHAR(10)),
    -- Issue: zone casing / spaces / spelling
    CASE WHEN x.n % 20 = 1  THEN LOWER(zn.zone_name)
         WHEN x.n % 20 = 11 THEN '  ' + zn.zone_name + ' '
         WHEN x.n % 50 = 5  THEN CASE x.zone_id WHEN 1 THEN 'Chapinerro' WHEN 2 THEN 'Usaken'
                                                WHEN 3 THEN 'Zuba' WHEN 4 THEN 'Kenedy'
                                                ELSE 'Engatiba' END
         ELSE zn.zone_name END,
    -- Issue: NULL channel
    CASE WHEN x.n % 97 = 0 THEN NULL
         WHEN (x.n * 7) % 11 < 6 THEN 'App'
         WHEN (x.n * 7) % 11 < 9 THEN 'Web'
         ELSE 'Phone' END,
    -- Issues: invalid values, currency-formatted text
    CASE WHEN x.n % 150 = 77 AND (x.n / 150) % 2 = 0 THEN '0'
         WHEN x.n % 150 = 77 THEN '-' + CAST(x.v AS VARCHAR(20))
         WHEN x.n % 15 = 4 THEN '$' + REPLACE(CONVERT(VARCHAR(20), CAST(x.v AS MONEY), 1), '.00', '')
         ELSE CAST(x.v AS VARCHAR(20)) END,
    CASE WHEN x.is_after = 1 AND x.v >= 80000 THEN 0 ELSE 6000 END,
    CASE WHEN x.n % 23 = 0 THEN 'Cancelled' ELSE 'Delivered' END
FROM val2 x
JOIN dbo.zones zn ON zn.zone_id = x.zone_id;
GO

/* 3b. Issue: exact duplicate rows (113) */
INSERT INTO dbo.raw_orders
SELECT *
FROM dbo.raw_orders
WHERE (order_id - 10000) % 50 = 20;
GO

/* 3c. Issue: test orders (15) */
-- grain: 1 row per test order (1 to 15)
WITH k AS (
    SELECT TOP (15) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS k
    FROM sys.all_objects
)
INSERT INTO dbo.raw_orders
    (order_id, order_date, customer_id, zone, channel, order_value, delivery_fee, status)
SELECT 99000 + k,
       CONVERT(VARCHAR(10), DATEADD(DAY, (k * 11) % 168, CAST('2025-03-10' AS DATE)), 23),
       'TEST', 'Chapinero', 'App', '1000', 0, 'Delivered'
FROM k;
GO

/* =====================================================================
   CHECKS - expected values in comments
   ===================================================================== */

-- Row counts: zones 5 | customers 800 | raw_orders 5,754
SELECT 'zones' AS table_name, COUNT(*) AS row_count FROM dbo.zones
UNION ALL SELECT 'customers',  COUNT(*) FROM dbo.customers
UNION ALL SELECT 'raw_orders', COUNT(*) FROM dbo.raw_orders;

-- Data issue counts in raw_orders (as loaded)
SELECT 'duplicate rows (extra copies)' AS issue,
       COUNT(*) - COUNT(DISTINCT order_id) AS rows_affected                           -- 113
FROM dbo.raw_orders
UNION ALL SELECT 'test orders',          COUNT(*) FROM dbo.raw_orders WHERE customer_id = 'TEST'              -- 15
UNION ALL SELECT 'date dd/mm/yyyy',      COUNT(*) FROM dbo.raw_orders WHERE order_date LIKE '__/__/____'     -- 563
UNION ALL SELECT 'date yyyymmdd',        COUNT(*) FROM dbo.raw_orders WHERE LEN(order_date) = 8              -- 562
UNION ALL SELECT 'zone lowercase',       COUNT(*) FROM dbo.raw_orders
          WHERE zone COLLATE Latin1_General_CS_AS = LOWER(zone)                                              -- 282
UNION ALL SELECT 'zone extra spaces',    COUNT(*) FROM dbo.raw_orders WHERE zone <> LTRIM(RTRIM(zone))        -- 281
UNION ALL SELECT 'zone misspelled',      COUNT(*) FROM dbo.raw_orders
          WHERE LTRIM(RTRIM(zone)) NOT IN (SELECT zone_name FROM dbo.zones)                                  -- 113
UNION ALL SELECT 'channel NULL',         COUNT(*) FROM dbo.raw_orders WHERE channel IS NULL                   -- 59
UNION ALL SELECT 'value as $#,###',      COUNT(*) FROM dbo.raw_orders WHERE order_value LIKE '$%'             -- 375
UNION ALL SELECT 'value zero/negative',  COUNT(*) FROM dbo.raw_orders
          WHERE TRY_CAST(order_value AS INT) <= 0;                                                           -- 37