-- Redash query export
-- id: 22774
-- name: analytics_team.pml_product_brokerage_daily
-- created_at: 2026-05-27T10:03:23.538Z
-- updated_at: 2026-05-27T10:08:10.855Z
-- tags: (none)
-- categories: mtf, mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create table as analytics_team.pml_product_brokerage_daily as 
SELECT
    client_id                                                                    AS user_id,
    traded_date                                                                  AS order_date,

    -- Total
    SUM(brokerage)                                                               AS total_brokerage,

    -- Main product split
    SUM(CASE WHEN main_product = 'Equity' THEN brokerage ELSE 0 END)            AS eq_brokerage,
    SUM(CASE WHEN main_product = 'FNO'    THEN brokerage ELSE 0 END)            AS fo_brokerage,

    -- Equity sub-product split
    SUM(CASE WHEN sub_product = 'Intraday'  THEN brokerage ELSE 0 END)          AS intraday_brokerage,
    SUM(CASE WHEN sub_product = 'Delivery'  THEN brokerage ELSE 0 END)          AS delivery_brokerage,
    SUM(CASE WHEN sub_product = 'MTF'       THEN brokerage ELSE 0 END)          AS mtf_brokerage,
    SUM(CASE WHEN sub_product = 'T5'        THEN brokerage ELSE 0 END)          AS t5_brokerage,

    -- ETF flags
    SUM(CASE WHEN etf_flag = 1                            THEN brokerage ELSE 0 END)  AS etf_brokerage,
    SUM(CASE WHEN etf_flag = 1 AND sub_product = 'MTF'    THEN brokerage ELSE 0 END)  AS mtf_etf_brokerage,
    SUM(CASE WHEN etf_flag = 1 AND platform = 'Stock_sip' THEN brokerage ELSE 0 END)  AS etf_sip_brokerage,

    -- SIP
    SUM(CASE WHEN platform = 'Stock_sip' THEN brokerage ELSE 0 END)             AS sip_brokerage,

    CURRENT_TIMESTAMP + INTERVAL '5 hours 30 minutes'                           AS updated_at

FROM analytics_team.pml_product_orders_brokerage_table_v1
GROUP BY 1, 2
