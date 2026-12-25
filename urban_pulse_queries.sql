-- =====================================================================
-- URBAN PULSE — PART A: MYSQL STORAGE AND LOAD VALIDATION
-- Database: urban_pulse_db   |   Table: service_requests
-- Source file: NYC_311_Final_Cleaned_Dataset.csv (exported from the Python cleaning notebook)
--
-- NOTE: This part has ALREADY been run. Do NOT run it again —
--       DROP TABLE will delete the loaded data.
-- =====================================================================

-- Step 1: Create and select the database
CREATE DATABASE IF NOT EXISTS urban_pulse_db;
USE urban_pulse_db;

-- Step 2: Allow loading a local CSV file
-- (also add OPT_LOCAL_INFILE=1 under Workbench: Edit Connection -> Advanced -> Others)
SET GLOBAL local_infile = 1;

-- Step 3: Create the table with the verified final schema
DROP TABLE IF EXISTS service_requests;

CREATE TABLE service_requests (
    unique_key       VARCHAR(20) NOT NULL PRIMARY KEY,   -- unique request ID
    created_date     DATETIME,                           -- request created
    agency           VARCHAR(20),                        -- responsible agency
    complaint_type   VARCHAR(100),                       -- complaint category
    descriptor       VARCHAR(255),                       -- complaint detail
    borough          VARCHAR(30),                        -- NYC borough
    status           VARCHAR(30),                        -- recorded status
    latitude         DECIMAL(15,12) NULL,                -- location
    longitude        DECIMAL(15,12) NULL,
    closed_date      DATETIME NULL,                      -- request closed (NULL = not closed)
    invalid_closure  BOOLEAN,                            -- 1 = closed before created
    year             INT,                                -- derived temporal fields
    month            INT,
    `year_month`     VARCHAR(7),
    weekday          VARCHAR(10),
    hour             INT,
    resolution_hours DOUBLE NULL,                        -- closed - created, valid closures only
    outlier_flag     BOOLEAN NULL                        -- 1 = IQR outlier
);

-- Step 4: Load the cleaned CSV (blank strings -> NULL, True/False -> 1/0)
LOAD DATA LOCAL INFILE 'D:/Urban_Pulse/NYC_311_Final_Cleaned_Dataset (1).csv'
INTO TABLE service_requests
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(unique_key, created_date, agency, complaint_type, @descriptor, borough, status,
 @lat, @lon, @closed, @invalid, year, month, `year_month`, weekday, hour, @res, @outlier)
SET
    descriptor       = NULLIF(@descriptor, ''),
    latitude         = NULLIF(@lat, ''),
    longitude        = NULLIF(@lon, ''),
    closed_date      = NULLIF(@closed, ''),
    invalid_closure  = (LOWER(TRIM(@invalid)) = 'true'),
    resolution_hours = NULLIF(@res, ''),
    outlier_flag     = CASE LOWER(TRIM(@outlier)) WHEN 'true' THEN 1 WHEN 'false' THEN 0 ELSE NULL END;
-- Result: Records 100000, Deleted 0, Skipped 0
-- Warnings: latitude/longitude rounded to 12 decimals (no analytical impact)


-- =====================================================================
-- LOAD VALIDATION (safe to run any time)
-- =====================================================================

-- Table structure
DESCRIBE service_requests;

-- Preview
SELECT * FROM service_requests LIMIT 5;

-- Row count, date range and key counts — must match Python
-- Expected: 100000 | 2026-12-08 00:30:40 | 2026-12-17 02:05:05 | 67169 | 8917 | 62
SELECT COUNT(*)                          AS total_rows,
       MIN(created_date)                 AS first_date,
       MAX(created_date)                 AS last_date,
       SUM(resolution_hours IS NOT NULL) AS valid_res,
       SUM(outlier_flag = 1)             AS outliers,
       SUM(invalid_closure = 1)          AS invalid
FROM service_requests;

-- Identifier uniqueness
SELECT COUNT(*)                   AS total_rows,
       COUNT(unique_key)          AS non_missing_ids,
       COUNT(DISTINCT unique_key) AS unique_ids
FROM service_requests;

