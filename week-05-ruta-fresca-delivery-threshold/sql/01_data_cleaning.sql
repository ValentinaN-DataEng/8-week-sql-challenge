/* ============================================================================
   8-Week SQL Challenge | Week 5 - Ruta Fresca: Free-Delivery Threshold Impact
   Script  : 01_data_cleaning.sql
   Purpose : Build dbo.clean_orders (1 row per order_id) from dbo.raw_orders:
             drop test orders and exact duplicates, parse mixed date
             formats, standardize zone names against dbo.zones, fill NULL
             channels, convert text values to INT, drop zero/negative
             values, and flag each order as Before/After 2025-06-02.
   Result  : 5,754 raw rows -> 5,589 clean rows
   Author  : Valentina Niño
   Database: RutaFrescaDB
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE RutaFrescaDB;
GO

DROP TABLE IF EXISTS dbo.clean_orders;

-- grain: 1 row per distinct raw row (test orders excluded, exact duplicates removed)
WITH dedup AS (                
    SELECT DISTINCT
           order_id, order_date, customer_id, zone, channel,
           order_value, delivery_fee, status
    FROM dbo.raw_orders
    WHERE customer_id <> 'TEST'

),
-- grain: 1 row per order, with typed date and value, fixed zone name and filled channel
typed AS (                      
    SELECT order_id,
           -- dates: explicit style per pattern (103 = dd/mm/yyyy, 112 = yyyymmdd, 23 = yyyy-mm-dd)
           CASE WHEN order_date LIKE '__/__/____' THEN CONVERT(DATE, order_date, 103)
                WHEN LEN(order_date) = 8           THEN CONVERT(DATE, order_date, 112)
                ELSE                                    CONVERT(DATE, order_date, 23)
           END AS order_date,
           CAST(customer_id AS INT) AS customer_id,
           -- zones: trim spaces, ignore case, map misspellings to the official name
           CASE LOWER(LTRIM(RTRIM(zone)))
                WHEN 'chapinerro' THEN 'Chapinero'
                WHEN 'usaken'     THEN 'Usaquen'
                WHEN 'zuba'       THEN 'Suba'
                WHEN 'kenedy'     THEN 'Kennedy'
                WHEN 'engatiba'   THEN 'Engativa'
                ELSE LTRIM(RTRIM(zone))
           END AS zone_fixed,
           COALESCE(channel, 'Unknown') AS channel,
           -- values: strip '$' and ',' from text like '$85,300', then cast to INT
           CAST(REPLACE(REPLACE(order_value, '$', ''), ',', '') AS INT) AS order_value,
           delivery_fee,
           status
    FROM dedup
)
-- grain: 1 row per order_id; the join to dbo.zones keeps only official zones, and order_value > 0 drops invalid values
SELECT t.order_id,
       t.order_date,
       t.customer_id,
       z.zone_id,
       z.zone_name,
       t.channel,
       t.order_value,
       t.delivery_fee,
       t.status,
       CASE WHEN t.order_date < '2025-06-02' THEN 'Before' ELSE 'After' END AS period
INTO dbo.clean_orders
FROM typed t
JOIN dbo.zones z
  ON z.zone_name = t.zone_fixed 
WHERE t.order_value > 0;        