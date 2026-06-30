-- Redash query export
-- id: 22773
-- name: analytics_team.pml_product_orders_daily ( PRT check )
-- created_at: 2026-05-27T10:01:32.148Z
-- updated_at: 2026-05-27T10:01:32.148Z
-- tags: (none)
-- categories: mtf, mf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
create table  analytics_team.pml_product_orders_daily as 
SELECT
    client_id                                                           AS user_id,
    traded_date                                                         AS order_date,

    -- Total
    SUM(orders)                                                         AS total_orders,

    -- Main product split
    SUM(CASE WHEN main_product = 'Equity' THEN orders ELSE 0 END)       AS eq_orders,
    SUM(CASE WHEN main_product = 'FNO'    THEN orders ELSE 0 END)       AS fo_orders,

    -- Equity sub-product split
    SUM(CASE WHEN sub_product = 'Intraday'  THEN orders ELSE 0 END)     AS intraday_orders,
    SUM(CASE WHEN sub_product = 'Delivery'  THEN orders ELSE 0 END)     AS delivery_orders,
    SUM(CASE WHEN sub_product = 'MTF'       THEN orders ELSE 0 END)     AS mtf_orders,
    SUM(CASE WHEN sub_product = 'T5'        THEN orders ELSE 0 END)     AS t5_orders,

    -- ETF flags
    SUM(CASE WHEN etf_flag = 1                              THEN orders ELSE 0 END)  AS etf_orders,
    SUM(CASE WHEN etf_flag = 1 AND sub_product = 'MTF'      THEN orders ELSE 0 END)  AS mtf_etf_orders,
    SUM(CASE WHEN etf_flag = 1 AND platform = 'Stock_sip'   THEN orders ELSE 0 END)  AS etf_sip_orders,

    -- SIP
    SUM(CASE WHEN platform = 'Stock_sip' THEN orders ELSE 0 END)        AS sip_orders,

    CURRENT_TIMESTAMP + INTERVAL '5 hours 30 minutes' AS updated_at


FROM analytics_team.pml_product_orders_brokerage_table_v1
GROUP BY 1, 2
