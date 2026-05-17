-- ============================================================
-- Argos E-Commerce Marketing Analysis
-- FILE: 01_setup_and_base_tables.sql
-- DESCRIPTION: Creates the database, loads all 6 tables,
--              removes duplicates, adds derived columns,
--              and builds the 4 master analytical views
-- ============================================================


-- 1. Create the dedicated database for this project
CREATE DATABASE IF NOT EXISTS ms_ecommerce;

-- 2. Point all subsequent queries to this database
USE ms_ecommerce;

-- 3. Create the customers table
CREATE TABLE IF NOT EXISTS customers (
    customer_id         INT             PRIMARY KEY,
    name                VARCHAR(100),
    email               VARCHAR(150),
    country             VARCHAR(10),
    age                 INT,
    signup_date         DATE,
    marketing_opt_in    VARCHAR(10)
);

-- 4. Create the sessions table
CREATE TABLE IF NOT EXISTS sessions (
    session_id      INT             PRIMARY KEY,
    customer_id     INT,
    start_time      DATETIME,
    device          VARCHAR(20),
    source          VARCHAR(20),
    country         VARCHAR(10)
);

-- 5. Create the events table
CREATE TABLE IF NOT EXISTS events (
    event_id        INT             PRIMARY KEY,
    session_id      INT,
    timestamp       DATETIME,
    event_type      VARCHAR(20),
    product_id      INT,
    qty             FLOAT,
    cart_size       FLOAT,
    payment         VARCHAR(20),
    discount_pct    FLOAT,
    amount_gbp      FLOAT
);

-- 6. Create the orders table
CREATE TABLE IF NOT EXISTS orders (
    order_id        INT             PRIMARY KEY,
    customer_id     INT,
    order_time      DATETIME,
    payment_method  VARCHAR(20),
    discount_pct    INT,
    subtotal_gbp    FLOAT,
    total_gbp       FLOAT,
    country         VARCHAR(10),
    device          VARCHAR(20),
    source          VARCHAR(20)
);

-- 7. Create the order_items table
--    No primary key — duplicates handled in a later step
CREATE TABLE IF NOT EXISTS order_items (
    order_id        INT,
    product_id      INT,
    unit_price_gbp  FLOAT,
    quantity        INT,
    line_total_gbp  FLOAT
);

-- 8. Create the products table
CREATE TABLE IF NOT EXISTS products (
    product_id      INT             PRIMARY KEY,
    category        VARCHAR(50),
    name            VARCHAR(150),
    price_gbp       FLOAT,
    cost_gbp        FLOAT,
    margin_gbp      FLOAT
);

-- 9. Verify row counts after loading
--    Expected: customers(20,000) sessions(92,369) events(584,805)
--              orders(25,716) order_items(59,163) products(1,197)

SELECT 'customers'   AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'sessions'    AS table_name, COUNT(*) AS row_count FROM sessions
UNION ALL
SELECT 'events'      AS table_name, COUNT(*) AS row_count FROM events
UNION ALL
SELECT 'orders'      AS table_name, COUNT(*) AS row_count FROM orders
UNION ALL
SELECT 'order_items' AS table_name, COUNT(*) AS row_count FROM order_items
UNION ALL
SELECT 'products'    AS table_name, COUNT(*) AS row_count FROM products;


USE ms_ecommerce;

-- 10. Remove the 73 duplicate rows from order_items
--     We use ROW_NUMBER() to rank identical rows and keep only the first one
--     A new clean table called order_items_clean is created for all future queries
--     The raw order_items table is never touched again after this step

CREATE TABLE order_items_clean AS
SELECT
    order_id,
    product_id,
    unit_price_gbp,
    quantity,
    line_total_gbp
FROM (
    SELECT
        order_id,
        product_id,
        unit_price_gbp,
        quantity,
        line_total_gbp,

        -- Rank each row within a group of identical rows
        -- Identical means: same order_id, product_id, price, and quantity
        -- The first occurrence gets rank 1, the duplicate gets rank 2
        ROW_NUMBER() OVER (
            PARTITION BY order_id, product_id, unit_price_gbp, quantity
            ORDER BY order_id
        ) AS row_rank

    FROM order_items
) ranked_rows

-- Keep only the first occurrence of each group
-- This eliminates all 73 duplicates in one step
WHERE row_rank = 1;

-- 11. Verify the duplicate removal worked correctly
--     Expected: 59,090 rows (59,163 minus 73 duplicates)
SELECT COUNT(*) AS row_count FROM order_items_clean;

