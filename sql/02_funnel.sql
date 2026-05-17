-- ============================================================
-- Argos E-Commerce Marketing Analysis
-- FILE: 02_funnel.sql
-- DESCRIPTION: Funnel analysis — measures how customers move
--              through the purchase journey from session start
--              to completed purchase, and identifies where
--              the biggest drop-offs occur
-- DEPENDS ON:  01_setup_and_base_tables.sql (funnel_base view,
--              sessions table must exist)
-- ============================================================

USE ms_ecommerce;


-- ============================================================
-- SECTION 1: OVERALL FUNNEL CONVERSION RATES
-- The baseline — how does the full population of sessions
-- convert at each stage of the purchase funnel?
-- ============================================================

-- 1. Overall funnel — session counts and conversion rates at each stage
--    This is the single most important query in funnel analysis
--    Every subsequent query segments this same funnel by a dimension

SELECT

    -- Total sessions is our starting denominator for all CVR calculations
    COUNT(*)                                                        AS total_sessions,

    -- Stage 1: Sessions where the user viewed at least one page
    SUM(has_pageview)                                               AS pageview_sessions,

    -- Stage 2: Sessions where the user added at least one item to cart
    SUM(has_atc)                                                    AS atc_sessions,

    -- Stage 3: Sessions where the user reached the checkout step
    SUM(has_checkout)                                               AS checkout_sessions,

    -- Stage 4: Sessions that resulted in a completed purchase
    SUM(has_purchase)                                               AS purchase_sessions,

    -- Step CVR 1: What % of all sessions had a page view?
    ROUND(SUM(has_pageview)  / COUNT(*) * 100, 2)                   AS pageview_cvr_pct,

    -- Step CVR 2: What % of all sessions added to cart?
    ROUND(SUM(has_atc)       / COUNT(*) * 100, 2)                   AS atc_cvr_pct,

    -- Step CVR 3: What % of all sessions reached checkout?
    ROUND(SUM(has_checkout)  / COUNT(*) * 100, 2)                   AS checkout_cvr_pct,

    -- Overall CVR: What % of all sessions completed a purchase?
    -- This is the headline metric for the entire funnel
    ROUND(SUM(has_purchase)  / COUNT(*) * 100, 2)                   AS overall_cvr_pct,

    -- Cart abandonment: sessions that added to cart but did NOT purchase
    -- This is the highest-value drop-off to fix in e-commerce
    ROUND((SUM(has_atc) - SUM(has_purchase)) /
           NULLIF(SUM(has_atc), 0) * 100, 2)                        AS cart_abandonment_pct,

    -- Checkout abandonment: sessions that reached checkout but did NOT purchase
    -- These users had the highest intent — losing them is the most costly
    ROUND((SUM(has_checkout) - SUM(has_purchase)) /
           NULLIF(SUM(has_checkout), 0) * 100, 2)                   AS checkout_abandonment_pct

FROM funnel_base;


-- ============================================================
-- SECTION 2: FUNNEL SEGMENTED BY DEVICE
-- Does the funnel perform differently on mobile vs desktop vs tablet?
-- Mobile typically has higher browse volume but lower purchase CVR
-- ============================================================

-- 2. Funnel conversion rates broken down by device type
SELECT

    device,
    COUNT(*)                                                        AS total_sessions,
    SUM(has_pageview)                                               AS pageview_sessions,
    SUM(has_atc)                                                    AS atc_sessions,
    SUM(has_checkout)                                               AS checkout_sessions,
    SUM(has_purchase)                                               AS purchase_sessions,

    -- Overall CVR per device — the key comparison metric
    ROUND(SUM(has_purchase)  / COUNT(*) * 100, 2)                   AS overall_cvr_pct,

    -- Step-level CVRs to pinpoint exactly where mobile loses vs desktop
    ROUND(SUM(has_atc)       / COUNT(*) * 100, 2)                   AS atc_cvr_pct,
    ROUND(SUM(has_checkout)  / COUNT(*) * 100, 2)                   AS checkout_cvr_pct,

    -- Cart abandonment by device
    ROUND((SUM(has_atc) - SUM(has_purchase)) /
           NULLIF(SUM(has_atc), 0) * 100, 2)                        AS cart_abandonment_pct,

    -- Checkout abandonment by device
    ROUND((SUM(has_checkout) - SUM(has_purchase)) /
           NULLIF(SUM(has_checkout), 0) * 100, 2)                   AS checkout_abandonment_pct

FROM funnel_base
GROUP BY device
ORDER BY overall_cvr_pct DESC;


-- ============================================================
-- SECTION 3: FUNNEL SEGMENTED BY ACQUISITION SOURCE
-- Does traffic from paid ads convert differently than organic?
-- Email traffic typically has the highest purchase intent
-- ============================================================

