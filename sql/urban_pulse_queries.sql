CREATE DATABASE urban_pulse_db;
USE urban_pulse_db;
SELECT DATABASE();
RENAME TABLE nyc_311_final_cleaned_dataset
TO service_requests;
SHOW TABLES;
SELECT COUNT(*) 
FROM service_requests;
# Checking table structure
DESCRIBE service_requests;

SELECT *
FROM service_requests
LIMIT 5;

SELECT
    SUM(TRIM(closed_date) = '') AS blank_closed_dates,
    SUM(TRIM(latitude) = '') AS blank_latitudes,
    SUM(TRIM(longitude) = '') AS blank_longitudes,
    SUM(TRIM(resolution_hours) = '') AS blank_resolution_hours,
    SUM(TRIM(outlier_flag) = '') AS blank_outlier_flags
FROM service_requests;

UPDATE service_requests
SET
    closed_date = NULLIF(TRIM(closed_date), ''),
    latitude = NULLIF(TRIM(latitude), ''),
    longitude = NULLIF(TRIM(longitude), ''),
    resolution_hours = NULLIF(TRIM(resolution_hours), ''),
    outlier_flag = NULLIF(TRIM(outlier_flag), '');
    
    ALTER TABLE service_requests
MODIFY COLUMN created_date DATETIME NULL,
MODIFY COLUMN closed_date DATETIME NULL;

DESCRIBE service_requests;

ALTER TABLE service_requests
MODIFY COLUMN latitude DECIMAL(15,12) NULL,
MODIFY COLUMN longitude DECIMAL(15,12) NULL;

ALTER TABLE service_requests
MODIFY COLUMN resolution_hours DOUBLE NULL;

UPDATE service_requests
SET
    invalid_closure = CASE
        WHEN LOWER(TRIM(invalid_closure)) = 'true' THEN '1'
        WHEN LOWER(TRIM(invalid_closure)) = 'false' THEN '0'
        ELSE NULL
    END,
    outlier_flag = CASE
        WHEN LOWER(TRIM(outlier_flag)) = 'true' THEN '1'
        WHEN LOWER(TRIM(outlier_flag)) = 'false' THEN '0'
        ELSE NULL
    END;
    
    # Change the columns to BOOLEAN
    ALTER TABLE service_requests
MODIFY COLUMN invalid_closure BOOLEAN NULL,
MODIFY COLUMN outlier_flag BOOLEAN NULL;

DESCRIBE service_requests;

# Change unique_key to VARCHAR
ALTER TABLE service_requests
MODIFY COLUMN unique_key VARCHAR(20) NOT NULL;

# Change year_month to VARCHAR(7)
ALTER TABLE service_requests
MODIFY COLUMN `year_month` VARCHAR(7) NULL;

# Verify the unique_key column
SELECT
    COUNT(*) AS total_rows,
    COUNT(unique_key) AS non_missing_ids,
    COUNT(DISTINCT unique_key) AS unique_ids
FROM service_requests;

# Add PRIMARY KEY
ALTER TABLE service_requests
ADD PRIMARY KEY (unique_key);

DESCRIBE service_requests;

SELECT COUNT(*) AS total_records
FROM service_requests;

# Check missing values in all important columns
SELECT
    SUM(created_date IS NULL) AS missing_created_dates,
    SUM(closed_date IS NULL) AS missing_closed_dates,
    SUM(agency IS NULL) AS missing_agencies,
    SUM(complaint_type IS NULL) AS missing_complaint_types,
    SUM(borough IS NULL) AS missing_boroughs,
    SUM(status IS NULL) AS missing_status,
    SUM(latitude IS NULL) AS missing_latitudes,
    SUM(longitude IS NULL) AS missing_longitudes,
    SUM(resolution_hours IS NULL) AS missing_resolution_hours
FROM service_requests;

  # Check the invalid_closure distribution
SELECT
    invalid_closure,
    COUNT(*) AS record_count
FROM service_requests
GROUP BY invalid_closure;

-- Task 1: Total distinct request volume
SELECT COUNT(DISTINCT unique_key) AS total_requests
FROM service_requests;

-- Task 2: Top 10 complaint categories
SELECT complaint_type, COUNT(*) AS total_complaints
FROM service_requests
GROUP BY complaint_type
ORDER BY total_complaints DESC
LIMIT 10;

-- Task 3: Agency workload distribution (count and share)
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
-- (sample covers 8–17 Dec 2026, so a daily view is added for a usable trend)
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

-- Task 11: IQR-based outlier investigation (bounds calculated, not hard-coded)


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

-- Step 4: bounds and outlier count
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

SELECT MIN(created_date), MAX(created_date) FROM service_requests;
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

SELECT
    borough,
    COUNT(*) AS total_requests,
    ROUND(SUM(closed_date IS NOT NULL) * 100.0 / COUNT(*), 2) AS closure_rate_pct
FROM service_requests
GROUP BY borough
ORDER BY closure_rate_pct DESC;

SELECT
    agency,
    COUNT(*) AS total_requests,
    ROUND(SUM(closed_date IS NOT NULL) * 100.0 / COUNT(*), 2) AS closure_rate_pct
FROM service_requests
GROUP BY agency
HAVING COUNT(*) >= 100
ORDER BY closure_rate_pct DESC;

-- Task 15: Categories with both high volume and long median resolution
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
-- "High" = above the average category volume; "long" = above the overall median (2.87 hrs)
SELECT v.complaint_type, v.total_requests, m.median_hours
FROM volume v
JOIN medians m ON m.complaint_type = v.complaint_type
WHERE v.total_requests > (SELECT AVG(total_requests) FROM volume)
  AND m.median_hours   > 2.87
ORDER BY m.median_hours DESC;