-- Temporarily disable safe update mode to allow bulk updates
SET SQL_SAFE_UPDATES = 0;

-- 12. Add derived columns to the orders table
ALTER TABLE orders
    ADD COLUMN order_month   VARCHAR(10),
    ADD COLUMN order_year    INT,
    ADD COLUMN order_quarter VARCHAR(10),
    ADD COLUMN is_discounted TINYINT(1);

-- Populate the new orders columns with calculated values
UPDATE orders SET
    order_month   = DATE_FORMAT(order_time, '%Y-%m-01'),
    order_year    = YEAR(order_time),
    order_quarter = CONCAT(YEAR(order_time), '-Q', QUARTER(order_time)),
    is_discounted = CASE WHEN discount_pct > 0 THEN 1 ELSE 0 END;

-- 13. Add derived columns to the customers table
ALTER TABLE customers
    ADD COLUMN signup_month   VARCHAR(10),
    ADD COLUMN signup_year    INT,
    ADD COLUMN country_region VARCHAR(20);

-- Populate the new customers columns with calculated values
UPDATE customers SET
    signup_month   = DATE_FORMAT(signup_date, '%Y-%m-01'),
    signup_year    = YEAR(signup_date),
    country_region = CASE
        WHEN country IN ('GB','DE','FR','IT','ES','NL') THEN 'Europe'
        WHEN country IN ('US','CA','MX')                THEN 'Americas'
        ELSE                                                 'Asia-Pacific'
    END;

-- 14. Add derived column to the sessions table
ALTER TABLE sessions
    ADD COLUMN session_month VARCHAR(10);

-- Populate the new sessions column with calculated values
UPDATE sessions SET
    session_month = DATE_FORMAT(start_time, '%Y-%m-01');

-- Re-enable safe update mode after bulk updates are done
SET SQL_SAFE_UPDATES = 1;

-- 15. Verify derived columns were added and populated correctly
--     Spot check: look at 3 sample rows from each table
SELECT order_id, order_time, order_month, order_year,
       order_quarter, is_discounted
FROM orders
LIMIT 3;

SELECT customer_id, signup_date, signup_month,
       signup_year, country_region
FROM customers
LIMIT 3;

SELECT session_id, start_time, session_month
FROM sessions
LIMIT 3;

USE ms_ecommerce;
-- ============================================================
-- 16. Build the 4 master analytical views
--     These views are created once and used by all downstream
--     analysis phases. A VIEW is a saved query that behaves
--     like a table — it always shows up-to-date data without
--     storing any duplicate data on disk
-- ============================================================

-- 16a. customer_master
--      One row per customer with all key attributes and
--      purchase summary metrics joined together
CREATE VIEW customer_master AS
SELECT
    c.customer_id,
    c.signup_date,
    c.country,
    c.country_region,
    c.marketing_opt_in,
    c.signup_month,
    c.signup_year,

    -- Purchase summary metrics from orders
    MIN(o.order_time)                                    AS first_order_date,
    MAX(o.order_time)                                    AS last_order_date,
    COUNT(DISTINCT o.order_id)                           AS total_orders,
    ROUND(SUM(o.total_gbp), 2)                           AS total_revenue_gbp,
    ROUND(AVG(o.total_gbp), 2)                           AS avg_order_value_gbp,

    -- Flag customers who bought more than once
    CASE WHEN COUNT(DISTINCT o.order_id) > 1
         THEN 1 ELSE 0 END                               AS is_repeat_buyer,

    -- How many days between signup and first purchase
    DATEDIFF(MIN(o.order_time), c.signup_date)           AS days_to_first_order,

    -- Acquisition channel: the source of the customer's first order
    first_order.source                                   AS acquisition_source,

    -- Acquisition device: the device used for the customer's first order
    first_order.device                                   AS acquisition_device

FROM customers c

-- Left join so customers with no orders are still included
LEFT JOIN orders o
    ON c.customer_id = o.customer_id

-- Subquery to find the source and device of each customer's first order
LEFT JOIN (
    SELECT customer_id, source, device
    FROM orders
    WHERE (customer_id, order_time) IN (
        SELECT customer_id, MIN(order_time)
        FROM orders
        GROUP BY customer_id
    )
) first_order
    ON c.customer_id = first_order.customer_id

GROUP BY
    c.customer_id,
    c.signup_date,
    c.country,
    c.country_region,
    c.marketing_opt_in,
    c.signup_month,
    c.signup_year,
    first_order.source,
    first_order.device;


