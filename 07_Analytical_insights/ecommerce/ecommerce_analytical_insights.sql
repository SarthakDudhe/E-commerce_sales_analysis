/*
E-commerce Analytical Insights
Dataset: Olist Brazilian E-commerce
Purpose:
Derive customer, revenue, logistics, product, payment,
and satisfaction insights to support business decision-making.
*/


SET search_path TO ecommerce;

-- A. CUSTOMER & GEOGRAPHY ANALYSIS

-- 1. States with highest number of customers
SELECT customer_state, COUNT(DISTINCT customer_unique_id) AS occurrences
FROM olist_customers
GROUP BY customer_state
ORDER BY occurrences DESC;

-- 2. Cities generating the most orders
SELECT c.customer_city, COUNT(o.order_id) AS order_count
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
GROUP BY c.customer_city 
ORDER BY order_count DESC;

-- 3. Percentage of repeat customers
WITH order_counts AS (
    SELECT customer_unique_id, COUNT(order_id) AS order_count
    FROM olist_orders o
    JOIN olist_customers c
        ON c.customer_id = o.customer_id
    GROUP BY customer_unique_id	
)
SELECT 
    ROUND(COUNT(CASE WHEN order_count > 1 THEN 1 END) * 100.00 / COUNT(*), 2) 
        AS repeat_customer_percentage
FROM order_counts;

-- 4. Average number of orders per customer
SELECT ROUND(AVG(order_count),2) AS avg_no_of_orders
FROM (
    SELECT c.customer_unique_id, COUNT(o.order_id) AS order_count
    FROM olist_orders o
    JOIN olist_customers c
        ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
) s;

-- 5. States contributing the highest revenue
SELECT c.customer_state, SUM(oi.price) AS total_revenue
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.customer_state
ORDER BY total_revenue DESC;

-- 6. Top 10 highest spending customers (CLV)
SELECT c.customer_unique_id, SUM(oi.price) AS customer_spending
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.customer_unique_id
ORDER BY customer_spending DESC
LIMIT 10;




-- B. ORDER & LOGISTICS PERFORMANCE

-- 1. Average time from purchase to delivery
SELECT
  DATE_TRUNC('day', AVG(order_delivered_customer_date - order_purchase_timestamp)) AS avg_days
FROM olist_orders;

-- 2. Difference between estimated and actual delivery
SELECT 
    order_id, 
    order_delivered_customer_date, 
    order_estimated_delivery_date,
    (order_delivered_customer_date - order_estimated_delivery_date) AS estimate_and_actual_diff
FROM olist_orders;

-- 3. Count of late deliveries
SELECT COUNT(order_id)
FROM olist_orders
WHERE order_delivered_customer_date > order_estimated_delivery_date;

-- 4. Days taken from purchase -> delivery 
SELECT
    order_id,
    order_purchase_timestamp,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    (order_delivered_customer_date - order_purchase_timestamp) AS actual_delivery_days,
    (order_estimated_delivery_date - order_purchase_timestamp) AS estimated_delivery_days
FROM olist_orders
WHERE order_delivered_customer_date IS NOT NULL;

-- 5. Sellers with best delivery performance
SELECT 
    oi.seller_id,
    DATE_TRUNC('second',
    AVG(o.order_delivered_carrier_date - o.order_approved_at)) AS avg_shipping_days
FROM olist_orders o
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date >= o.order_approved_at
GROUP BY oi.seller_id
ORDER BY avg_shipping_days;

-- 6. Sellers with worst delivery delays
SELECT 
    oi.seller_id,
    DATE_TRUNC('second',
    AVG(o.order_delivered_carrier_date - o.order_approved_at)) AS avg_shipping_days
FROM olist_orders o
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date >= o.order_approved_at
GROUP BY oi.seller_id
ORDER BY avg_shipping_days DESC;

