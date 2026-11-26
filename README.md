# Olist E-Commerce Unit Economics, RFM Retention & Logistics Analytics

**Live Interactive Dashboard:** [View on Tableau Public](https://public.tableau.com/app/profile/https://public.tableau.com/app/profile/michael.ashia/viz/OlistE-CommerceAnalytics_17957324560180/OlistE-CommerceAnalytics)

## Executive Summary
An end-to-end analytics engineering and business intelligence pipeline analyzing 99,441 e-commerce orders (112,650 line items) from the Brazilian Olist marketplace. Built using **Python**, **DuckDB SQL**, and **Tableau Public**, this project diagnoses customer churn, shipping cost margin drag, and fulfillment bottlenecks.

### Key Findings & Business Recommendations
* **High-Value Churn Opportunity:** Reconciling customer identity via `customer_unique_id` across 93,358 delivered buyers revealed that **14,415 customers fall into the At-Risk High Spenders tier**, averaging **R$279.87** per buyer (nearly 2x the spend of recent one-time buyers). Targeted win-back campaigns for this cohort protect high-margin revenue without new acquisition spend.
* **Logistics SLA Impact on Customer Satisfaction:** Orders delivered on or before the estimated date (88,644 orders) averaged **4.21 / 5.00 stars**, whereas late deliveries (7,826 orders, or 8.1% of volume) suffered a **1.66-star drop to 2.55 stars**. Decomposing fulfillment timestamps isolates carrier transit delays on interstate routes from seller dispatch delays.
* **Unit Economics & Freight Drag:** Modeling `freight_to_price_ratio` alongside volumetric product dimensions highlights heavy, low-ticket categories where shipping costs erode net seller realization.

## Architecture & Pipeline
1. **Ingestion (`scripts/01_ingest.py`):** Loads 9 relational CSVs into a local DuckDB warehouse.
2. **Star Schema Modeling (`sql/02_star_schema.sql`):** Deduplicates multi-review orders (`ROW_NUMBER()`), aggregates multi-installment payments to the order grain, translates 71 product categories, and builds `fct_order_items`, `dim_customers_rfm`, and `dim_products`.
3. **Automated Quality Gatekeeping (`scripts/02_transform_and_export.py`):** Enforces primary-key uniqueness assertions before exporting Tableau extracts.
4. **Visualization (`Tableau Public`):** Interactive dashboard covering executive revenue trends, RFM segmentation, and regional SLA performance.
