# Olist E-Commerce Marketplace Analysis — Step-by-Step Project Reference Guide

> **Purpose of this document:** A living, end-to-end reference guide updated after each SQL step so you can quickly review *what* we did, *why* we did it, *what numbers/insights* came out, and *how to explain it* in a Data Analyst interview.

---

## Project Overview (Interview Pitch)
- **Business Problem:** Olist (a Brazilian e-commerce marketplace) wants to evaluate its marketplace performance across **sales & revenue, product categories, seller performance, delivery reliability, customer satisfaction, and repeat-purchase retention** to identify growth opportunities and operational bottlenecks.
- **Tech Stack & Workflow:**
  1. **Python (Pandas):** Data understanding, missing-value handling, datetime conversion, category English translation, and exporting 8 clean CSVs (`data/processed/`).
  2. **SQL Server (`OlistAnalytics` on `.\SQLEXPRESS`):** Staging data ingestion, data-grain & relationship validation, intermediate business analysis queries, and BI-ready `analytics` views.
  3. **Tableau / Power BI & Excel:** Interactive executive dashboards and supporting deep-dive reports connected to the SQL `analytics` views.

---

## Step 1: Database Setup & Importing All 8 Cleaned Datasets
**Script:** [`sql/01_Database_Setup_And_Import.sql`](../sql/01_Database_Setup_And_Import.sql)  
**Status:** Completed & Verified

### What Was Done
1. Connected to the `OlistAnalytics` database on `.\SQLEXPRESS` and ensured the `staging` schema exists (keeping raw/staging data separated from future `analytics` views).
2. Preserved `staging.orders` (which was already imported via SSMS Import Wizard with 99,441 rows and `NULL`s enabled for delivery/approval timestamps).
3. Created and bulk-loaded the remaining **7 staging tables** from `data/processed/` using `BULK INSERT` with `FORMAT = 'CSV'`, `FIELDQUOTE = '"'`, and `CODEPAGE = '65001'` (UTF-8).

### Verified Table Row Counts
| Table | Source CSV | Rows Loaded | Grain (What 1 Row Represents) |
| :--- | :--- | ---: | :--- |
| `staging.orders` | `orders_clean.csv` | 99,441 | 1 unique order |
| `staging.order_items` | `order_items_clean.csv` | 112,650 | 1 item within an order |
| `staging.customers` | `customers_clean.csv` | 99,441 | 1 order-level customer record |
| `staging.products` | `products_clean.csv` | 32,951 | 1 unique product |
| `staging.sellers` | `sellers_clean.csv` | 3,095 | 1 unique seller |
| `staging.payments` | `payments_clean.csv` | 103,886 | 1 payment transaction for an order |
| `staging.reviews` | `reviews_clean.csv` | 99,224 | 1 customer review record |
| `staging.category_translation` | `category_translation.csv` | 71 | 1 Portuguese-to-English category mapping |

### Key Technical Details & Interview Talking Points
- **Why use a `staging` schema?**  
  Separating raw/cleaned imports (`staging.*`) from reporting views (`analytics.*`) is a standard data-engineering/analytics best practice—it keeps source tables untouched and makes transformations reproducible.
- **Handling CSV/Data Type Gotchas during Import:**
  - `products_clean.csv` had nullable numeric columns exported by Pandas as floats (e.g., `40.0`), so we typed them as `DECIMAL(10, 2) NULL` instead of `INT` to prevent bulk-load conversion failures.
  - `reviews_clean.csv` contains Portuguese text with accents, commas, and multi-line comments; using `FORMAT = 'CSV'`, `FIELDQUOTE = '"'`, and `CODEPAGE = '65001'` ensured all 99,224 rows loaded cleanly without column shifting.
- **Why `geolocation` was excluded:**  
  Customer and seller tables already contain `city` and `state` for geographic analysis, so excluding the 61 MB geolocation file kept Version 1 fast and focused.

---

## Step 2: Data Validation, Relationships & Data-Grain Checks
**Script:** [`sql/02_Data_Validation_And_Grain_Checks.sql`](../sql/02_Data_Validation_And_Grain_Checks.sql)  
**Status:** Completed & Verified

