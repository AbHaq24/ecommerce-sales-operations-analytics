-- 03_Sales_And_Revenue_Analysis.sql
-- Analyze overall sales KPIs, order status breakdown, monthly revenue growth, and payment methods.

USE OlistAnalytics;
GO

-- 1. Overall sales summary for delivered orders
WITH item_totals AS (
    SELECT
        order_id,
        COUNT(*) AS item_count,
        SUM(price) AS items_price,
        SUM(freight_value) AS freight_total
    FROM staging.order_items
    GROUP BY order_id
),
payment_totals AS (
    SELECT
        order_id,
        SUM(payment_value) AS payment_total
    FROM staging.payments
    GROUP BY order_id
)
SELECT
    COUNT(o.order_id) AS delivered_orders,
    SUM(it.item_count) AS total_items_sold,
    ROUND(SUM(pt.payment_total), 2) AS total_revenue,
    ROUND(SUM(it.items_price), 2) AS product_sales,
    ROUND(SUM(it.freight_total), 2) AS freight_charges,
    ROUND(AVG(pt.payment_total), 2) AS avg_order_value,
    ROUND(AVG(it.item_count * 1.0), 2) AS avg_items_per_order
FROM staging.orders o
JOIN item_totals it ON o.order_id = it.order_id
JOIN payment_totals pt ON o.order_id = pt.order_id
WHERE o.order_status = 'delivered';
GO

-- 2. Order status breakdown
SELECT
    order_status,
    COUNT(*) AS order_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM staging.orders), 2) AS pct_of_orders
FROM staging.orders
GROUP BY order_status
ORDER BY order_count DESC;
GO

-- 3. Monthly revenue trend and Month-over-Month (MoM) growth for delivered orders
WITH order_payments AS (
    SELECT order_id, SUM(payment_value) AS order_revenue
    FROM staging.payments
    GROUP BY order_id
),
monthly_sales AS (
    SELECT
        YEAR(o.order_purchase_timestamp) AS order_year,
        MONTH(o.order_purchase_timestamp) AS order_month,
        COUNT(o.order_id) AS total_orders,
        ROUND(SUM(op.order_revenue), 2) AS monthly_revenue,
        ROUND(AVG(op.order_revenue), 2) AS monthly_aov
    FROM staging.orders o
    JOIN order_payments op ON o.order_id = op.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY YEAR(o.order_purchase_timestamp), MONTH(o.order_purchase_timestamp)
)
SELECT
    order_year,
    order_month,
    total_orders,
    monthly_revenue,
    monthly_aov,
    LAG(monthly_revenue) OVER (ORDER BY order_year, order_month) AS prev_month_revenue,
    ROUND(
        (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY order_year, order_month)) * 100.0
        / NULLIF(LAG(monthly_revenue) OVER (ORDER BY order_year, order_month), 0),
    2) AS mom_growth_pct
FROM monthly_sales
ORDER BY order_year, order_month;
GO

-- 4. Payment method and installment breakdown
SELECT
    payment_type,
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT order_id) AS unique_orders,
    ROUND(SUM(payment_value), 2) AS total_payment_value,
    ROUND(SUM(payment_value) * 100.0 / (SELECT SUM(payment_value) FROM staging.payments), 2) AS revenue_share_pct,
    ROUND(AVG(payment_value), 2) AS avg_payment_value,
    ROUND(AVG(payment_installments * 1.0), 2) AS avg_installments
FROM staging.payments
GROUP BY payment_type
ORDER BY total_payment_value DESC;
GO