-- 7. States with slowest delivery times
SELECT 
    c.customer_state, 
    DATE_TRUNC('second', AVG(o.order_delivered_customer_date - o.order_purchase_timestamp)) 
        AS avg_delivery_days
FROM olist_customers c
LEFT JOIN olist_orders o
    ON o.customer_id = c.customer_id
WHERE o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;

-- 8. Delivery time distribution per category
SELECT 
    p.product_category_name,
    DATE_TRUNC('second', AVG(o.order_delivered_customer_date - o.order_purchase_timestamp))
        AS avg_delivery_duration
FROM olist_orders o
JOIN olist_order_items oi 
    ON o.order_id = oi.order_id
JOIN olist_products p
    ON p.product_id = oi.product_id
WHERE o.order_delivered_customer_date IS NOT NULL
GROUP BY p.product_category_name
ORDER BY avg_delivery_duration;




-- C. PRODUCT & CATEGORY ANALYTICS

-- 1. Units sold per category
SELECT 
    p.product_category_name,
    pct.product_category_name_english,
    COUNT(*) AS units_sold
FROM olist_order_items oi
JOIN olist_products p
    ON oi.product_id = p.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY units_sold DESC;

-- 2. Revenue by category
SELECT 
    p.product_category_name,
    pct.product_category_name_english, 
    SUM(oi.price) AS total_revenue
FROM olist_order_items oi
JOIN olist_products p
    ON oi.product_id = p.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY total_revenue DESC;

-- 3. Average price by category
SELECT 
    p.product_category_name, 
    pct.product_category_name_english, 
    ROUND(AVG(oi.price),2) AS avg_price
FROM olist_products p
JOIN olist_order_items oi
    ON oi.product_id = p.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY avg_price;

-- 4. Average freight cost by category
SELECT 
    p.product_category_name, 
    pct.product_category_name_english, 
    ROUND(AVG(freight_value),2) AS avg_freight_charges
FROM olist_order_items oi
JOIN olist_products p
    ON oi.product_id = p.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY avg_freight_charges DESC;

-- 5. a. Correlation between weight and price
SELECT 
    CORR(p.product_weight_g, oi.price) AS weight_price_correlation 
FROM olist_products p 
JOIN olist_order_items oi 
    ON p.product_id = oi.product_id 
WHERE p.product_weight_g IS NOT NULL
  AND oi.price IS NOT NULL;

-- 5. b. Weight bucket price analysis
SELECT
    CASE 
        WHEN p.product_weight_g < 500  THEN '0–500g'
        WHEN p.product_weight_g < 1000 THEN '500–1000g'
        WHEN p.product_weight_g < 2000 THEN '1000–2000g'
        WHEN p.product_weight_g < 5000 THEN '2000–5000g'
        ELSE '5000g+'
    END AS weight_bucket,
    ROUND(AVG(oi.price),2) AS avg_price
FROM olist_products p
JOIN olist_order_items oi
    ON p.product_id = oi.product_id
WHERE p.product_weight_g IS NOT NULL
GROUP BY weight_bucket
ORDER BY avg_price;

-- 6. Late delivery percentage per category
SELECT 
    p.product_category_name, 
    pct.product_category_name_english,
    ROUND(COUNT(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date 
        THEN 1 END) * 100.0 / COUNT(*),2) AS late_delivery_percentage
FROM olist_orders o
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
JOIN olist_products p
    ON p.product_id = oi.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
WHERE o.order_delivered_customer_date IS NOT NULL
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY late_delivery_percentage DESC;

-- 7. Top 10 categories by net revenue after freight (excludes COGS)
SELECT 
    p.product_category_name, 
    pct.product_category_name_english, 
    SUM(oi.price - oi.freight_value) AS net_revenue_after_freight
FROM olist_products p
JOIN olist_order_items oi
    ON p.product_id = oi.product_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY net_revenue_after_freight DESC
LIMIT 10;




-- D. PAYMENT ANALYSIS