### What Was Done & Key Findings
1. **Key Uniqueness:**
   - `orders (order_id)`, `customers (customer_id)`, `products (product_id)`, and `sellers (seller_id)` have **0 duplicates**.
   - `customers (customer_unique_id)` has **96,096** distinct values out of 99,441 rows (**3,345** repeat-order records), confirming we must use `customer_unique_id` for repeat-customer analysis.
   - `reviews (review_id)` has **98,410** distinct IDs out of 99,224 rows (814 rows share a `review_id` across orders).
2. **Foreign-Key Integrity:**
   - **0 orphan records** across `orders → customers`, `order_items → orders`, `order_items → products`, and `order_items → sellers`.
   - **775 orders** have no rows in `order_items` (mostly `unavailable` and `canceled` orders).
3. **Meaningful NULLs (`order_status` vs. Dates):**
   - **96,478** orders are `delivered` (97.0%).
   - Missing `order_delivered_customer_date` values belong to non-delivered statuses (`shipped`: 1,107; `canceled`: 619; `unavailable`: 609; `invoiced`: 314; `processing`: 301), proving those `NULL`s are valid business states rather than dirty data.
4. **Data Grain Check (Crucial Interview Finding):**
   - **True Total Payments (`staging.payments`):** `R$ 16,008,872.12`
   - **True Item GMV (`staging.order_items` price + freight):** `R$ 15,843,553.24`
   - **Naive Direct Join (`orders + order_items + payments`):** Multiplies rows to 117,601 and **inflates Payments to `R$ 20,308,134.71`** (~27% overstatement!).
   - **Correct Fix (CTEs at `order_id` grain):** Aggregating `order_items` and `payments` separately by `order_id` before joining yields accurate order-level totals (`R$ 15,846,280.17` payments and `R$ 15,843,409.78` GMV across the 98,665 orders that have both items and payments).

### How to Explain Step 2 in an Interview
> *"Before writing KPI queries, I validated primary keys, foreign keys, and table grain. I noticed an order can have multiple items and multiple payment installments. Joining `orders`, `order_items`, and `payments` directly caused a Cartesian fan-out that inflated total payments by ~27% (from R\$16.01M to R\$20.31M). To prevent double-counting, I pre-aggregated `order_items` and `payments` to the `order_id` grain using CTEs before joining."*

---

## Step 3: Sales & Revenue Analysis
**Script:** [`sql/03_Sales_And_Revenue_Analysis.sql`](../sql/03_Sales_And_Revenue_Analysis.sql)  
**Status:** Completed & Verified

### What Was Done & Key Findings
1. **Executive KPI Summary (Delivered Orders):**
   - **Delivered Orders:** `96,477` (with matched items & payments; `96,478` total delivered) | **Items Sold:** `110,194`
   - **Total Revenue (Payments):** `R$ 15,422,461.77` (`R$ 13.22M` product sales + `R$ 2.20M` freight)
   - **Average Order Value (AOV):** `R$ 159.86` | **Avg Items per Order:** `1.14`
2. **Order Status Distribution:**
   - `97.02%` of all orders are `delivered` (`96,478`), while `canceled` (`0.63%`) and `unavailable` (`0.61%`) together represent only `1.24%`.
3. **Monthly Revenue Trend & MoM Growth (`CTE` + `LAG()`):**
   - Revenue scaled rapidly through 2017 and **peaked in November 2017** at **`R$ 1,153,528.05`** (`7,289` orders, **`+53.57%` MoM** — Black Friday surge).
   - From Jan–Aug 2018, monthly revenue plateaued around **`R$ 0.99M – R$ 1.13M`** per month. *(Note: `2016-10` and `2016-12` are partial early-launch months.)*
4. **Payment Method & Installments:**
   - **Credit Card** drives **`78.34%`** of total payment value (`R$ 12.54M`) with an average of **`3.51` installments**.
   - **Boleto** (Brazilian cash/bank slip) is second at **`17.92%`** (`R$ 2.87M`), followed by Voucher (`2.37%`) and Debit Card (`1.36%`).

