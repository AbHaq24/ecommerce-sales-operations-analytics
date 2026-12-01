-- 02_Data_Validation_And_Grain_Checks.sql
-- Check primary keys, orphan records, NULLs by order status, and table grain.

USE OlistAnalytics;
GO

-- 1. Check row counts vs distinct keys
SELECT 'orders (order_id)' AS table_key, COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_keys FROM staging.orders
UNION ALL
SELECT 'customers (customer_id)', COUNT(*), COUNT(DISTINCT customer_id) FROM staging.customers
UNION ALL
SELECT 'customers (customer_unique_id)', COUNT(*), COUNT(DISTINCT customer_unique_id) FROM staging.customers
UNION ALL
SELECT 'products (product_id)', COUNT(*), COUNT(DISTINCT product_id) FROM staging.products
UNION ALL
SELECT 'sellers (seller_id)', COUNT(*), COUNT(DISTINCT seller_id) FROM staging.sellers
UNION ALL
SELECT 'reviews (review_id)', COUNT(*), COUNT(DISTINCT review_id) FROM staging.reviews;
GO

-- 2. Check for orphan records across relationships
SELECT 'Orders without Customer' AS check_name, COUNT(*) AS missing_count
FROM staging.orders o
LEFT JOIN staging.customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'Order Items without Order', COUNT(*)
FROM staging.order_items oi
LEFT JOIN staging.orders o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'Order Items without Product', COUNT(*)
FROM staging.order_items oi
LEFT JOIN staging.products p ON oi.product_id = p.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'Order Items without Seller', COUNT(*)
FROM staging.order_items oi
LEFT JOIN staging.sellers s ON oi.seller_id = s.seller_id
WHERE s.seller_id IS NULL
UNION ALL
SELECT 'Orders without Items', COUNT(*)
FROM staging.orders o
LEFT JOIN staging.order_items oi ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL;
GO

-- 3. Check missing dates by order status
SELECT
    order_status,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS missing_approved_date,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivery_date
FROM staging.orders
GROUP BY order_status
ORDER BY total_orders DESC;
GO

-- 4. Data grain check: why joining orders + order_items + payments directly inflates revenue
-- True totals from each table separately
SELECT
    (SELECT ROUND(SUM(payment_value), 2) FROM staging.payments) AS true_total_payments,
    (SELECT ROUND(SUM(price + freight_value), 2) FROM staging.order_items) AS true_total_gmv;

-- Naive direct join (multiplies rows and inflates totals)
SELECT
    COUNT(*) AS joined_rows,
    ROUND(SUM(p.payment_value), 2) AS inflated_payments,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS inflated_gmv
FROM staging.orders o
JOIN staging.order_items oi ON o.order_id = oi.order_id
JOIN staging.payments p ON o.order_id = p.order_id;

-- Correct way: aggregate items and payments to order_id first using CTEs
WITH item_totals AS (
    SELECT order_id, SUM(price + freight_value) AS order_gmv
    FROM staging.order_items
    GROUP BY order_id
),
payment_totals AS (
    SELECT order_id, SUM(payment_value) AS order_payment
    FROM staging.payments
    GROUP BY order_id
)
SELECT
    COUNT(*) AS matched_orders,
    ROUND(SUM(pt.order_payment), 2) AS accurate_payments,
    ROUND(SUM(it.order_gmv), 2) AS accurate_gmv
FROM staging.orders o
JOIN item_totals it ON o.order_id = it.order_id
JOIN payment_totals pt ON o.order_id = pt.order_id;
GO
