-- ============================================================
-- Argos E-Commerce Marketing Analysis
-- FILE: 03_cohort.sql
-- DESCRIPTION: Cohort and retention analysis - groups customers
--              by their first purchase month and tracks what
--              percentage return to buy again in subsequent
--              months. Answers whether newer cohorts are more
--              loyal than older ones and which channels produce
--              the most retained customers.
-- DEPENDS ON:  01_setup_and_base_tables.sql (cohort_base view,
--              customer_master view, orders table must exist)
-- ============================================================

USE ms_ecommerce;


-- ============================================================
-- SECTION 1: COHORT SIZES
-- Before building the retention matrix we need to know how
-- many customers are in each cohort — this is the denominator
-- for all retention percentage calculations
-- ============================================================

-- 1. Count of unique customers in each cohort month
--    cohort_month = the month a customer placed their first ever order
--    This is the starting population for each cohort row in the matrix

SELECT
    cohort_month,

    -- Count distinct customers whose first order was in this month
    -- This becomes the denominator: retention % = retained by period N / cohort_size
    COUNT(DISTINCT customer_id)             AS cohort_size

FROM cohort_base

-- Period 0 = the acquisition month itself
-- Filtering to period 0 gives us exactly one row per customer
-- which is the cleanest way to count cohort sizes
WHERE period_number = 0

GROUP BY cohort_month
ORDER BY cohort_month ASC;


-- ============================================================
-- SECTION 2: COHORT RETENTION MATRIX
-- The centrepiece of the entire project
-- For each cohort month, what cumulative % of customers had
-- returned to purchase by period 1, 2, 3... up to period 53?
-- Cumulative retention counts customers who placed at least
-- one order up to and including each period — this is the
-- standard methodology used in e-commerce retention analysis
-- ============================================================

-- 2. Cohort retention matrix — cumulative customers retained by each period
--    as a percentage of their original cohort size

WITH cohort_sizes AS (
    -- Step 1: Calculate the size of each cohort
    -- This is a CTE — a temporary named result we reference below
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id)         AS cohort_size
    FROM cohort_base
    WHERE period_number = 0
    GROUP BY cohort_month
),

cumulative_activity AS (
    -- Step 2: For each cohort and period, count how many customers
    -- had placed at least one order at or before this period
    -- cb1 holds the actual purchase activity rows
    -- cb2 provides the period axis we are measuring against
    -- The join condition cb1.period_number <= cb2.period_number
    -- ensures we count all activity up to and including each period
    SELECT
        cb1.cohort_month,
        cb2.period_number,
        COUNT(DISTINCT cb1.customer_id)     AS active_customers
    FROM cohort_base cb1
    JOIN cohort_base cb2
        ON cb1.cohort_month = cb2.cohort_month
        AND cb1.period_number <= cb2.period_number
        AND cb1.period_number > 0
    GROUP BY cb1.cohort_month, cb2.period_number
)

-- Step 3: Join cohort sizes to cumulative activity counts and calculate
-- retention percentage for each cohort at each period
SELECT
    ca.cohort_month,
    ca.period_number,
    cs.cohort_size,
    ca.active_customers,

    -- Retention % = customers retained by period N / original cohort size
    -- ROUND to 2 decimal places for clean heatmap labels
    ROUND(ca.active_customers / cs.cohort_size * 100, 2) AS retention_pct

FROM cumulative_activity ca
JOIN cohort_sizes cs
    ON ca.cohort_month = cs.cohort_month

ORDER BY ca.cohort_month ASC, ca.period_number ASC;


-- ============================================================
-- SECTION 3: RETENTION BENCHMARKS AT KEY CHECKPOINTS
-- M1, M3, M6, M12 retention rates are the standard KPIs
-- used in e-commerce to measure cohort loyalty
-- Each benchmark measures the cumulative % of customers who
-- had placed at least one repeat order by that month
-- These numbers feed directly into Power BI KPI cards
-- ============================================================

-- 3. Cumulative retention rate by period 1, 3, 6, and 12
--    for every cohort — one row per cohort with 4 benchmark columns

WITH cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id)         AS cohort_size
    FROM cohort_base
    WHERE period_number = 0
    GROUP BY cohort_month
)