-- 16b. cohort_base
--      One row per customer per order month
--      This is the direct input for the cohort retention matrix
CREATE VIEW cohort_base AS
SELECT
    o.customer_id,

    -- The month of the customer's very first order = their cohort
    DATE_FORMAT(MIN(o.order_time) OVER (
        PARTITION BY o.customer_id
    ), '%Y-%m-01')                          AS cohort_month,

    -- The month of each individual order
    DATE_FORMAT(o.order_time, '%Y-%m-01')   AS order_month,

    -- How many months after their first order this order happened
    -- 0 = acquisition month, 1 = one month later, etc.
    PERIOD_DIFF(
        DATE_FORMAT(o.order_time, '%Y%m'),
        DATE_FORMAT(MIN(o.order_time) OVER (
            PARTITION BY o.customer_id
        ), '%Y%m')
    )                                       AS period_number

FROM orders o;


-- 16c. funnel_base
--      One row per session with boolean flags for each funnel stage
--      This is the direct input for all funnel analysis queries
CREATE VIEW funnel_base AS
SELECT
    s.session_id,
    s.customer_id,
    s.source,
    s.device,
    s.country,
    s.start_time,
    s.session_month,

    -- 1 if this session had a page view event, 0 if not
    MAX(CASE WHEN e.event_type = 'page_view'   THEN 1 ELSE 0 END) AS has_pageview,

    -- 1 if this session had an add to cart event, 0 if not
    MAX(CASE WHEN e.event_type = 'add_to_cart' THEN 1 ELSE 0 END) AS has_atc,

    -- 1 if this session had a checkout event, 0 if not
    MAX(CASE WHEN e.event_type = 'checkout'    THEN 1 ELSE 0 END) AS has_checkout,

    -- 1 if this session had a purchase event, 0 if not
    MAX(CASE WHEN e.event_type = 'purchase'    THEN 1 ELSE 0 END) AS has_purchase

FROM sessions s

-- Left join so sessions with no events still appear with 0 flags
LEFT JOIN events e
    ON s.session_id = e.session_id

GROUP BY
    s.session_id,
    s.customer_id,
    s.source,
    s.device,
    s.country,
    s.start_time,
    s.session_month;


-- 16d. rfm_base
--      One row per purchasing customer with raw RFM values
--      This is the direct input for RFM scoring in Phase 5
CREATE VIEW rfm_base AS
SELECT
    customer_id,

    -- Recency: days since last purchase as of the analysis cutoff date
    -- Lower number = more recent = better
    DATEDIFF('2024-06-30', MAX(order_time))  AS recency_days,

    -- Frequency: total number of orders placed
    COUNT(DISTINCT order_id)                 AS frequency,

    -- Monetary: total amount spent in GBP
    ROUND(SUM(total_gbp), 2)                 AS monetary_gbp

FROM orders
GROUP BY customer_id;

-- 17. Spot check all 4 master analytical views
--     Verify each view returns correct data before moving forward

-- Check customer_master: should show one row per customer
-- with purchase summary and acquisition details
SELECT * FROM customer_master LIMIT 3;

-- Check cohort_base: should show one row per order
-- with cohort_month and period_number correctly calculated
SELECT * FROM cohort_base LIMIT 3;

-- Check funnel_base: should show one row per session
-- with 0/1 flags for each funnel stage
SELECT * FROM funnel_base LIMIT 3;

-- Check rfm_base: should show one row per customer
-- with recency_days, frequency, and monetary_gbp
SELECT * FROM rfm_base LIMIT 3;

-- ============================================================
-- 18. NEXT STEPS — Export views for Python and Power BI
-- ============================================================
--
-- Now that all 4 master analytical views are created, export the following as CSV files to data/outputs/ folder

-- Views to export:
--   SELECT * FROM customer_master  → customer_master.csv
--   SELECT * FROM cohort_base      → cohort_base.csv
--   SELECT * FROM funnel_base      → funnel_base.csv
--   SELECT * FROM rfm_base         → rfm_base.csv
--
-- Also export the following base tables:
--   SELECT * FROM orders           → orders.csv
--   SELECT * FROM order_items_clean → order_items_clean.csv
--   SELECT * FROM products         → products.csv
--   SELECT * FROM sessions         → sessions.csv
--
-- These CSV files are the complete input set for all Python notebooks and the Power BI dashboard
-- ============================================================

SELECT * FROM customer_master;
SELECT * FROM cohort_base;
SELECT * FROM funnel_base;
SELECT * FROM rfm_base;

SELECT * FROM orders;
SELECT * FROM order_items_clean;
SELECT * FROM products;
SELECT * FROM sessions;