-- Missing values in important columns
-- Expected: closed 32769 | latitude 1449 | longitude 1449 | resolution 32831
SELECT
    SUM(created_date IS NULL)     AS missing_created_dates,
    SUM(closed_date IS NULL)      AS missing_closed_dates,
    SUM(agency IS NULL)           AS missing_agencies,
    SUM(complaint_type IS NULL)   AS missing_complaint_types,
    SUM(borough IS NULL)          AS missing_boroughs,
    SUM(status IS NULL)           AS missing_status,
    SUM(latitude IS NULL)         AS missing_latitudes,
    SUM(longitude IS NULL)        AS missing_longitudes,
    SUM(resolution_hours IS NULL) AS missing_resolution_hours
FROM service_requests;

-- Invalid closures (closed before created) — flagged, not deleted
SELECT invalid_closure, COUNT(*) AS record_count
FROM service_requests
GROUP BY invalid_closure;

-- Coordinates inside NYC bounds (expected 0 outside)
SELECT COUNT(*) AS outside_nyc
FROM service_requests
WHERE latitude IS NOT NULL
  AND (latitude NOT BETWEEN 40.4 AND 41.0 OR longitude NOT BETWEEN -74.3 AND -73.6);


-- =====================================================================
-- URBAN PULSE — PART B: 15 ANALYST TASKS
-- Run each query with Ctrl + Enter (cursor inside the query)
-- Valid resolution = resolution_hours IS NOT NULL
-- =====================================================================


-- Load validation (expected: 100000 | 2026-12-08 00:30:40 | 2026-12-17 02:05:05 | 67169 | 8917 | 62)
SELECT COUNT(*) AS total_rows,
       MIN(created_date) AS first_date,
       MAX(created_date) AS last_date,
       SUM(resolution_hours IS NOT NULL) AS valid_res,
       SUM(outlier_flag = 1) AS outliers,
       SUM(invalid_closure = 1) AS invalid
FROM service_requests;


-- Task 1: Total distinct request volume
SELECT COUNT(DISTINCT unique_key) AS total_requests
FROM service_requests;


-- Task 2: Top 10 complaint categories
SELECT complaint_type, COUNT(*) AS total_complaints
FROM service_requests
GROUP BY complaint_type
ORDER BY total_complaints DESC
LIMIT 10;


-- Task 3: Agency workload distribution
SELECT
    agency,
    COUNT(*) AS total_requests,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM service_requests), 2) AS share_pct
FROM service_requests
GROUP BY agency
ORDER BY total_requests DESC;


-- Task 4: Request volume by borough
SELECT borough, COUNT(*) AS total_requests
FROM service_requests
GROUP BY borough
ORDER BY total_requests DESC;


-- Task 5: Monthly request trend
-- (sample covers 8–17 Dec 2026, so the monthly view has one row; daily view added)
SELECT `year_month`, COUNT(*) AS total_requests
FROM service_requests
GROUP BY `year_month`
ORDER BY `year_month`;

SELECT DATE(created_date) AS request_date, COUNT(*) AS total_requests
FROM service_requests
GROUP BY request_date
ORDER BY request_date;


-- Task 6: Demand by weekday and hour
SELECT weekday, hour, COUNT(*) AS total_requests
FROM service_requests
GROUP BY weekday, hour
ORDER BY FIELD(weekday, 'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'), hour;

-- Busiest weekday-hour slots
SELECT weekday, hour, COUNT(*) AS total_requests
FROM service_requests
GROUP BY weekday, hour
ORDER BY total_requests DESC
LIMIT 10;

-- Total requests by weekday
SELECT weekday, COUNT(*) AS total_requests
FROM service_requests
GROUP BY weekday
ORDER BY FIELD(weekday, 'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday');


-- Task 7: Distribution of recorded request statuses
SELECT
    status,
    COUNT(*) AS total_requests,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM service_requests), 2) AS share_pct
FROM service_requests
GROUP BY status
ORDER BY total_requests DESC;


