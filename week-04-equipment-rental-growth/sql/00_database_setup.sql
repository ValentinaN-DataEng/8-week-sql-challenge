/* ============================================================================
   8-Week SQL Challenge | Week 4 — Andes Equipment Rental
   Script : 00_database_setup.sql
   Purpose: Create the AndesRental database, its 3 tables, and load
            deterministic synthetic data (same result on every run).
   Period : Rentals start 2024-01-01 to 2025-12-31 (some end in Jan 2026)
   Database: AndesRental
   Engine : SQL Server (T-SQL)
   ============================================================================ */

-- Drop and recreate the database so every run starts from a clean state.
USE master;
GO

IF DB_ID('AndesRental') IS NOT NULL
BEGIN
    ALTER DATABASE AndesRental SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AndesRental;
END;
GO

CREATE DATABASE AndesRental;
GO

USE AndesRental;
GO

/* ----------------------------------------------------------------------------
   1. Tables
      Primary and foreign keys enforce branches -> equipment -> rentals.
   ---------------------------------------------------------------------------- */
CREATE TABLE dbo.branches (
    branch_id    INT           NOT NULL PRIMARY KEY,
    branch_name  NVARCHAR(50)  NOT NULL,
    city         NVARCHAR(50)  NOT NULL,
    opened_date  DATE          NOT NULL
);

CREATE TABLE dbo.equipment (
    equipment_id   INT            NOT NULL PRIMARY KEY,
    branch_id      INT            NOT NULL REFERENCES dbo.branches (branch_id),
    category       VARCHAR(30)    NOT NULL,
    daily_rate     DECIMAL(10, 2) NOT NULL,   -- USD per day
    acquired_date  DATE           NOT NULL
);

CREATE TABLE dbo.rentals (
    rental_id         INT            NOT NULL PRIMARY KEY,
    equipment_id      INT            NOT NULL REFERENCES dbo.equipment (equipment_id),
    customer_segment  VARCHAR(30)    NOT NULL,
    start_date        DATE           NOT NULL,
    end_date          DATE           NOT NULL,   -- inclusive
    revenue           DECIMAL(12, 2) NOT NULL    -- USD, after segment discount
);
GO

/* ----------------------------------------------------------------------------
   2. Branches (6 rows)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.branches (branch_id, branch_name, city, opened_date)
VALUES
    (1, N'Andes Bogotá',       N'Bogotá',       '2019-03-01'),
    (2, N'Andes Medellín',     N'Medellín',     '2020-06-01'),
    (3, N'Andes Cali',         N'Cali',         '2021-02-01'),
    (4, N'Andes Barranquilla', N'Barranquilla', '2022-05-01'),
    (5, N'Andes Bucaramanga',  N'Bucaramanga',  '2023-01-15'),
    (6, N'Andes Cartagena',    N'Cartagena',    '2024-07-01');
GO

/* ----------------------------------------------------------------------------
   3. Generator parameters (temp tables, not part of the model)
      gap_factor < 1 = busier branch (shorter idle time between rentals)
      All values are fixed (no RAND/NEWID), so the data is identical on every run.
   ---------------------------------------------------------------------------- */
DROP TABLE IF EXISTS #params;
DROP TABLE IF EXISTS #cat;

CREATE TABLE #params (branch_id INT, fleet_size INT, gap_factor DECIMAL(4, 2), first_id INT);
INSERT INTO #params VALUES
    (1, 30, 0.50,   1),
    (2, 25, 1.00,  31),
    (3, 20, 1.15,  56),
    (4, 18, 1.05,  76),
    (5, 15, 1.90,  94),
    (6, 12, 0.30, 109);

CREATE TABLE #cat (cat_id INT, category VARCHAR(30), daily_rate DECIMAL(10, 2), min_days INT, max_days INT);
INSERT INTO #cat VALUES
    (0, 'Excavator',   320.00,  4, 14),
    (1, 'Aerial Lift', 180.00,  3, 12),
    (2, 'Generator',    75.00,  3, 10),
    (3, 'Compactor',    50.00,  2,  8),
    (4, 'Scaffolding',  18.00, 14, 35);

/* ----------------------------------------------------------------------------
   4. Equipment (120 rows)
      - Cartagena fleet acquired when the branch opened (2024-07-01)
      - Bogotá and Medellín added 4 units each on 2025-03-01
      - Remaining fleet acquired before the analysis period
   ---------------------------------------------------------------------------- */
