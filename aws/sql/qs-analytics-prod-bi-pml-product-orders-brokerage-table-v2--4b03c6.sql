-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-pml_product_orders_brokerage_table_v2
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-pml_product_orders_brokerage_table_v2
-- fetched_at: 2026-06-30 04:23:40
--
-- =============================================
-- STEP 1: Drop and recreate staging table
-- =============================================
BEGIN;
DROP TABLE IF EXISTS analytics_team.pml_product_orders_brokerage_table_v3day;

SELECT * INTO analytics_team.pml_product_orders_brokerage_table_v3day
FROM analytics_team.pml_product_orders_brokerage_table_v2
LIMIT 0;
COMMIT;

-- =============================================
-- STEP 2: Load last 3 days into fresh staging
-- =============================================
BEGIN;
INSERT INTO analytics_team.pml_product_orders_brokerage_table_v3day
SELECT
  client_id,
  DATE(good_till_days_date) AS traded_date,
  CASE WHEN segment = 'E' THEN 'Equity' ELSE 'FNO' END AS main_product,
  CASE
    WHEN segment = 'E' AND product IN ('I', 'B', 'V') THEN 'Intraday'
    WHEN segment = 'E' AND product IN ('C', 'M', 'H') THEN 'Delivery'
    WHEN segment = 'E' AND product IN ('F')           THEN 'MTF'
    WHEN segment = 'E' AND product IN ('T')           THEN 'T5'
    ELSE 'FNO'
  END AS sub_product,
  CASE WHEN exch_instrument_type = 'ETF' THEN 1 ELSE 0 END AS ETF_flag,
  instrument,
  off_mkt_flag,
  exchange,
  COALESCE(isin, 'NA') AS isin,
  COALESCE(custom_symbol, 'NA') AS custom_symbol,
  txn_type,
  CASE
    WHEN LOWER(platform_name) LIKE '%web%'        THEN 'Web'
    WHEN LOWER(platform_name) LIKE '%paytm%'      THEN 'mini'
    WHEN LOWER(platform_name) LIKE '%system-sip%' THEN 'Stock_sip'
    ELSE 'Main'
  END AS platform,
  CASE WHEN channel LIKE 'idea%' THEN 1 ELSE 0 END AS Investment_idea_flag,
  original_order_type,
  COUNT(DISTINCT exch_order_no) AS orders,
  SUM(brokerage) AS brokerage,
  SUM(avg_traded_price * traded_qty) AS Turnover
FROM analytics_team.vw1_order_brokerage
WHERE traded_qty > 0
  AND DATE(good_till_days_date) >= DATEADD(day, -3, CURRENT_DATE)
  AND DATE(good_till_days_date) < CURRENT_DATE
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14;
COMMIT;

-- =============================================
-- STEP 3: Append new dates into main table
-- =============================================
BEGIN;
INSERT INTO analytics_team.pml_product_orders_brokerage_table_v2
SELECT *
FROM analytics_team.pml_product_orders_brokerage_table_v3day
WHERE traded_date > (
    SELECT COALESCE(MAX(traded_date), '2000-01-01')
    FROM analytics_team.pml_product_orders_brokerage_table_v2
);
COMMIT;
