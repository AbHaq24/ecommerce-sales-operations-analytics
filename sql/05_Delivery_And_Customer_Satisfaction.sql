-- 05_Delivery_And_Customer_Satisfaction.sql
-- Analyze on-time vs late delivery rates, state-level delivery speed, and review score impact.

USE OlistAnalytics;
GO

-- 1. Overall delivery performance (delivered orders with delivery date)
SELECT
    COUNT(*) AS total_delivered_orders,
    SUM(CASE WHEN CAST(order_delivered_customer_date AS DATE) <= order_estimated_delivery_date THEN 1 ELSE 0 END) AS on_time_orders,
    SUM(CASE WHEN CAST(order_delivered_customer_date AS DATE) > order_estimated_delivery_date THEN 1 ELSE 0 END) AS late_orders,
    ROUND(SUM(CASE WHEN CAST(order_delivered_customer_date AS DATE) <= order_estimated_delivery_date THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS on_time_pct,
    ROUND(SUM(CASE WHEN CAST(order_delivered_customer_date AS DATE) > order_estimated_delivery_date THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS late_pct,
    ROUND(AVG(DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) * 1.0), 2) AS avg_actual_days,
    ROUND(AVG(DATEDIFF(DAY, order_purchase_timestamp, order_estimated_delivery_date) * 1.0), 2) AS avg_estimated_days
FROM staging.orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;
GO

-- 2. How delivery delays affect customer review scores
WITH order_reviews AS (
    SELECT order_id, AVG(review_score * 1.0) AS avg_review_score
    FROM staging.reviews
    GROUP BY order_id
),
delivery_status AS (
    SELECT
        o.order_id,
        r.avg_review_score,
        CASE
            WHEN CAST(o.order_delivered_customer_date AS DATE) <= o.order_estimated_delivery_date THEN '1. On-Time / Early'
            WHEN DATEDIFF(DAY, o.order_estimated_delivery_date, CAST(o.order_delivered_customer_date AS DATE)) <= 3 THEN '2. 1-3 Days Late'
            WHEN DATEDIFF(DAY, o.order_estimated_delivery_date, CAST(o.order_delivered_customer_date AS DATE)) <= 7 THEN '3. 4-7 Days Late'
            ELSE '4. 8+ Days Late'
        END AS delivery_bucket
    FROM staging.orders o
    JOIN order_reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    delivery_bucket,
    COUNT(*) AS order_count,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score
FROM delivery_status
GROUP BY delivery_bucket
ORDER BY delivery_bucket;
GO

-- 3. Delivery speed and late rate for top 10 states
SELECT TOP 10
    c.customer_state AS state_code,
    COUNT(*) AS delivered_orders,
    ROUND(AVG(DATEDIFF(DAY, o.order_purchase_timestamp, o.order_delivered_customer_date) * 1.0), 2) AS avg_delivery_days,
    ROUND(SUM(CASE WHEN CAST(o.order_delivered_customer_date AS DATE) > o.order_estimated_delivery_date THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS late_delivery_pct
FROM staging.orders o
JOIN staging.customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY delivered_orders DESC;
GO

-- 4. Overall review score distribution (1 to 5 stars)
SELECT
    review_score,
    COUNT(*) AS review_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM staging.reviews), 2) AS pct_of_reviews
FROM staging.reviews
GROUP BY review_score
ORDER BY review_score DESC;
GO