SELECT
    cb.cohort_month,
    cs.cohort_size,

    -- M1: What % of customers had placed at least one repeat order by month 1?
    -- BETWEEN 1 AND 1 captures customers who returned in their first month
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 1
                THEN cb.customer_id END) /
          cs.cohort_size * 100, 2)                          AS m1_retention_pct,

    -- M3: What % had placed at least one repeat order by month 3?
    -- BETWEEN 1 AND 3 captures any customer active in periods 1, 2, or 3
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 3
                THEN cb.customer_id END) /
          cs.cohort_size * 100, 2)                          AS m3_retention_pct,

    -- M6: What % had placed at least one repeat order by month 6?
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 6
                THEN cb.customer_id END) /
          cs.cohort_size * 100, 2)                          AS m6_retention_pct,

    -- M12: What % had placed at least one repeat order by month 12?
    -- Only cohorts from Jun 2023 or earlier have 12 months of follow-up data
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 12
                THEN cb.customer_id END) /
          cs.cohort_size * 100, 2)                          AS m12_retention_pct

FROM cohort_base cb
JOIN cohort_sizes cs
    ON cb.cohort_month = cs.cohort_month

GROUP BY cb.cohort_month, cs.cohort_size
ORDER BY cb.cohort_month ASC;


-- ============================================================
-- SECTION 4: AVERAGE RETENTION BENCHMARKS ACROSS ALL COHORTS
-- The single summary numbers that appear on Power BI KPI cards
-- ============================================================

-- 4. Average cumulative M1, M3, M6, M12 retention across all cohorts
--    These are the headline KPI numbers for the project

WITH cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id)         AS cohort_size
    FROM cohort_base
    WHERE period_number = 0
    GROUP BY cohort_month
),

cohort_benchmarks AS (
    SELECT
        cb.cohort_month,
        cs.cohort_size,
        ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 1
                    THEN cb.customer_id END) /
              cs.cohort_size * 100, 2)      AS m1_retention_pct,
        ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 3
                    THEN cb.customer_id END) /
              cs.cohort_size * 100, 2)      AS m3_retention_pct,
        ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 6
                    THEN cb.customer_id END) /
              cs.cohort_size * 100, 2)      AS m6_retention_pct,
        ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 12
                    THEN cb.customer_id END) /
              cs.cohort_size * 100, 2)      AS m12_retention_pct
    FROM cohort_base cb
    JOIN cohort_sizes cs ON cb.cohort_month = cs.cohort_month
    GROUP BY cb.cohort_month, cs.cohort_size
)

SELECT
    -- Average across all cohorts for each checkpoint
    -- These are the numbers that go on the Power BI KPI cards
    ROUND(AVG(m1_retention_pct), 2)         AS avg_m1_retention_pct,
    ROUND(AVG(m3_retention_pct), 2)         AS avg_m3_retention_pct,
    ROUND(AVG(m6_retention_pct), 2)         AS avg_m6_retention_pct,
    ROUND(AVG(m12_retention_pct), 2)        AS avg_m12_retention_pct,

    -- Total unique cohorts included in the average
    COUNT(*)                                AS total_cohorts

FROM cohort_benchmarks;


-- ============================================================
-- SECTION 5: RETENTION BY ACQUISITION CHANNEL
-- Do customers acquired through email retain better than
-- those acquired through paid ads?
-- This connects retention back to acquisition strategy
-- ============================================================

-- 5. Cumulative M1, M3, M6 retention rates by acquisition source
--    acquisition_source = source of the customer's FIRST order
--    Sourced from customer_master view built in file 01

WITH channel_cohort_sizes AS (
    -- Count customers per acquisition source
    -- This is the denominator for channel-level retention %
    SELECT
        acquisition_source,
        COUNT(DISTINCT customer_id)         AS channel_size
    FROM customer_master
    WHERE acquisition_source IS NOT NULL
    GROUP BY acquisition_source
)

SELECT
    cm.acquisition_source,
    ccs.channel_size,

    -- M1 cumulative retention by channel
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 1
                THEN cb.customer_id END) /
          ccs.channel_size * 100, 2)        AS m1_retention_pct,

    -- M3 cumulative retention by channel
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 3
                THEN cb.customer_id END) /
          ccs.channel_size * 100, 2)        AS m3_retention_pct,

    -- M6 cumulative retention by channel
    -- Key strategic question: which channel produces the most loyal customers?
    ROUND(COUNT(DISTINCT CASE WHEN cb.period_number BETWEEN 1 AND 6
                THEN cb.customer_id END) /
          ccs.channel_size * 100, 2)        AS m6_retention_pct

