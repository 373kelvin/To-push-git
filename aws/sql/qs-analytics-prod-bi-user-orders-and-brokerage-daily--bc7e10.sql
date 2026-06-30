-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_orders_and_brokerage_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_orders_and_brokerage_daily
-- fetched_at: 2026-06-30 04:28:37
--
BEGIN;

DELETE FROM analytics_silver.user_orders_and_brokerage_daily
WHERE traded_date >= CURRENT_DATE - 3;

INSERT INTO analytics_silver.user_orders_and_brokerage_daily
WITH brokerage AS (
    SELECT uo.user_id, t.segment, t.exchange_order_no, SUM(t.brokerage) AS brokerage
    FROM (
        SELECT 'E'::text AS segment, ltrim(rtrim(party_code::text)) AS ucc,
               ltrim(rtrim(order_no::text)) AS exchange_order_no, tot_brokerage AS brokerage
        FROM dbo.tbl_combined_trade_data
        WHERE qty > 0 AND tot_brokerage IS NOT NULL
          AND sauda_date >= CURRENT_DATE - 5            -- bound trade side; buffer wider than order window
        UNION ALL
        SELECT 'D'::text, ltrim(rtrim(party_code::text)),
               order_no, tot_brokerage
        FROM dbo.tbl_combined_trade_data_fno
        WHERE tot_brokerage IS NOT NULL
          AND sauda_date >= CURRENT_DATE - 5
    ) t
    LEFT JOIN mf_paytmmoney.user_onboarding_details uo ON t.ucc = uo.equity_ucc::text
    GROUP BY uo.user_id, t.segment, t.exchange_order_no
)
SELECT
    o.client_id, DATE(o.good_till_days_date) AS traded_date,
    CASE WHEN o.segment='E' THEN 'Equity' ELSE 'FNO' END AS main_product,
    CASE
        WHEN o.segment='E' AND o.product IN ('I','B','V') THEN 'Intraday'
        WHEN o.segment='E' AND o.product IN ('C','M','H') THEN 'Delivery'
        WHEN o.segment='E' AND o.product='F' THEN 'MTF'
        WHEN o.segment='E' AND o.product='T' THEN 'T5'
        WHEN o.segment='D' AND o.instrument IN ('OPTSTK','OPTIDX') THEN 'Options'
        WHEN o.segment='D' AND o.instrument IN ('FUTSTK','FUTIDX') THEN 'Futures'
    END AS sub_product,
    CASE WHEN o.exch_instrument_type='ETF' THEN 1 ELSE 0 END AS ETF_flag,
    o.instrument, o.off_mkt_flag, o.exchange,
    COALESCE(o.isin,'NA') AS isin, COALESCE(o.custom_symbol,'NA') AS custom_symbol,
    o.txn_type,
    CASE
        WHEN LOWER(o.platform_name) LIKE '%web%' THEN 'Web'
        WHEN LOWER(o.platform_name) LIKE '%paytm%' THEN 'mini'
        WHEN LOWER(o.platform_name) LIKE '%system-sip%' THEN 'Stock_sip'
        ELSE 'Main'
    END AS platform,
    CASE WHEN o.channel LIKE 'idea%' THEN 1 ELSE 0 END AS Investment_idea_flag,
    o.original_order_type,
    COUNT(DISTINCT o.exch_order_no) AS orders,
    SUM(b.brokerage) AS brokerage,
    SUM(o.avg_traded_price * o.traded_qty) AS Turnover
FROM eq_summary.order_summary o
LEFT JOIN brokerage b
       ON  o.exch_order_no::varchar::text = b.exchange_order_no
       AND o.client_id                    = b.user_id::varchar::text
       AND o.segment                      = b.segment
WHERE o.traded_qty > 0
  AND o.good_till_days_date >= CURRENT_DATE - 3
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14;

COMMIT;