-- Task 8: Descriptive statistics for valid resolution durations
WITH ranked AS (
    SELECT
        resolution_hours,
        ROW_NUMBER() OVER (ORDER BY resolution_hours) AS rn,
        COUNT(*) OVER ()                              AS n
    FROM service_requests
    WHERE resolution_hours IS NOT NULL
)
SELECT
    MAX(n)                                                         AS valid_records,
    ROUND(AVG(resolution_hours), 2)                                AS mean_hours,
    ROUND(AVG(CASE WHEN rn IN (FLOOR((n + 1) / 2), FLOOR((n + 2) / 2))
                   THEN resolution_hours END), 2)                  AS median_hours,
    ROUND(MAX(CASE WHEN rn = CEIL(0.25 * n) THEN resolution_hours END), 2) AS q1_hours,
    ROUND(MAX(CASE WHEN rn = CEIL(0.75 * n) THEN resolution_hours END), 2) AS q3_hours,
    ROUND(MIN(resolution_hours), 2)                                AS min_hours,
    ROUND(MAX(resolution_hours), 2)                                AS max_hours,
    ROUND(STDDEV_SAMP(resolution_hours), 2)                        AS std_dev_hours
FROM ranked;


-- Task 9: Median resolution duration by complaint category (n >= 30)
WITH ranked AS (
    SELECT
        complaint_type,
        resolution_hours,
        ROW_NUMBER() OVER (PARTITION BY complaint_type ORDER BY resolution_hours) AS rn,
        COUNT(*)     OVER (PARTITION BY complaint_type)                           AS n
    FROM service_requests
    WHERE resolution_hours IS NOT NULL
)
SELECT complaint_type, MAX(n) AS valid_records, ROUND(AVG(resolution_hours), 2) AS median_hours
FROM ranked
WHERE rn IN (FLOOR((n + 1) / 2), FLOOR((n + 2) / 2))
GROUP BY complaint_type
HAVING MAX(n) >= 30
ORDER BY median_hours DESC;


-- Task 10: Median resolution duration by agency
WITH ranked AS (
    SELECT
        agency,
        resolution_hours,
        ROW_NUMBER() OVER (PARTITION BY agency ORDER BY resolution_hours) AS rn,
        COUNT(*)     OVER (PARTITION BY agency)                           AS n
    FROM service_requests
    WHERE resolution_hours IS NOT NULL
)
SELECT agency, MAX(n) AS valid_records, ROUND(AVG(resolution_hours), 2) AS median_hours
FROM ranked
WHERE rn IN (FLOOR((n + 1) / 2), FLOOR((n + 2) / 2))
GROUP BY agency
ORDER BY median_hours DESC;


-- Task 11: IQR-based outlier investigation
-- Run Step 1, 2, 3 first (no output), then Step 4
-- Step 1: number of valid resolution records
SET @n = (SELECT COUNT(*) FROM service_requests WHERE resolution_hours IS NOT NULL);

-- Step 2: Q1 (25th percentile)
SET @q1 = (SELECT resolution_hours FROM (
              SELECT resolution_hours, ROW_NUMBER() OVER (ORDER BY resolution_hours) AS rn
              FROM service_requests WHERE resolution_hours IS NOT NULL) t
           WHERE rn = CEIL(0.25 * @n));

-- Step 3: Q3 (75th percentile)
SET @q3 = (SELECT resolution_hours FROM (
              SELECT resolution_hours, ROW_NUMBER() OVER (ORDER BY resolution_hours) AS rn
              FROM service_requests WHERE resolution_hours IS NOT NULL) t
           WHERE rn = CEIL(0.75 * @n));

-- Step 4: bounds and outlier count (expected: 0.80 | 23.01 | 22.21 | -32.52 | 56.33 | 67169 | 8917 | 13.28)
SELECT
    ROUND(@q1, 2)                          AS q1_hours,
    ROUND(@q3, 2)                          AS q3_hours,
    ROUND(@q3 - @q1, 2)                    AS iqr_hours,
    ROUND(@q1 - 1.5 * (@q3 - @q1), 2)      AS lower_bound,
    ROUND(@q3 + 1.5 * (@q3 - @q1), 2)      AS upper_bound,
    COUNT(*)                               AS valid_records,
    SUM(resolution_hours < @q1 - 1.5 * (@q3 - @q1)
     OR resolution_hours > @q3 + 1.5 * (@q3 - @q1)) AS outlier_count,
    ROUND(SUM(resolution_hours < @q1 - 1.5 * (@q3 - @q1)
     OR resolution_hours > @q3 + 1.5 * (@q3 - @q1)) * 100.0 / COUNT(*), 2) AS outlier_pct
