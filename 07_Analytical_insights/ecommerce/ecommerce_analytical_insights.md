
# Ecommerce Analytical Insights
## Olist Brazilian E-Commerce Dataset - SQL Analysis

This document presents the business analysis and analytical insights derived from the Olist Brazilian E-commerce dataset.
The analysis is performed after data quality validation and star schema modeling, with each section answering a concrete
business question using SQL.


### How to read this analysis

Each section answers a specific business question using SQL.
The queries are written for analytical exploration, not data cleaning.
All metrics are queried on the validated `ecommerce` tables following the logical star schema blueprint.


## A. Customer & Geography Analysis

### 1. Which states have the highest number of customers?
Understanding customer distribution helps identify high-demand regions and target markets.
This query counts distinct customers per state and ranks states based on customer volume.
```sql
SELECT customer_state, COUNT(DISTINCT customer_unique_id) AS occurrences
FROM olist_customers
GROUP BY customer_state
ORDER BY occurrences DESC;
```

### 2. Which cities generate the most orders?

This helps determine which cities drive the most sales, useful for logistics and regional marketing.
The query joins customers with orders and aggregates order counts by city.
```sql
SELECT c.customer_city, COUNT(o.order_id) AS order_count
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
GROUP BY c.customer_city 
ORDER BY order_count DESC;
```

### 3. What % of customers return for repeat purchases?

Repeat customers are crucial for long-term revenue.
This query identifies how many unique customers placed more than one order and calculates their percentage.
```sql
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
```

### 4. What is the average number of orders per customer?

This metric helps estimate customer purchasing behavior and engagement.
The query calculates the average number of orders grouped by customer.
```sql
SELECT ROUND(AVG(order_count), 2) AS avg_no_of_orders
FROM (
    SELECT c.customer_unique_id, COUNT(o.order_id) AS order_count
    FROM olist_orders o
    JOIN olist_customers c
        ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
) s;
```

### 5. Which states contribute the highest revenue?

Identifying revenue-heavy regions helps prioritize supply chain and delivery resources.
The query aggregates total item prices across orders by customer state.
```sql
SELECT c.customer_state, SUM(oi.price) AS total_revenue
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.customer_state
ORDER BY total_revenue DESC;
```

### 6. Top 10 highest spending customers (Customer Lifetime Value)

CLV helps businesses understand their most valuable customers.
This query sums total spending per customer and returns the top 10.
```sql
SELECT c.customer_unique_id, SUM(oi.price) AS customer_spending
FROM olist_customers  c
JOIN olist_orders o
    ON c.customer_id = o.customer_id
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.customer_unique_id
ORDER BY customer_spending DESC
LIMIT 10;
```

## B. Order & Logistics Performance

### 1. What is the average time from purchase to delivery?

Delivery time is a key metric for logistics efficiency.
This query computes the average duration between order placement and delivery.
```sql
SELECT 
    DATE_TRUNC('day', AVG(order_delivered_customer_date - order_purchase_timestamp)) AS avg_days
FROM olist_orders;
```

### 2. What is the difference between estimated and actual delivery?
This helps measure delivery accuracy and customer experience.
The query returns delays or early deliveries for every order.
```sql
SELECT 
    order_id, 
    order_delivered_customer_date, 
    order_estimated_delivery_date,
    (order_delivered_customer_date - order_estimated_delivery_date) AS estimate_and_actual_diff
FROM olist_orders;
```

### 3. How many orders were delivered late?
Late deliveries directly impact customer satisfaction.
This query counts all orders delivered after the estimated delivery date.
```sql
SELECT COUNT(order_id)
FROM olist_orders
WHERE order_delivered_customer_date > order_estimated_delivery_date;
```

### 4. How long do deliveries actually take vs estimates?

This query prepares delivery duration metrics used for SLA and delay analysis.
It computes actual delivery days and compares them with estimated delivery timelines.
```sql
SELECT
    order_id,
    order_purchase_timestamp,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    (order_delivered_customer_date - order_purchase_timestamp) AS actual_delivery_days,
    (order_estimated_delivery_date - order_purchase_timestamp) AS estimated_delivery_days
FROM olist_orders
WHERE order_delivered_customer_date IS NOT NULL;
```

### 5. Which sellers have the best delivery performance?
This identifies sellers who ship quickly, helping improve marketplace quality.
The query calculates average shipping time between approval and carrier pickup.
```sql
SELECT 
    oi.seller_id,
    DATE_TRUNC('second', AVG(o.order_delivered_carrier_date - o.order_approved_at)) AS avg_shipping_days
FROM olist_orders o
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date >= o.order_approved_at
GROUP BY oi.seller_id
ORDER BY avg_shipping_days;
```

### 6. Which sellers have the worst delivery delays?
Slow sellers impact overall marketplace ratings and logistics cost.
This query lists sellers with the longest average shipping duration.
```sql
SELECT 
    oi.seller_id,
    DATE_TRUNC('second', AVG(o.order_delivered_carrier_date - o.order_approved_at)) AS avg_shipping_days
FROM olist_orders o
JOIN olist_order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
  AND o.order_approved_at IS NOT NULL
  AND o.order_delivered_carrier_date >= o.order_approved_at
GROUP BY oi.seller_id
ORDER BY avg_shipping_days DESC;
```

### 7. Which states experience the slowest deliveries?
Delivery time varies by geography due to distance and logistics capacity.
This query calculates average delivery times per state.
```sql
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
```

### 8. What is the distribution of delivery times per category?
Some product types take longer to prepare or ship.
This query analyzes delivery speed across product categories.
```sql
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
```

## C. Product & Category Analytics

### 1. Which product categories sell the most units?

