-- 01_Database_Setup_And_Import.sql
-- Create staging tables and import the remaining 7 cleaned CSVs into OlistAnalytics.
-- Note: staging.orders (99,441 rows) was already imported using SSMS Import Wizard.

USE OlistAnalytics;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'staging')
    EXEC('CREATE SCHEMA staging');
GO

-- Create staging tables
DROP TABLE IF EXISTS staging.order_items;
CREATE TABLE staging.order_items (
    order_id            NVARCHAR(50)   NOT NULL,
    order_item_id       INT            NOT NULL,
    product_id          NVARCHAR(50)   NOT NULL,
    seller_id           NVARCHAR(50)   NOT NULL,
    shipping_limit_date DATETIME2      NOT NULL,
    price               DECIMAL(10, 2) NOT NULL,
    freight_value       DECIMAL(10, 2) NOT NULL
);

DROP TABLE IF EXISTS staging.customers;
CREATE TABLE staging.customers (
    customer_id              NVARCHAR(50)  NOT NULL,
    customer_unique_id       NVARCHAR(50)  NOT NULL,
    customer_zip_code_prefix NVARCHAR(10)  NOT NULL,
    customer_city            NVARCHAR(100) NOT NULL,
    customer_state           NVARCHAR(5)   NOT NULL
);

DROP TABLE IF EXISTS staging.products;
CREATE TABLE staging.products (
    product_id                    NVARCHAR(50)   NOT NULL,
    product_category_name         NVARCHAR(100)  NOT NULL,
    product_name_lenght           DECIMAL(10, 2) NULL,
    product_description_lenght    DECIMAL(10, 2) NULL,
    product_photos_qty            DECIMAL(10, 2) NULL,
    product_weight_g              DECIMAL(10, 2) NULL,
    product_length_cm             DECIMAL(10, 2) NULL,
    product_height_cm             DECIMAL(10, 2) NULL,
    product_width_cm              DECIMAL(10, 2) NULL,
    product_category_name_english NVARCHAR(100)  NOT NULL
);

DROP TABLE IF EXISTS staging.sellers;
CREATE TABLE staging.sellers (
    seller_id              NVARCHAR(50)  NOT NULL,
    seller_zip_code_prefix NVARCHAR(10)  NOT NULL,
    seller_city            NVARCHAR(100) NOT NULL,
    seller_state           NVARCHAR(5)   NOT NULL
);

DROP TABLE IF EXISTS staging.payments;
CREATE TABLE staging.payments (
    order_id             NVARCHAR(50)   NOT NULL,
    payment_sequential   INT            NOT NULL,
    payment_type         NVARCHAR(30)   NOT NULL,
    payment_installments INT            NOT NULL,
    payment_value        DECIMAL(10, 2) NOT NULL
);

DROP TABLE IF EXISTS staging.reviews;
CREATE TABLE staging.reviews (
    review_id               NVARCHAR(50)  NOT NULL,
    order_id                NVARCHAR(50)  NOT NULL,
    review_score            INT           NOT NULL,
    review_comment_title    NVARCHAR(100) NULL,
    review_comment_message  NVARCHAR(500) NULL,
    review_creation_date    DATETIME2     NOT NULL,
    review_answer_timestamp DATETIME2     NOT NULL
);

DROP TABLE IF EXISTS staging.category_translation;
CREATE TABLE staging.category_translation (
    product_category_name         NVARCHAR(100) NOT NULL,
    product_category_name_english NVARCHAR(100) NOT NULL
);
GO

-- Bulk insert cleaned CSV files
BULK INSERT staging.order_items
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\order_items_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.customers
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\customers_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.products
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\products_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.sellers
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\sellers_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.payments
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\payments_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.reviews
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\reviews_clean.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);

BULK INSERT staging.category_translation
FROM 'E:\Praxis PGDDS\D.A\E-commerce\data\processed\category_translation.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', CODEPAGE = '65001', TABLOCK);
GO

-- Check row counts for all 8 tables
SELECT 'orders' AS table_name, COUNT(*) AS total_rows FROM staging.orders
UNION ALL
SELECT 'order_items', COUNT(*) FROM staging.order_items
UNION ALL
SELECT 'customers', COUNT(*) FROM staging.customers
UNION ALL
SELECT 'products', COUNT(*) FROM staging.products
UNION ALL
SELECT 'sellers', COUNT(*) FROM staging.sellers
UNION ALL
SELECT 'payments', COUNT(*) FROM staging.payments
UNION ALL
SELECT 'reviews', COUNT(*) FROM staging.reviews
UNION ALL
SELECT 'category_translation', COUNT(*) FROM staging.category_translation;
GO