FROM cohort_base cb

-- Join to customer_master to get each customer's acquisition source
JOIN customer_master cm
    ON cb.customer_id = cm.customer_id

-- Join to channel sizes for the denominator
JOIN channel_cohort_sizes ccs
    ON cm.acquisition_source = ccs.acquisition_source

WHERE cm.acquisition_source IS NOT NULL

GROUP BY cm.acquisition_source, ccs.channel_size
ORDER BY m6_retention_pct DESC;


-- ============================================================
-- SECTION 6: COHORT REVENUE ANALYSIS
-- Are newer cohorts generating more or less revenue per
-- customer than older ones?
-- ============================================================

-- 6. Average revenue per customer by cohort month
SELECT

    cb.cohort_month,

    -- How many unique customers are in this cohort
    COUNT(DISTINCT cb.customer_id)              AS cohort_size,

    -- Total revenue generated by this entire cohort across all orders
    ROUND(SUM(o.total_gbp), 2)                  AS total_cohort_revenue_gbp,

    -- Average revenue per customer in this cohort
    -- This is the Y-axis value for the cohort revenue bar chart
    ROUND(SUM(o.total_gbp) /
          COUNT(DISTINCT cb.customer_id), 2)    AS avg_revenue_per_customer_gbp,

    -- Average number of orders per customer in this cohort
    ROUND(COUNT(o.order_id) /
          COUNT(DISTINCT cb.customer_id), 2)    AS avg_orders_per_customer

FROM cohort_base cb

-- Join to orders to get revenue data
-- Match on both customer_id and order_month to get all orders per cohort
JOIN orders o
    ON cb.customer_id = o.customer_id
    AND DATE_FORMAT(o.order_time, '%Y-%m-01') = cb.order_month

-- Only count period 0 rows from cohort_base to avoid double counting
-- customers who appear in multiple periods
WHERE cb.period_number >= 0

GROUP BY cb.cohort_month
ORDER BY cb.cohort_month ASC;


-- ============================================================
-- SECTION 7: OVERALL REPEAT PURCHASE RATE
-- A single summary metric — what % of all purchasing customers
-- bought more than once? This is a key dashboard KPI
-- ============================================================

-- 7. Overall repeat purchase rate across all customers
SELECT

    -- Total unique customers who placed at least one order
    COUNT(DISTINCT customer_id)                 AS total_customers,

    -- Customers who placed more than one order
    SUM(CASE WHEN is_repeat_buyer = 1
        THEN 1 ELSE 0 END)                      AS repeat_buyers,

    -- Customers who placed exactly one order — the one-time buyers
    SUM(CASE WHEN is_repeat_buyer = 0
        THEN 1 ELSE 0 END)                      AS one_time_buyers,

    -- Repeat purchase rate % — headline KPI for Power BI
    ROUND(SUM(CASE WHEN is_repeat_buyer = 1
              THEN 1 ELSE 0 END) /
          COUNT(DISTINCT customer_id) * 100, 2) AS repeat_purchase_rate_pct

-- Read from customer_master which already has is_repeat_buyer calculated
FROM customer_master
WHERE total_orders > 0;


-- ============================================================
-- NEXT STEPS — Export results for Python and Power BI
-- ============================================================
--
-- Run each query individually and export the result to
-- data/outputs/ using the Export button in the Result Grid:
--
--   Query 2  (retention matrix)        -> cohort_retention_matrix.csv
--   Query 3  (cohort benchmarks)       -> cohort_benchmarks.csv
--   Query 4  (avg benchmark summary)   -> cohort_avg_benchmarks.csv
--   Query 5  (retention by channel)    -> retention_by_channel.csv
--   Query 6  (cohort revenue)          -> cohort_revenue.csv
--   Query 7  (repeat purchase rate)    -> repeat_purchase_rate.csv
--
-- NOTE: Query 1 (cohort sizes) is used for verification only
--       and does not need to be exported separately — cohort
--       sizes are already included in the retention matrix output
--
-- NOTE: cohort_retention_matrix.csv has 1000+ rows — use the
--       Python export script method to avoid MySQL Workbench
--       truncation. All other files can use the Export button.
--
-- These CSV files are the inputs for:
--   03_cohort_retention.ipynb  (heatmap, curves, benchmarks)
--   Power BI dashboard Page 3  (Cohort Retention and Churn)
-- ============================================================