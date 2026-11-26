-- 1. Deduplicate Reviews (keep latest review per order)
CREATE OR REPLACE TABLE stg_reviews AS
SELECT order_id, review_score, review_creation_date
FROM (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY review_creation_date DESC) AS rn
    FROM raw_reviews
) WHERE rn = 1;

-- 2. Aggregate Payments to Order Grain (prevents double-counting on multi-item orders)
CREATE OR REPLACE TABLE stg_payments AS
SELECT
    order_id,
    SUM(payment_value) AS total_payment_value,
    MAX(payment_installments) AS max_installments,
    FIRST(payment_type ORDER BY payment_value DESC) AS primary_payment_type
FROM raw_payments
GROUP BY order_id;

-- 3. Dimension: Products (English translations & volumetric weight)
CREATE OR REPLACE TABLE dim_products AS
SELECT
    p.product_id,
    COALESCE(t.product_category_name_english, p.product_category_name, 'uncategorized') AS category_en,
    p.product_weight_g,
    ROUND((p.product_length_cm * p.product_height_cm * p.product_width_cm) / 6000.0, 2) AS volumetric_weight_kg
FROM raw_products p
LEFT JOIN raw_category_translation t
    ON p.product_category_name = t.product_category_name;

-- 4. Fact Table: Order Items (Unit Economics + SLA Bottleneck Split)
CREATE OR REPLACE TABLE fct_order_items AS
SELECT
    oi.order_id,
    oi.order_item_id,
    o.order_status,
    c.customer_unique_id,
    c.customer_state,
    c.customer_city,
    oi.product_id,
    oi.seller_id,
    s.seller_state,
    o.order_purchase_timestamp::DATE AS order_date,
    DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
    oi.price AS item_price,
    oi.freight_value,
    (oi.price + oi.freight_value) AS gross_item_total,
    ROUND(oi.freight_value / NULLIF(oi.price, 0), 4) AS freight_to_price_ratio,
    DATE_DIFF('day', o.order_approved_at, o.order_delivered_carrier_date) AS seller_handling_days,
    DATE_DIFF('day', o.order_delivered_carrier_date, o.order_delivered_customer_date) AS carrier_transit_days,
    DATE_DIFF('day', o.order_estimated_delivery_date, o.order_delivered_customer_date) AS delivery_delay_days,
    CASE
        WHEN o.order_delivered_customer_date IS NULL THEN 'Not Delivered'
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 'Late'
        ELSE 'On Time'
    END AS sla_status,
    r.review_score,
    pay.primary_payment_type,
    pay.max_installments
FROM raw_order_items oi
JOIN raw_orders o ON oi.order_id = o.order_id
JOIN raw_customers c ON o.customer_id = c.customer_id
LEFT JOIN raw_sellers s ON oi.seller_id = s.seller_id
LEFT JOIN stg_reviews r ON o.order_id = r.order_id
LEFT JOIN stg_payments pay ON o.order_id = pay.order_id;

-- 5. Dimension: Customers with RFM Segmentation (Delivered Orders Only)
CREATE OR REPLACE TABLE dim_customers_rfm AS
WITH dataset_end AS (
    SELECT MAX(order_date) AS max_date FROM fct_order_items WHERE order_status = 'delivered'
),
customer_metrics AS (
    SELECT
        customer_unique_id,
        ANY_VALUE(customer_state) AS customer_state,
        DATE_DIFF('day', MAX(order_date), (SELECT max_date FROM dataset_end)) AS recency_days,
        COUNT(DISTINCT order_id) AS frequency,
        ROUND(SUM(item_price), 2) AS monetary_value,
        ROUND(AVG(review_score), 2) AS avg_review_score
    FROM fct_order_items
    WHERE order_status = 'delivered'
    GROUP BY customer_unique_id
),
rfm_scores AS (
    SELECT *,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        CASE WHEN frequency = 1 THEN 1 WHEN frequency = 2 THEN 3 ELSE 5 END AS f_score,
        NTILE(5) OVER (ORDER BY monetary_value ASC) AS m_score
    FROM customer_metrics
)
SELECT *,
    CASE
        WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Repeaters'
        WHEN r_score >= 4 AND f_score = 1 THEN 'Recent One-Time Buyers'
        WHEN r_score <= 2 AND m_score >= 4 THEN 'At-Risk High Spenders'
        ELSE 'Hibernating / Low-Value'
    END AS rfm_segment
FROM rfm_scores;
