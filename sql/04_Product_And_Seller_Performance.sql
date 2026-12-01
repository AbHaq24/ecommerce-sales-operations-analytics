-- 04_Product_And_Seller_Performance.sql
-- Analyze top/bottom product categories, freight burden, top sellers, and state demand vs supply.

USE OlistAnalytics;
GO

-- 1. Top 10 product categories by sales (delivered orders)
SELECT TOP 10
    RANK() OVER (ORDER BY SUM(oi.price) DESC) AS sales_rank,
    p.product_category_name_english AS category,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    COUNT(*) AS items_sold,
    ROUND(SUM(oi.price), 2) AS product_sales,
    ROUND(AVG(oi.price), 2) AS avg_item_price,
    ROUND(SUM(oi.freight_value) * 100.0 / NULLIF(SUM(oi.price), 0), 2) AS freight_to_price_pct
FROM staging.order_items oi
JOIN staging.orders o ON oi.order_id = o.order_id
JOIN staging.products p ON oi.product_id = p.product_id
WHERE o.order_status = 'delivered'
GROUP BY p.product_category_name_english
ORDER BY product_sales DESC;
GO

-- 2. Bottom 10 product categories by sales (excluding Unknown)
SELECT TOP 10
    RANK() OVER (ORDER BY SUM(oi.price) ASC) AS low_rank,
    p.product_category_name_english AS category,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    COUNT(*) AS items_sold,
    ROUND(SUM(oi.price), 2) AS product_sales
FROM staging.order_items oi
JOIN staging.orders o ON oi.order_id = o.order_id
JOIN staging.products p ON oi.product_id = p.product_id
WHERE o.order_status = 'delivered'
  AND p.product_category_name_english <> 'Unknown'
GROUP BY p.product_category_name_english
ORDER BY product_sales ASC;
GO

-- 3. Top 10 sellers by product sales (delivered orders)
SELECT TOP 10
    RANK() OVER (ORDER BY SUM(oi.price) DESC) AS seller_rank,
    s.seller_id,
    s.seller_state,
    s.seller_city,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    COUNT(*) AS items_sold,
    ROUND(SUM(oi.price), 2) AS product_sales,
    ROUND(AVG(oi.price), 2) AS avg_item_price
FROM staging.order_items oi
JOIN staging.orders o ON oi.order_id = o.order_id
JOIN staging.sellers s ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_state, s.seller_city
ORDER BY product_sales DESC;
GO

-- 4. Top 10 customer states: order demand vs local seller count
WITH state_demand AS (
    SELECT
        c.customer_state AS state_code,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(oi.price), 2) AS product_sales
    FROM staging.orders o
    JOIN staging.customers c ON o.customer_id = c.customer_id
    JOIN staging.order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_state
),
state_sellers AS (
    SELECT seller_state AS state_code, COUNT(*) AS seller_count
    FROM staging.sellers
    GROUP BY seller_state
)
SELECT TOP 10
    d.state_code,
    d.total_orders,
    d.product_sales,
    ISNULL(s.seller_count, 0) AS seller_count
FROM state_demand d
LEFT JOIN state_sellers s ON d.state_code = s.state_code
ORDER BY d.product_sales DESC;
GO