### How to Explain Step 3 in an Interview
> *"To calculate accurate revenue and AOV without double-counting, I aggregated `order_items` and `payments` to the `order_id` level in CTEs and filtered to `delivered` orders. Using `LAG()`, I tracked Month-over-Month revenue growth and spotted a 53.6% spike in November 2017 driven by Black Friday, with credit card installments (avg 3.51) accounting for ~78% of marketplace volume."*

---

## Step 4: Product, Seller & Geographic Performance
**Script:** [`sql/04_Product_And_Seller_Performance.sql`](../sql/04_Product_And_Seller_Performance.sql)  
**Status:** Completed & Verified

### What Was Done & Key Findings
1. **Top 10 Product Categories (`RANK()` + `% Share`):**
   - **#1 `health_beauty`:** `R$ 1,233,131.72` (`9.33%` of product sales, `8,647` orders)
   - **#2 `watches_gifts`:** `R$ 1,166,176.98` (`8.82%` share; high avg price `R$ 199.04` and lowest freight-to-price ratio at **`8.42%`**)
   - **#3 `bed_bath_table`:** `R$ 1,023,434.76` (`7.74%` share; highest order count at `9,272` orders)
   - **Freight Burden Insight:** Bulky categories like `furniture_decor` (**`23.65%`**) and `housewares` (**`23.19%`**) carry nearly 3x the freight-to-price ratio of `watches_gifts` (`8.42%`).
2. **Bottom 10 Categories:**
   - Niche/low-volume categories such as `security_and_services` (2 orders, `R$ 283.29`), `fashion_childrens_clothes` (7 orders, `R$ 519.95`), and `cds_dvds_musicals` (12 orders, `R$ 730.00`).
3. **Top 10 Sellers:**
   - **9 of the Top 10 sellers are located in São Paulo (`SP`)**.
   - **#1 Seller** (`4869f7a5df...`, Guariba, SP) generated `R$ 226,987.93` across `1,124` orders; **#2 Seller** (`53243585a1...`, Lauro de Freitas, BA) is the only non-SP seller in the top 10, driven by high-ticket items (`R$ 544.85` avg price).
4. **Geographic Demand vs. Seller Supply:**
   - **SP** drives **`38.33%`** of product sales (`40,501` orders) and hosts **`1,849`** sellers (~60% of all sellers).
   - **RJ** (`13.31%` of sales, `12,350` orders) has only **`171`** sellers, and **BA** (`3.73%` of sales, `3,256` orders) has only **`19`** sellers.
   - **Business Implication:** Because sellers are heavily concentrated in SP, orders from other states must ship long distances, increasing freight costs and delivery times.

### How to Explain Step 4 in an Interview
> *"I analyzed category and seller performance using CTEs and `RANK()`. `health_beauty`, `watches_gifts`, and `bed_bath_table` are the top 3 categories, together driving ~26% of product sales. Comparing demand vs. seller supply by state showed that 9 of the top 10 sellers and ~60% of all sellers are concentrated in São Paulo, which explains higher freight ratios in bulky categories and sets up our next question: how does this affect delivery times and customer reviews?"*

---

## Step 5: Delivery Performance & Customer Satisfaction
**Script:** [`sql/05_Delivery_And_Customer_Satisfaction.sql`](../sql/05_Delivery_And_Customer_Satisfaction.sql)  
**Status:** Completed & Verified

### What Was Done & Key Findings
1. **Overall Delivery Performance (96,470 Delivered Orders Evaluated):**
   - **On-Time / Early:** `89,936` orders (**`93.23%`**)
   - **Late Deliveries:** `6,534` orders (**`6.77%`**)
   - **Avg Actual Delivery Time:** **`12.50` days** vs. **Avg Estimated Time:** **`24.37` days** (Olist sets generous delivery buffers).
