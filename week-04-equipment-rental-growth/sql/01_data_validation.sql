/* ============================================================================
   8-Week SQL Challenge | Week 4 — Andes Equipment Rental
   Script  : 01_data_validation.sql
   Purpose : Data quality checks on branches, equipment and rentals before
             the analysis: NULLs, duplicates, date ranges, date logic and
             revenue values. Each check should return 0 unless noted.
   Database: AndesRental
   Engine  : SQL Server (T-SQL)
   ============================================================================ */

USE AndesRental;
GO

--Check:NULL count for each key column
-- Why: these IDs are the join keys between the 3 tables. Expected: 0 in each query.

SELECT
	COUNT (*) AS total_null_branch_id
FROM dbo.branches
WHERE branch_id IS NULL;

SELECT
	COUNT (*) AS total_null_equipment_id
FROM dbo.equipment
WHERE equipment_id IS NULL;

SELECT 
	COUNT (*) AS total_null_rental_id
FROM dbo.rentals
WHERE rental_id IS NULL;


--Check: duplicate rentals (same equipment_id + start_date)
-- Why: a unit cannot start two rentals on the same day; duplicates would inflate revenue. Expected: 0.

SELECT
	ISNULL(SUM(sub.num_rentals), 0) AS duplicate_rentals
FROM (
	SELECT
		COUNT (*) AS num_rentals
	FROM dbo.rentals
	GROUP BY equipment_id,start_date ) AS sub
WHERE num_rentals > 1;


--Check: Min/max start_date and end_date (starts 2024-01-01 → 2025-12-31; ends up to Jan 2026)
-- Why: confirms the data covers the 2024-2025 analysis period.
-- Expected: starts within 2024-01-01 to 2025-12-31; some end dates fall in Jan 2026.

SELECT
	MIN (start_date) AS min_start_date,
	MAX (start_date) AS max_start_date,
	MIN (end_date) AS min_end_date,
	MAX (end_date) AS max_end_date
FROM dbo.rentals;


--Check: Rows where end_date < start_date
-- Why: a rental must end on or after its start date, or rental days would be wrong. Expected: 0.

SELECT
	SUM ( CASE 
		WHEN end_date < start_date
		THEN 1
		ELSE 0
	END ) AS wrong_dates
FROM dbo.rentals;


--Check: Rentals that start before the unit’s acquired_date
-- Why: a unit cannot be rented before it was acquired; this would distort utilization. Expected: 0.

SELECT
	COUNT (*) AS rentals_before_acquired
FROM dbo.equipment e
JOIN dbo.rentals r
	ON e.equipment_id = r.equipment_id
WHERE e.acquired_date > r.start_date


--Check: Rentals that end after 2025-12-31
-- Why: these rentals run past the analysis period; Q2 caps their rented days at 2025-12-31.
-- Expected: a small number (70), not an error.

SELECT
	COUNT (*) AS rentals_after_2025
FROM dbo.rentals
WHERE end_date > '2025-12-31'


--Check: Rows where revenue <= 0
-- Why: every rental should earn revenue; zero or negative values would signal bad data. Expected: 0.

SELECT
	COUNT(*) AS negative_0_revenue
FROM dbo.rentals
WHERE revenue<=0;