-- 1. Most common payment types
SELECT payment_type, COUNT(*) AS count_payment_type
FROM olist_order_payments
GROUP BY payment_type
ORDER BY count_payment_type DESC;

-- 2. Installment ranges usage
SELECT
    CASE
        WHEN payment_installments = 1 THEN '1 installment'
        WHEN payment_installments BETWEEN 2 AND 3 THEN '2–3 installments'
        WHEN payment_installments BETWEEN 4 AND 6 THEN '4–6 installments'
        WHEN payment_installments BETWEEN 7 AND 12 THEN '7–12 installments'
        ELSE '13+ installments'
    END AS installment_range,
    COUNT(*) AS installment_count
FROM olist_order_payments
GROUP BY installment_range
ORDER BY installment_count DESC;

-- 3. Percentage of multiple-installment payments
SELECT 
    ROUND(COUNT(CASE WHEN payment_installments > 1 THEN 1 END) * 100.0 / COUNT(*),2) 
        AS multiple_installment_percent
FROM olist_order_payments;

-- 4. Revenue by payment type (summed directly from payments to avoid M:N fan-out)
SELECT 
    payment_type, 
    SUM(payment_value) AS revenue
FROM olist_order_payments
GROUP BY payment_type
ORDER BY revenue DESC;

-- 5. Average order value by payment type
WITH order_total AS (
    SELECT order_id, SUM(price) AS order_value
    FROM olist_order_items
    GROUP BY order_id
)
SELECT 
    payment_type, 
    ROUND(AVG(order_value), 2) AS avg_order_value
FROM order_total o
JOIN olist_order_payments p 
    ON o.order_id = p.order_id
GROUP BY payment_type
ORDER BY avg_order_value DESC;




-- E. REVIEW & CUSTOMER SATISFACTION

-- 1. Average review score
SELECT AVG(review_score)
FROM olist_order_reviews;

-- 2. Late delivery impact on reviews
SELECT
    CASE 
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 'Late Delivery'
        ELSE 'On-Time Delivery'
    END AS delivery_status,
    ROUND(AVG(r.review_score), 2) AS avg_review_score
FROM olist_orders o
JOIN olist_order_reviews r
    ON o.order_id = r.order_id
WHERE o.order_delivered_customer_date IS NOT NULL
GROUP BY delivery_status;

-- 3. Distribution of review scores
SELECT 
    review_score, 
    COUNT(*) AS count_review
FROM olist_order_reviews
GROUP BY review_score
ORDER BY review_score;

-- 4. Lowest-rated categories
SELECT 
    p.product_category_name, 
    pct.product_category_name_english, 
    ROUND(AVG(review_score),2) AS avg_review_score 
FROM olist_order_items oi
JOIN olist_products p 
    ON oi.product_id = p.product_id
JOIN olist_order_reviews r
    ON r.order_id = oi.order_id
LEFT JOIN product_category_name_translation pct
    ON p.product_category_name = pct.product_category_name
GROUP BY p.product_category_name, pct.product_category_name_english
ORDER BY avg_review_score;

-- 5. a. Best-rated sellers
SELECT 
    seller_id, 
    ROUND(AVG(review_score),2) AS average_rating
FROM olist_order_items oi
JOIN olist_order_reviews r
    ON oi.order_id = r.order_id
GROUP BY seller_id
ORDER BY average_rating DESC;

-- 5. b. Worst-rated sellers
SELECT 
    seller_id, 
    ROUND(AVG(review_score),2) AS average_rating
FROM olist_order_items oi
JOIN olist_order_reviews r
    ON oi.order_id = r.order_id
GROUP BY seller_id
ORDER BY average_rating ASC;

-- 6. Average time to respond to reviews
SELECT 
    DATE_TRUNC('second', AVG(review_answer_timestamp - review_creation_date))  
        AS avg_time_to_respond
FROM olist_order_reviews
WHERE review_answer_timestamp IS NOT NULL 
  AND review_creation_date IS NOT NULL;
