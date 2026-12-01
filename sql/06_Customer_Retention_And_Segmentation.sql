-- 06_Customer_Retention_And_Segmentation.sql
-- Measure repeat buyers using customer_unique_id and group customers into simple RFM segments.

USE OlistAnalytics;
GO

-- 1. One-time vs repeat buyers (delivered orders)
WITH order_payments AS (
    SELECT order_id, SUM(payment_value) AS order_spend
    FROM staging.payments
    GROUP BY order_id
),
customer_summary AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(op.order_spend) AS total_spend
    FROM staging.orders o
    JOIN staging.customers c ON o.customer_id = c.customer_id
    JOIN order_payments op ON o.order_id = op.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    CASE WHEN order_count = 1 THEN 'One-Time Buyer' ELSE 'Repeat Buyer (2+ Orders)' END AS buyer_type,
    COUNT(*) AS customer_count,
    ROUND(SUM(total_spend), 2) AS total_revenue,
    ROUND(AVG(total_spend), 2) AS avg_customer_ltv
FROM customer_summary
GROUP BY CASE WHEN order_count = 1 THEN 'One-Time Buyer' ELSE 'Repeat Buyer (2+ Orders)' END
ORDER BY customer_count DESC;
GO

-- 2. Order frequency distribution
WITH customer_freq AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS order_count
    FROM staging.orders o
    JOIN staging.customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN order_count >= 4 THEN '4+ Orders'
        ELSE CAST(order_count AS VARCHAR(10)) + ' Order(s)'
    END AS frequency_bucket,
    COUNT(*) AS customer_count
FROM customer_freq
GROUP BY CASE
    WHEN order_count >= 4 THEN '4+ Orders'
    ELSE CAST(order_count AS VARCHAR(10)) + ' Order(s)'
END
ORDER BY MIN(order_count);
GO

-- 3. Simple RFM customer segmentation (Recency, Frequency, Monetary)
WITH order_payments AS (
    SELECT order_id, SUM(payment_value) AS order_spend
    FROM staging.payments
    GROUP BY order_id
),
customer_rfm AS (
    SELECT
        c.customer_unique_id,
        DATEDIFF(DAY, MAX(o.order_purchase_timestamp), (SELECT MAX(order_purchase_timestamp) FROM staging.orders WHERE order_status = 'delivered')) AS recency_days,
        COUNT(DISTINCT o.order_id) AS frequency,
        SUM(op.order_spend) AS monetary
    FROM staging.orders o
    JOIN staging.customers c ON o.customer_id = c.customer_id
    JOIN order_payments op ON o.order_id = op.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN frequency >= 2 THEN '1. Repeat Loyal'
        WHEN recency_days <= 180 AND monetary >= 150 THEN '2. Recent High-Value'
        WHEN recency_days <= 180 THEN '3. Recent Standard'
        ELSE '4. Dormant / At-Risk'
    END AS customer_segment,
    COUNT(*) AS customer_count,
    ROUND(SUM(monetary), 2) AS total_revenue,
    ROUND(AVG(monetary), 2) AS avg_spend,
    ROUND(AVG(recency_days * 1.0), 1) AS avg_recency_days
FROM customer_rfm
GROUP BY CASE
    WHEN frequency >= 2 THEN '1. Repeat Loyal'
    WHEN recency_days <= 180 AND monetary >= 150 THEN '2. Recent High-Value'
    WHEN recency_days <= 180 THEN '3. Recent Standard'
    ELSE '4. Dormant / At-Risk'
END
ORDER BY customer_segment;
GO
