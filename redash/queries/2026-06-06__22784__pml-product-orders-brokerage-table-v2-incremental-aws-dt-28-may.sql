-- Redash query export
-- id: 22784
-- name: pml_product_orders_brokerage_table_v2 (INCREMENTAL AWS) dt. 28 may
-- created_at: 2026-05-28T06:32:11.969Z
-- updated_at: 2026-06-06T03:52:42.663Z
-- tags: (none)
-- categories: mtf, mf, eq_trading, monitoring
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- =============================================
-- STEP 1: Refresh the 3-day staging table
-- =============================================

-- Clear staging
DELETE FROM analytics_team.pml_product_orders_brokerage_table_v3day;

-- Reload last 3 days into staging
INSERT INTO analytics_team.pml_product_orders_brokerage_table_v3day
SELECT
    client_id,
    DATE(good_till_days_date)                                        AS traded_date,
    CASE WHEN segment = 'E' THEN 'Equity' ELSE 'FNO' END             AS main_product,
    CASE
        WHEN segment = 'E' AND product IN ('I','B','V') THEN 'Intraday'
        WHEN segment = 'E' AND product IN ('C','M','H') THEN 'Delivery'
        WHEN segment = 'E' AND product IN ('F')         THEN 'MTF'
        WHEN segment = 'E' AND product IN ('T')         THEN 'T5'
        ELSE 'FNO'
    END                                                              AS sub_product,
    CASE WHEN exch_instrument_type = 'ETF' THEN 1 ELSE 0 END         AS ETF_flag,
    instrument,
    off_mkt_flag,
    exchange,
    COALESCE(isin, 'NA')                                             AS isin,
    COALESCE(custom_symbol, 'NA')                                    AS custom_symbol,
    txn_type,
    CASE
        WHEN LOWER(platform_name) LIKE '%web%'        THEN 'Web'
        WHEN LOWER(platform_name) LIKE '%paytm%'      THEN 'mini'
        WHEN LOWER(platform_name) LIKE '%system-sip%' THEN 'Stock_sip'
        ELSE 'Main'
    END                                                              AS platform,
    CASE WHEN channel LIKE 'idea%' THEN 1 ELSE 0 END                 AS Investment_idea_flag,
    original_order_type,
    COUNT(DISTINCT exch_order_no)                                    AS orders,
    SUM(brokerage)                                                   AS brokerage,
    SUM(avg_traded_price * traded_qty)                               AS Turnover
FROM analytics_team.vw1_order_brokerage
WHERE traded_qty > 0
  AND DATE(good_till_days_date) >= DATEADD(day, -3, CURRENT_DATE)
  AND DATE(good_till_days_date) <  CURRENT_DATE
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14;


-- =============================================
-- STEP 2: Append new dates into main table
-- =============================================

INSERT INTO analytics_team.pml_product_orders_brokerage_table_v2
SELECT *
FROM analytics_team.pml_product_orders_brokerage_table_v3day
WHERE traded_date > (
    SELECT COALESCE(MAX(traded_date), '2000-01-01')
    FROM analytics_team.pml_product_orders_brokerage_table_v2
);


-- INSERT INTO analytics_team.trade_orders_brokerage_table
-- SELECT *
-- FROM analytics_team.pml_product_orders_brokerage_table_v2;
