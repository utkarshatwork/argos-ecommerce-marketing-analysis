-- ============================================================
-- Argos E-Commerce Marketing Analysis
-- FILE: 04_rfm.sql
-- DESCRIPTION: RFM segmentation — scores every purchasing
--              customer on Recency, Frequency, and Monetary
--              value, assigns them to a named business segment,
--              and profiles each segment by revenue contribution
--              and acquisition channel. This is the business
--              application layer that translates retention and
--              churn findings into actionable CRM segments.
-- DEPENDS ON:  01_setup_and_base_tables.sql (rfm_base view,
--              customer_master view must exist)
-- ============================================================

USE ms_ecommerce;


-- ============================================================
-- SECTION 1: VERIFY RFM BASE VALUES
-- Before scoring, confirm the raw RFM values look correct
-- This is a sense check — not exported as a CSV
-- ============================================================

-- 1. Summary of raw RFM values across all purchasing customers
SELECT

    -- Total customers being scored
    COUNT(*)                                        AS total_customers,

    -- Recency: range of days since last purchase
    -- Lower = more recent = better customer engagement
    MIN(recency_days)                               AS min_recency_days,
    MAX(recency_days)                               AS max_recency_days,
    ROUND(AVG(recency_days), 0)                     AS avg_recency_days,

    -- Frequency: range of total orders placed
    MIN(frequency)                                  AS min_frequency,
    MAX(frequency)                                  AS max_frequency,
    ROUND(AVG(frequency), 2)                        AS avg_frequency,

    -- Monetary: range of total spend in GBP
    ROUND(MIN(monetary_gbp), 2)                     AS min_monetary_gbp,
    ROUND(MAX(monetary_gbp), 2)                     AS max_monetary_gbp,
    ROUND(AVG(monetary_gbp), 2)                     AS avg_monetary_gbp

FROM rfm_base;


-- ============================================================
-- SECTION 2: RFM SCORING USING NTILE
-- Divide each dimension into 5 equal buckets (quintiles)
-- Score 5 = best, Score 1 = worst for all three dimensions
-- ============================================================

-- 2. Calculate R, F, M scores for every customer
--    Exported as rfm_scored.csv — the master RFM scoring table

SELECT
    customer_id,
    recency_days,
    frequency,
    monetary_gbp,

    -- R Score: 5 = most recent, 1 = least recent
    -- Recency is inverted — lower days = more recent = higher score
    -- GREATEST ensures no negative recency from edge case orders
    NTILE(5) OVER (
        ORDER BY GREATEST(recency_days, 0) DESC
    )                                               AS r_score,

    -- F Score: 5 = most frequent buyer, 1 = least frequent
    NTILE(5) OVER (
        ORDER BY frequency ASC
    )                                               AS f_score,

    -- M Score: 5 = highest spender, 1 = lowest spender
    NTILE(5) OVER (
        ORDER BY monetary_gbp ASC
    )                                               AS m_score

FROM rfm_base
ORDER BY monetary_gbp DESC;


-- ============================================================
-- SECTION 3: SEGMENT ASSIGNMENT
-- Map R, F, M score combinations to named business segments
-- Each segment has a clear meaning and a CRM action attached
-- ============================================================

-- 3. Full RFM scored table with segment labels assigned
--    This is the complete customer-level output — exported as rfm_scored.csv

WITH rfm_scores AS (
    -- Step 1: Calculate the three scores for every customer
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary_gbp,

        NTILE(5) OVER (ORDER BY GREATEST(recency_days, 0) DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)                   AS f_score,
        NTILE(5) OVER (ORDER BY monetary_gbp ASC)                AS m_score
    FROM rfm_base
)