Understanding unit sales by category helps businesses identify popular product segments.
This query counts the number of items sold per category and ranks them from highest to lowest.
```sql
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
```

### 2. Which categories generate the highest revenue?

Revenue contribution per category helps identify top-performing product types.
This query sums item prices to determine total revenue by product category.
```sql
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
```
### 3. What is the average price by category?

Average price analysis helps identify premium vs. budget categories.
This query calculates the mean selling price for each product category.
```sql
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
```

### 4. Which category has the highest freight charges?

Freight cost insights help evaluate logistics expenses across categories.
This query computes the average freight value per category.
```sql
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
```

### 5. Are heavier items more expensive?

This helps determine whether product weight influences pricing.
The query uses PostgreSQL’s corr() function to calculate weight–price correlation.
```sql
SELECT 
    CORR(p.product_weight_g, oi.price) AS weight_price_correlation 
FROM olist_products p 
JOIN olist_order_items oi 
    ON p.product_id = oi.product_id 
WHERE p.product_weight_g IS NOT NULL
  AND oi.price IS NOT NULL;
```

Bucket-based view of weight vs price.
This provides a clearer trend by grouping products into weight ranges.
```sql
SELECT
    CASE 
        WHEN p.product_weight_g < 500  THEN '0–500g'
        WHEN p.product_weight_g < 1000 THEN '500–1000g'
        WHEN p.product_weight_g < 2000 THEN '1000–2000g'
        WHEN p.product_weight_g < 5000 THEN '2000–5000g'
        ELSE '5000g+'
    END AS weight_bucket,
    ROUND(AVG(oi.price), 2) AS avg_price
FROM olist_products p
JOIN olist_order_items oi
    ON p.product_id = oi.product_id
WHERE p.product_weight_g IS NOT NULL
GROUP BY weight_bucket
ORDER BY avg_price;
```

###  6. Which categories have the highest late delivery percentage?

Late delivery trends by category help identify supply chain bottlenecks.
This query calculates the share of late orders for each product category.
```sql
SELECT 
    p.product_category_name, 
    pct.product_category_name_english,
    ROUND(COUNT(CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date 
        THEN 1 END) * 100.0 / COUNT(*), 2) AS late_delivery_percentage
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
```

### 7. Top 10 categories by net revenue after freight

This query computes `price - freight_value` (excluding product cost/COGS, which is not in the dataset) and returns the top 10 categories.
```sql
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
```


## D. Payment Analysis

### 1. What are the most common payment types?

This helps understand customer preferences in payment methods.
The query counts how often each payment type is used.
```sql
SELECT payment_type, COUNT(*) AS count_payment_type
FROM olist_order_payments
GROUP BY payment_type
ORDER BY count_payment_type DESC;
```

### 2. Which payment installment ranges are most used?

Installment behavior is important for financial planning and fraud prevention.
This query groups installment counts into meaningful ranges.
```sql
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
```

### 3. What % of orders are paid using multiple installments?

This indicates how often customers rely on credit-based payments.
The query calculates the percentage of orders with more than one installment.
```sql
SELECT 
    ROUND(COUNT(CASE WHEN payment_installments > 1 THEN 1 END) * 100.0 / COUNT(*), 2) 
        AS multiple_installment_percent
FROM olist_order_payments;
```

### 4. How much revenue comes from different payment types?

This helps identify which payment channels contribute the most sales.
The query sums revenue associated with each payment method.
```sql
SELECT 
    payment_type, 
    SUM(payment_value) AS revenue
FROM olist_order_payments
GROUP BY payment_type
ORDER BY revenue DESC;
```

### 5. Average order value by payment type

Customers using certain payment methods (like credit cards) may have higher order values.
This query calculates the mean order total grouped by payment type.
```sql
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
```

## E. Review & Customer Satisfaction

### 1. What is the average review score?

This is a baseline indicator for overall customer satisfaction.
The query computes the average star rating across all reviews.
```sql
SELECT AVG(review_score)
FROM olist_order_reviews;
```

### 2. Do late deliveries lead to lower review scores?

Delivery delays often reduce customer satisfaction.
This query compares average review scores between late and on-time orders.
```sql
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
```

### 3. What is the distribution of review scores?

Score distribution reveals how polarized customer feedback is.
This query counts reviews for each rating level (1–5).
```sql
SELECT 
    review_score, 
    COUNT(*) AS count_review
FROM olist_order_reviews
GROUP BY review_score
ORDER BY review_score;
```

### 4. Which categories receive the lowest ratings?

Low-rated categories may suffer from quality issues or misleading listings.
This query finds categories with the poorest average review scores.
```sql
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
```

### 5. Which sellers receive the best and worst ratings?

Seller performance impacts customer trust and marketplace reputation.
These queries compute average ratings per seller.

#### Best-rated sellers
```sql
SELECT 
    seller_id, 
    ROUND(AVG(review_score),2) AS average_rating
FROM olist_order_items oi
JOIN olist_order_reviews r
    ON oi.order_id = r.order_id
GROUP BY seller_id
ORDER BY average_rating DESC;
```
#### Worst-rated sellers
```sql
SELECT 
    seller_id, 
    ROUND(AVG(review_score),2) AS average_rating
FROM olist_order_items oi
JOIN olist_order_reviews r
    ON oi.order_id = r.order_id
GROUP BY seller_id
ORDER BY average_rating ASC;
```

### 6. How long does it take to answer customer reviews?

This query computes the average time between review creation and the answer timestamp.
```sql
SELECT 
    DATE_TRUNC('second', AVG(review_answer_timestamp - review_creation_date))
        AS avg_time_to_respond
FROM olist_order_reviews
WHERE review_answer_timestamp IS NOT NULL 
  AND review_creation_date IS NOT NULL;
```