-- 3. Funnel conversion rates broken down by acquisition source
SELECT

    source,
    COUNT(*)                                                        AS total_sessions,
    SUM(has_pageview)                                               AS pageview_sessions,
    SUM(has_atc)                                                    AS atc_sessions,
    SUM(has_checkout)                                               AS checkout_sessions,
    SUM(has_purchase)                                               AS purchase_sessions,

    -- Overall CVR per source — which channel brings the most converting traffic?
    ROUND(SUM(has_purchase)  / COUNT(*) * 100, 2)                   AS overall_cvr_pct,

    -- Step CVRs to see where each source loses users
    ROUND(SUM(has_atc)       / COUNT(*) * 100, 2)                   AS atc_cvr_pct,
    ROUND(SUM(has_checkout)  / COUNT(*) * 100, 2)                   AS checkout_cvr_pct,

    -- Abandonment rates by source
    ROUND((SUM(has_atc) - SUM(has_purchase)) /
           NULLIF(SUM(has_atc), 0) * 100, 2)                        AS cart_abandonment_pct,
    ROUND((SUM(has_checkout) - SUM(has_purchase)) /
           NULLIF(SUM(has_checkout), 0) * 100, 2)                   AS checkout_abandonment_pct

FROM funnel_base
GROUP BY source
ORDER BY overall_cvr_pct DESC;


-- ============================================================
-- SECTION 4: CART AND CHECKOUT ABANDONMENT DEEP DIVE
-- Abandonment is where revenue is being lost right now
-- Breaking it down by device AND source shows the exact
-- combination that needs the most urgent attention
-- ============================================================

-- 4. Cart abandonment broken down by device and source combined
--    Identifies which device + source combination loses the most users
SELECT

    device,
    source,

    -- Total sessions that reached the cart
    SUM(has_atc)                                                    AS sessions_reached_cart,

    -- Sessions that added to cart but never purchased
    SUM(has_atc) - SUM(has_purchase)                                AS cart_abandoned_sessions,

    -- Cart abandonment rate for this device + source combination
    ROUND((SUM(has_atc) - SUM(has_purchase)) /
           NULLIF(SUM(has_atc), 0) * 100, 2)                        AS cart_abandonment_pct,

    -- Checkout abandonment rate for this device + source combination
    ROUND((SUM(has_checkout) - SUM(has_purchase)) /
           NULLIF(SUM(has_checkout), 0) * 100, 2)                   AS checkout_abandonment_pct

FROM funnel_base

-- Only include rows where the user actually reached the cart
-- No point calculating abandonment for sessions that never added anything
WHERE has_atc = 1

GROUP BY device, source

-- Sort by cart abandonment rate descending — worst performers first
ORDER BY cart_abandonment_pct DESC;


-- ============================================================
-- SECTION 5: MONTHLY FUNNEL CVR TREND
-- Has conversion performance improved or degraded over time?
-- Plotted as a line chart in Python with a moving average
-- ============================================================

-- 5. Month-by-month overall CVR trend from Jan 2020 to Jun 2024
SELECT

    -- Group sessions by the month they started
    session_month,

    COUNT(*)                                                        AS total_sessions,
    SUM(has_purchase)                                               AS purchase_sessions,

    -- Monthly overall CVR — this is the Y-axis value for the trend chart
    ROUND(SUM(has_purchase) / COUNT(*) * 100, 2)                    AS overall_cvr_pct,

    -- Monthly cart abandonment trend
    ROUND((SUM(has_atc) - SUM(has_purchase)) /
           NULLIF(SUM(has_atc), 0) * 100, 2)                        AS cart_abandonment_pct

FROM funnel_base
GROUP BY session_month

-- Sort chronologically so the line chart displays correctly
ORDER BY session_month ASC;

-- ============================================================
-- NEXT STEPS — Export results for Python and Power BI
-- ============================================================
--
-- Run each query individually and export the result to
-- data/outputs/ using the Export button in the Result Grid:
--
--   Query 1  (overall funnel)         -> funnel_overall.csv
--   Query 2  (funnel by device)       -> funnel_by_device.csv
--   Query 3  (funnel by source)       -> funnel_by_source.csv
--   Query 4  (abandonment deep dive)  -> abandonment_summary.csv
--   Query 5  (monthly CVR trend)      -> monthly_cvr.csv
--
-- NOTE: A combined UNION ALL export query was removed from
--       this file due to MySQL connection timeout on large
--       funnel_base scans. The 5 separate CSV files above
--       are combined and reshaped in the Python notebook.
--
-- These 5 CSV files are the inputs for:
--   02_funnel_analysis.ipynb  (charts and visualisations)
--   Power BI dashboard Page 2 (Funnel & Conversion)
-- ============================================================