SELECT
    customer_id,
    recency_days,
    frequency,
    ROUND(monetary_gbp, 2)                          AS monetary_gbp,
    r_score,
    f_score,
    m_score,

    -- Combined RFM string for reference e.g. '543' means R=5, F=4, M=3
    CONCAT(r_score, f_score, m_score)               AS rfm_string,

    -- Segment assignment using score combinations
    -- Rules ordered from most to least specific
    CASE
        -- Champions: bought very recently, buy often, spend the most
        WHEN r_score = 5 AND f_score >= 4 AND m_score >= 4
            THEN 'Champions'

        -- Loyal Customers: consistently active with solid spend
        WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3
            THEN 'Loyal Customers'

        -- Potential Loyalists: recent buyers not yet habitual
        WHEN r_score >= 4 AND f_score <= 2 AND m_score <= 3
            THEN 'Potential Loyalists'

        -- New Customers: just made their very first purchase
        WHEN r_score = 5 AND f_score = 1 AND m_score <= 2
            THEN 'New Customers'

        -- At Risk: used to be engaged but going quiet
        WHEN r_score BETWEEN 2 AND 3
         AND f_score BETWEEN 2 AND 4
         AND m_score BETWEEN 2 AND 4
            THEN 'At Risk'

        -- Cannot Lose Them: high value but not purchasing recently
        WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4
            THEN 'Cannot Lose Them'

        -- Lost: low across all three dimensions
        ELSE 'Lost'
    END                                             AS segment

FROM rfm_scores
ORDER BY r_score DESC, f_score DESC, m_score DESC;


-- ============================================================
-- SECTION 4: SEGMENT PROFILING
-- For each segment: how many customers, what % of total,
-- how much revenue, what are their average RFM values?
-- This is the strategic picture of the Argos customer base
-- ============================================================

-- 4. Segment profile summary — exported as rfm_segments.csv

WITH rfm_scores AS (
    SELECT
        customer_id,
        monetary_gbp,
        NTILE(5) OVER (ORDER BY GREATEST(recency_days, 0) DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)                   AS f_score,
        NTILE(5) OVER (ORDER BY monetary_gbp ASC)                AS m_score,
        recency_days,
        frequency
    FROM rfm_base
),

rfm_segmented AS (
    SELECT
        customer_id,
        monetary_gbp,
        recency_days,
        frequency,
        r_score,
        f_score,
        m_score,
        CASE
            WHEN r_score = 5 AND f_score >= 4 AND m_score >= 4  THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3 THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2 AND m_score <= 3 THEN 'Potential Loyalists'
            WHEN r_score = 5 AND f_score = 1 AND m_score <= 2   THEN 'New Customers'
            WHEN r_score BETWEEN 2 AND 3
             AND f_score BETWEEN 2 AND 4
             AND m_score BETWEEN 2 AND 4                         THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN 'Cannot Lose Them'
            ELSE 'Lost'
        END AS segment
    FROM rfm_scores
)

SELECT
    segment,

    -- How many customers are in this segment?
    COUNT(*)                                                AS customer_count,

    -- What % of all customers does this segment represent?
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)       AS pct_of_customers,

    -- Total revenue generated historically by this segment
    ROUND(SUM(monetary_gbp), 2)                            AS total_revenue_gbp,

    -- What % of total revenue does this segment represent?
    ROUND(SUM(monetary_gbp) /
          SUM(SUM(monetary_gbp)) OVER () * 100, 2)         AS pct_of_revenue,

    -- Average spend per customer in this segment
    ROUND(AVG(monetary_gbp), 2)                            AS avg_revenue_per_customer_gbp,

    -- Average number of orders per customer in this segment
    ROUND(AVG(frequency), 2)                               AS avg_orders,

    -- Average days since last purchase for this segment
    ROUND(AVG(recency_days), 0)                            AS avg_recency_days,

    -- Average RFM scores for context
    ROUND(AVG(r_score), 1)                                 AS avg_r_score,
    ROUND(AVG(f_score), 1)                                 AS avg_f_score,
    ROUND(AVG(m_score), 1)                                 AS avg_m_score

FROM rfm_segmented
GROUP BY segment

-- Sort by revenue contribution descending — most valuable segment first
ORDER BY total_revenue_gbp DESC;


-- ============================================================
-- SECTION 5: SEGMENT × CHANNEL CROSS-TAB
-- Which acquisition channels produce the best customers?
-- This connects RFM back to acquisition strategy
-- A channel producing mostly Lost customers is a problem
-- regardless of how much traffic volume it generates
-- ============================================================

-- 5. Customer count by segment and acquisition channel
--    Exported as rfm_segment_channel.csv