FROM service_requests
WHERE resolution_hours IS NOT NULL;

-- Which complaint types make up the outliers
SELECT complaint_type, COUNT(*) AS outlier_records
FROM service_requests
WHERE outlier_flag = 1
GROUP BY complaint_type
ORDER BY outlier_records DESC
LIMIT 10;


-- Task 12: Resolution-time distribution and skewness
SELECT
    ROUND(AVG(s.resolution_hours), 2)        AS mean_hours,
    ROUND(STDDEV_POP(s.resolution_hours), 2) AS std_deviation,
    ROUND(AVG(POWER(s.resolution_hours - m.avg_value, 3))
          / POWER(STDDEV_POP(s.resolution_hours), 3), 4) AS skewness
FROM service_requests s
CROSS JOIN (
    SELECT AVG(resolution_hours) AS avg_value
    FROM service_requests
    WHERE resolution_hours IS NOT NULL
) AS m
WHERE s.resolution_hours IS NOT NULL;

-- Distribution buckets (for the histogram)
SELECT
    CASE
        WHEN resolution_hours < 1   THEN '0-1 hrs'
        WHEN resolution_hours < 6   THEN '1-6 hrs'
        WHEN resolution_hours < 24  THEN '6-24 hrs'
        WHEN resolution_hours < 72  THEN '24-72 hrs'
        ELSE '72+ hrs'
    END AS duration_bucket,
    COUNT(*) AS total_requests
FROM service_requests
WHERE resolution_hours IS NOT NULL
GROUP BY duration_bucket
ORDER BY MIN(resolution_hours);


-- Task 13: Geographic complaint concentration
SELECT
    ROUND(latitude, 2)  AS latitude_area,
    ROUND(longitude, 2) AS longitude_area,
    COUNT(*)            AS total_requests
FROM service_requests
WHERE latitude IS NOT NULL AND longitude IS NOT NULL
GROUP BY latitude_area, longitude_area
ORDER BY total_requests DESC
LIMIT 10;


-- Task 14: Recorded closure-rate comparison
SELECT
    COUNT(*)                                             AS total_requests,
    SUM(closed_date IS NOT NULL)                         AS closed_requests,
    SUM(closed_date IS NULL)                             AS not_closed_requests,
    ROUND(SUM(closed_date IS NOT NULL) * 100.0 / COUNT(*), 2) AS closure_rate_pct
FROM service_requests;

-- By borough
SELECT
    borough,
    COUNT(*) AS total_requests,
    ROUND(SUM(closed_date IS NOT NULL) * 100.0 / COUNT(*), 2) AS closure_rate_pct
FROM service_requests
GROUP BY borough
ORDER BY closure_rate_pct DESC;

-- By agency (100+ requests)
SELECT
    agency,
    COUNT(*) AS total_requests,
    ROUND(SUM(closed_date IS NOT NULL) * 100.0 / COUNT(*), 2) AS closure_rate_pct
FROM service_requests
GROUP BY agency
HAVING COUNT(*) >= 100
ORDER BY closure_rate_pct DESC;


-- Task 15: Categories with both high volume and long median resolution
-- "High" = above the average category volume; "long" = above the overall median (2.87 hrs)
WITH ranked AS (
    SELECT
        complaint_type,
        resolution_hours,
        ROW_NUMBER() OVER (PARTITION BY complaint_type ORDER BY resolution_hours) AS rn,
        COUNT(*)     OVER (PARTITION BY complaint_type)                           AS n
    FROM service_requests
    WHERE resolution_hours IS NOT NULL
),
medians AS (
    SELECT complaint_type, ROUND(AVG(resolution_hours), 2) AS median_hours
    FROM ranked
    WHERE rn IN (FLOOR((n + 1) / 2), FLOOR((n + 2) / 2))
    GROUP BY complaint_type
),
volume AS (
    SELECT complaint_type, COUNT(*) AS total_requests
    FROM service_requests
    GROUP BY complaint_type
)
SELECT v.complaint_type, v.total_requests, m.median_hours
FROM volume v
JOIN medians m ON m.complaint_type = v.complaint_type
WHERE v.total_requests > (SELECT AVG(total_requests) FROM volume)
  AND m.median_hours   > 2.87
ORDER BY m.median_hours DESC;