2. **Impact of Delivery Delays on Review Scores (`CTE` + `DATEDIFF` + `CASE WHEN`):**
   - **On-Time / Early:** Avg Review Score = **`4.29`**
   - **1–3 Days Late:** Avg Review Score = **`3.29`** *(drops a full 1.0 star!)*
   - **4–7 Days Late:** Avg Review Score = **`2.11`**
   - **8+ Days Late:** Avg Review Score = **`1.70`**
   - **Insight:** Delivery timeliness is a direct driver of customer satisfaction—once an order is even 1–3 days late, ratings drop sharply.
3. **Geographic Delivery Gap (Connects to Step 4):**
   - **SP** (where ~60% of sellers are located) averages **`8.70` delivery days** and **`4.49%` late**.
   - **RJ** averages **`15.24` days** (**`12.11%` late**) and **BA** averages **`19.28` days** (**`12.16%` late**) — nearly 3x the late rate of SP.
4. **Review Score Distribution:**
   - **`77.07%`** of reviews are 4 or 5 stars (`57.78%` 5-star, `19.29%` 4-star), while **`11.51%`** (`11,424` reviews) are 1-star.

### How to Explain Step 5 in an Interview
> *"To test whether delivery delays hurt customer satisfaction, I aggregated reviews to the `order_id` grain and bucketed delivered orders by days late using `DATEDIFF` and `CASE WHEN`. While 93.23% of orders arrive on time with a 4.29 average rating, even a 1–3 day delay drops the rating to 3.29, and 8+ day delays drop it to 1.70. Combined with Step 4, we see states like RJ and BA suffer ~12.1% late rates due to seller concentration in São Paulo."*

---

## Step 6: Customer Retention & RFM Segmentation
**Script:** [`sql/06_Customer_Retention_And_Segmentation.sql`](../sql/06_Customer_Retention_And_Segmentation.sql)  
**Status:** Completed & Verified

### What Was Done & Key Findings
1. **One-Time vs. Repeat Buyers (using `customer_unique_id`):**
   - **One-Time Buyers:** `90,556` customers (**`97.00%`**) → `R$ 14.56M` (`94.40%` of revenue), avg LTV **`R$ 160.76`**.
   - **Repeat Buyers (2+ Orders):** `2,801` customers (**`3.00%`**) → `R$ 864.4K` (`5.60%` of revenue), avg LTV **`R$ 308.59`** (~1.9x higher LTV).
   - **Key Insight:** Olist has a major **retention gap**—97% of customers never return for a second purchase, even though repeat buyers spend nearly twice as much.
2. **Order Frequency Breakdown:**
   - 1 Order: `90,557` (`97.00%`) | 2 Orders: `2,573` (`2.76%`) | 3 Orders: `181` (`0.19%`) | 4+ Orders: `47` (`0.05%`).
3. **RFM-Based Customer Segmentation (Recency, Frequency, Monetary):**
   - **1. Repeat Loyal (`3.00%` | 2,801 customers):** Avg spend `R$ 308.59`, avg recency `219.8` days.
   - **2. Recent High-Value (`13.29%` | 12,410 customers):** Purchased within 180 days, spent `>= R$ 150` (avg **`R$ 332.07`**), generating **`26.72%`** of total revenue (`R$ 4.12M`). *Prime target for loyalty/cross-sell campaigns.*
   - **3. Recent Standard (`26.33%` | 24,579 customers):** Purchased within 180 days, avg spend `R$ 79.40`.
   - **4. Dormant / At-Risk (`57.38%` | 53,567 customers):** No purchase in >180 days (avg `338.9` days), representing `55.02%` of historical revenue.

### How to Explain Step 6 in an Interview
> *"Because `customer_id` is generated per order, I used `customer_unique_id` to measure true retention. I found that 97% of Olist's customers are one-time buyers, while the 3% repeat buyers have nearly double the lifetime value (R\$ 308.59 vs. R\$ 160.76). Using a clean RFM segmentation, I identified 12,410 'Recent High-Value' customers (26.7% of revenue) who are the best immediate target for second-purchase retention campaigns."*

---
*Next Step: **Step 7 — BI-Ready Analytics Views (`07_Analytics_Views_For_BI.sql`)***