WITH rfm_scores AS (
    SELECT
        customer_id,
        NTILE(5) OVER (ORDER BY GREATEST(recency_days, 0) DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)                   AS f_score,
        NTILE(5) OVER (ORDER BY monetary_gbp ASC)                AS m_score
    FROM rfm_base
),

rfm_segmented AS (
    SELECT
        rs.customer_id,
        CASE
            WHEN r_score = 5 AND f_score >= 4 AND m_score >= 4  THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3 THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2 AND m_score <= 3 THEN 'Potential Loyalists'
            WHEN r_score = 5 AND f_score = 1 AND m_score <= 2   THEN 'New Customers'
            WHEN r_score BETWEEN 2 AND 3
             AND f_score BETWEEN 2 AND 4
             AND m_score BETWEEN 2 AND 4                         THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN 'Cannot Lose Them'
            ELSE 'Lost'
        END AS segment
    FROM rfm_scores rs
)

SELECT
    rs.segment,
    cm.acquisition_source,

    -- Count of customers in each segment × channel combination
    COUNT(*)                                                AS customer_count,

    -- % of total customers in this combination
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)       AS pct_of_total

FROM rfm_segmented rs
JOIN customer_master cm
    ON rs.customer_id = cm.customer_id
WHERE cm.acquisition_source IS NOT NULL

GROUP BY rs.segment, cm.acquisition_source

-- Sort by segment then by customer count descending
ORDER BY rs.segment ASC, customer_count DESC;


-- ============================================================
-- SECTION 6: SEGMENT REVENUE CONTRIBUTION SUMMARY
-- A clean two-column summary of segment and revenue %
-- Used for the Power BI treemap and bar chart
-- ============================================================

-- 6. Revenue contribution by segment — exported as rfm_revenue_summary.csv

WITH rfm_scores AS (
    SELECT
        customer_id,
        monetary_gbp,
        NTILE(5) OVER (ORDER BY GREATEST(recency_days, 0) DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)                   AS f_score,
        NTILE(5) OVER (ORDER BY monetary_gbp ASC)                AS m_score
    FROM rfm_base
),

rfm_segmented AS (
    SELECT
        monetary_gbp,
        CASE
            WHEN r_score = 5 AND f_score >= 4 AND m_score >= 4  THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3 THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score <= 2 AND m_score <= 3 THEN 'Potential Loyalists'
            WHEN r_score = 5 AND f_score = 1 AND m_score <= 2   THEN 'New Customers'
            WHEN r_score BETWEEN 2 AND 3
             AND f_score BETWEEN 2 AND 4
             AND m_score BETWEEN 2 AND 4                         THEN 'At Risk'
            WHEN r_score <= 2 AND f_score >= 4 AND m_score >= 4 THEN 'Cannot Lose Them'
            ELSE 'Lost'
        END AS segment
    FROM rfm_scores
)

SELECT
    segment,
    COUNT(*)                                                AS customer_count,
    ROUND(SUM(monetary_gbp), 2)                            AS total_revenue_gbp,
    ROUND(SUM(monetary_gbp) /
          SUM(SUM(monetary_gbp)) OVER () * 100, 2)         AS pct_of_revenue
FROM rfm_segmented
GROUP BY segment
ORDER BY total_revenue_gbp DESC;


-- ============================================================
-- NEXT STEPS — Export results for Python and Power BI
-- ============================================================
--
-- Run each query individually and export to data/outputs/:
--
--   Query 3  (full scored + segmented table) -> rfm_scored.csv
--   Query 4  (segment profile summary)       -> rfm_segments.csv
--   Query 5  (segment x channel cross-tab)   -> rfm_segment_channel.csv
--   Query 6  (revenue contribution summary)  -> rfm_revenue_summary.csv
--
-- NOTE: Query 1 (RFM base summary) is for verification only
--       Query 2 (raw scores) is superseded by Query 3
--       Do not export queries 1 or 2 separately
--
-- NOTE: rfm_scored.csv has 14,505 rows — use the Python
--       export method (export_churn.py pattern) to avoid
--       the MySQL Workbench 1,000 row truncation limit
--
-- These CSV files are the inputs for:
--   04_rfm_segmentation.ipynb  (treemap, heatmap, bar charts)
--   Power BI dashboard Page 4  (Customer Segments)
-- ============================================================