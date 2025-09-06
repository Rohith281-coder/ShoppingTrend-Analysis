CREATE DATABASE IF NOT EXISTS Shoppingtrend;
USE Shoppingtrend;

Select *from Shopping_trends;

DROP TABLE IF EXISTS frequency_map;
CREATE TABLE frequency_map (
  freq_label VARCHAR(50) PRIMARY KEY,
  per_year INT
);

INSERT INTO frequency_map (freq_label, per_year) VALUES
  ('daily',365),
  ('weekly',52),
  ('fortnightly',26),
  ('biweekly',26),
  ('monthly',12),
  ('quarterly',4),
  ('annually',1),
  ('yearly',1),
  ('',12);
  
 select *from frequency_map;
  
CREATE TABLE customer_metrics AS
SELECT
  `Customer ID` AS customer_id,
  Age,
  LOWER(TRIM(Gender)) AS gender,
  TRIM(`Item Purchased`) AS item_purchased,
  LOWER(TRIM(Category)) AS category,
  `Purchase Amount (USD)` AS purchase_amount_usd,
  TRIM(Location) AS location,
  Size,
  Color,
  Season,
  `Review Rating` AS review_rating,
  CASE 
    WHEN LOWER(COALESCE(`Subscription Status`,'')) IN ('yes','y','true','1') THEN 1 
    ELSE 0 
  END AS is_subscribed,
  `Payment Method` AS payment_method,
  `Shipping Type` AS shipping_type,
  CASE 
    WHEN LOWER(COALESCE(`Discount Applied`,'')) IN ('yes','y','true','1') THEN 1 
    ELSE 0 
  END AS discount_applied,
  CASE 
    WHEN LOWER(COALESCE(`Promo Code Used`,'')) IN ('yes','y','true','1') THEN 1 
    ELSE 0 
  END AS promo_code_used,
  COALESCE(`Previous Purchases`,0) AS previous_purchases,
  `Preferred Payment Method` AS preferred_payment_method,
  LOWER(TRIM(COALESCE(`Frequency of Purchases`,''))) AS frequency_of_purchases,
  COALESCE(fm.per_year,12) AS frequency_per_year,
  `Purchase Amount (USD)` AS avg_spend_per_purchase,
  (COALESCE(`Purchase Amount (USD)`,0) * COALESCE(`Previous Purchases`,0)) AS estimated_total_spend,
  (COALESCE(`Purchase Amount (USD)`,0) * COALESCE(fm.per_year,12)) AS estimated_annual_spend
FROM shopping_trends st
LEFT JOIN frequency_map fm
  ON LOWER(TRIM(st.`Frequency of Purchases`)) = fm.freq_label;
  
select *from customer_metrics;
  
DROP TABLE IF EXISTS rfm_segments;

CREATE TABLE rfm_segments AS
WITH ranked AS (
  SELECT *,
         PERCENT_RANK() OVER (ORDER BY estimated_total_spend) AS monetary_rank,
         PERCENT_RANK() OVER (ORDER BY frequency_per_year) AS frequency_rank,
         PERCENT_RANK() OVER (ORDER BY (is_subscribed*0.6 + (COALESCE(review_rating,0)/5.0*0.4))) AS engagement_rank
  FROM customer_metrics
)
SELECT *,
       CASE
         WHEN monetary_rank >= 0.75 THEN 4
         WHEN monetary_rank >= 0.50 THEN 3
         WHEN monetary_rank >= 0.25 THEN 2
         ELSE 1
       END AS monetary_score,
       CASE
         WHEN frequency_rank >= 0.75 THEN 4
         WHEN frequency_rank >= 0.50 THEN 3
         WHEN frequency_rank >= 0.25 THEN 2
         ELSE 1
       END AS frequency_score,
       CASE
         WHEN engagement_rank >= 0.75 THEN 4
         WHEN engagement_rank >= 0.50 THEN 3
         WHEN engagement_rank >= 0.25 THEN 2
         ELSE 1
       END AS engagement_score
FROM ranked;

ALTER TABLE rfm_segments ADD COLUMN segment VARCHAR(50);

UPDATE rfm_segments
SET segment = CASE
    WHEN monetary_score >= 3 AND frequency_score >= 3 THEN 'Champions'
    WHEN monetary_score >= 3 AND frequency_score <= 2 THEN 'Big Spenders'
    WHEN monetary_score <= 2 AND frequency_score >= 3 THEN 'Frequent Loyal'
    WHEN monetary_score <= 2 AND frequency_score <= 2 THEN 'Low Value'
    ELSE 'Other'
END;

select *from rfm_segments;

SELECT segment, COUNT(*) AS customers
FROM rfm_segments
GROUP BY segment
ORDER BY customers DESC;

SELECT customer_id, estimated_total_spend, previous_purchases, frequency_per_year
FROM rfm_segments
ORDER BY estimated_total_spend DESC
LIMIT 10;

SELECT category,
       COUNT(*) AS customers,
       ROUND(AVG(estimated_total_spend),2) AS avg_total_spend,
       ROUND(AVG(estimated_annual_spend),2) AS avg_annual_spend
FROM rfm_segments
GROUP BY category
ORDER BY avg_total_spend DESC
LIMIT 15;

SELECT customer_id, segment, is_subscribed, estimated_total_spend, location
FROM rfm_segments
WHERE segment IN ('Champions','Big Spenders')
  AND is_subscribed = 0
ORDER BY estimated_total_spend DESC
LIMIT 50;

SELECT segment,
       COUNT(*) AS customers,
       ROUND(AVG(estimated_total_spend),2) AS avg_total_spend,
       ROUND(AVG(estimated_annual_spend),2) AS avg_annual_spend,
       ROUND(AVG(frequency_per_year),2) AS avg_frequency
FROM rfm_segments
GROUP BY segment
ORDER BY avg_total_spend DESC;

SELECT engagement_score, COUNT(*) AS customers
FROM rfm_segments
GROUP BY engagement_score;

SELECT location,
       COUNT(*) AS top_customers,
       ROUND(AVG(estimated_total_spend),2) AS avg_total_spend
FROM rfm_segments
WHERE monetary_score = 4
GROUP BY location
ORDER BY top_customers DESC
LIMIT 10;

ORDER BY engagement_score DESC;