WITH n AS (
    SELECT TOP (80) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS k
    FROM sys.all_objects
)
INSERT INTO dbo.equipment (equipment_id, branch_id, category, daily_rate, acquired_date)
SELECT
    p.first_id + n.k - 1,
    p.branch_id,
    c.category,
    c.daily_rate,
    CASE
        WHEN p.branch_id = 6                              THEN CAST('2024-07-01' AS DATE)
        WHEN p.branch_id IN (1, 2) AND n.k > p.fleet_size - 4 THEN CAST('2025-03-01' AS DATE)
        ELSE CAST('2023-06-01' AS DATE)
    END
FROM #params AS p
JOIN n        ON n.k <= p.fleet_size
JOIN #cat AS c ON c.cat_id = (p.first_id + n.k - 1) % 5;
GO

/* ----------------------------------------------------------------------------
   5. Rentals (~5,700 rows)
      Each unit gets a sequence of non-overlapping rentals:
      idle gap -> rental -> idle gap -> rental ...
      A running SUM of (gap + duration) places each rental on the calendar.
      Gaps shrink over time, so demand grows from 2024 to 2025.
      Rentals starting after 2025-12-31 are dropped; some 2025 rentals end in Jan 2026.
   ---------------------------------------------------------------------------- */
WITH n AS (
    SELECT TOP (80) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS k
    FROM sys.all_objects
),
h AS (   -- deterministic pseudo-random values (0 to 10006)
    SELECT
        e.equipment_id,
        e.daily_rate,
        c.min_days,
        c.max_days,
        p.gap_factor,
        n.k,
        CASE WHEN e.acquired_date > '2024-01-01' THEN e.acquired_date
             ELSE CAST('2024-01-01' AS DATE) END                                     AS base_date,
        (e.equipment_id * n.k * 7919 + n.k * n.k * 131 + e.equipment_id * e.equipment_id * 17 + 1 * 977) % 10007 AS h1,
        (e.equipment_id * n.k * 7919 + n.k * n.k * 131 + e.equipment_id * e.equipment_id * 17 + 2 * 977) % 10007 AS h2,
        (e.equipment_id * n.k * 7919 + n.k * n.k * 131 + e.equipment_id * e.equipment_id * 17 + 3 * 977) % 10007 AS h3
    FROM dbo.equipment AS e
    JOIN #cat    AS c ON c.category  = e.category
    JOIN #params AS p ON p.branch_id = e.branch_id
    CROSS JOIN n
),
slots AS (
    SELECT
        *,
        min_days + h2 * (max_days - min_days + 1) / 10007                            AS dur,
        CAST(FLOOR((2 + h1 * 10.0 / 10007) * gap_factor
             * CASE WHEN 1.35 - 0.012 * k > 0.55 THEN 1.35 - 0.012 * k ELSE 0.55 END) AS INT) AS gap
    FROM h
),
seq AS (
    SELECT
        *,
        SUM(gap + dur) OVER (PARTITION BY equipment_id ORDER BY k ROWS UNBOUNDED PRECEDING) AS cum_days
    FROM slots
),
final AS (
    SELECT
        equipment_id,
        CASE
            WHEN h3 % 100 < 50 THEN 'Contractor'
            WHEN h3 % 100 < 75 THEN 'Developer'
            WHEN h3 % 100 < 90 THEN 'Government'
            ELSE 'Individual'
        END                                        AS customer_segment,
        DATEADD(DAY, cum_days - dur, base_date)    AS start_date,
        DATEADD(DAY, cum_days - 1,   base_date)    AS end_date,
        dur,
        daily_rate,
        h3
    FROM seq
)
INSERT INTO dbo.rentals (rental_id, equipment_id, customer_segment, start_date, end_date, revenue)
SELECT
    ROW_NUMBER() OVER (ORDER BY start_date, equipment_id),
    equipment_id,
    customer_segment,
    start_date,
    end_date,
    CAST(ROUND(dur * daily_rate *
        CASE customer_segment
            WHEN 'Contractor' THEN 0.95
            WHEN 'Developer'  THEN 0.90
            WHEN 'Government' THEN 0.92
            ELSE 1.00
        END, 2) AS DECIMAL(12, 2))
FROM final
WHERE start_date <= '2025-12-31';
GO

DROP TABLE IF EXISTS #params;
DROP TABLE IF EXISTS #cat;
GO

/* ----------------------------------------------------------------------------
   6. Quick inspection
      Expected row counts: branches 6, equipment 120, rentals 5,709.
   ---------------------------------------------------------------------------- */
SELECT 'branches'  AS table_name, COUNT(*) AS row_count FROM dbo.branches
UNION ALL
SELECT 'equipment', COUNT(*) FROM dbo.equipment
UNION ALL
SELECT 'rentals',   COUNT(*) FROM dbo.rentals;

SELECT TOP (5) * FROM dbo.branches;
SELECT TOP (5) * FROM dbo.equipment;
SELECT TOP (5) * FROM dbo.rentals ORDER BY rental_id;
