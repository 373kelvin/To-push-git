-- Redash query export
-- id: 22834
-- name: analytics_team.vw_user_d0_d1_d7 ( 2 jun )
-- created_at: 2026-06-01T11:57:11.980Z
-- updated_at: 2026-06-01T21:28:16.742Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW analytics_team.vw_user_d0_d1_d7 AS

WITH trading_dates AS (
    SELECT DISTINCT
        DATE(order_date_time + interval '5 hours 30 minutes') AS tdate
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND order_date_time >= GETDATE() + interval '5 hours 30 minutes' - interval '15 days'
      AND order_date_time <  DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')  -- exclude today
),

d1_date AS (
    SELECT MAX(tdate) AS dt                  -- most recent trading day before today = D1 fallback
    FROM trading_dates
    WHERE tdate < DATE(GETDATE() + interval '5 hours 30 minutes')
),

d7_date AS (
    SELECT MAX(tdate) AS dt                  -- most recent trading day that is >= 7 days ago
    FROM trading_dates
    WHERE tdate <= DATE(GETDATE() + interval '5 hours 30 minutes') - 7
),

-- ── Step 2: Pull raw orders for D0 + D1 + D7 only ────────────────
base_orders AS (

    -- D1 + D7 from order_summary
    SELECT
        client_id::VARCHAR          AS client_id,
        order_date_time,
        segment::VARCHAR            AS segment,
        product_name::VARCHAR       AS product_name,
        exchange,
        txn_type::VARCHAR           AS order_type,
        instrument::VARCHAR         AS instrument,
        product::VARCHAR            AS product,
        custom_symbol::VARCHAR      AS custom_symbol,
        exch_instrument_type
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND DATE(order_date_time + interval '5 hours 30 minutes') IN (
            (SELECT dt FROM d1_date),
            (SELECT dt FROM d7_date)
          )

    UNION ALL

    -- D0 EQ live orders
    SELECT
        eq_client_id::VARCHAR,
        eq_good_till_date,
        eq_segment::VARCHAR,
        eq_product_id::VARCHAR,
        eq_exch_id::VARCHAR,
        eq_buy_sell_ind::VARCHAR,
        eq_instrument_name::VARCHAR,
        eq_product_id::VARCHAR,
        eq_custom_symbol::VARCHAR,
        eq_exch_instrument_type
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date >= DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')
      AND eq_good_till_date <  GETDATE() + interval '5 hours 30 minutes'

    UNION ALL

    -- D0 DRV live orders
    SELECT
        drv_client_id::VARCHAR,
        drv_good_till_date,
        drv_segment::VARCHAR,
        drv_product_id::VARCHAR,
        drv_exch_id::VARCHAR,
        drv_buy_sell_ind::VARCHAR,
        drv_instrument_name::VARCHAR,
        drv_product_id::VARCHAR,
        drv_custom_symbol::VARCHAR,
        NULL
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date >= DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')
      AND drv_good_till_date <  GETDATE() + interval '5 hours 30 minutes'
),

-- ── Step 3: Tag each order with its period label ──────────────────
enriched_orders AS (
    SELECT
        client_id,
        order_date_time,
        segment,
        product_name,
        exchange,
        order_type,
        instrument,
        product,
        exch_instrument_type,

        CASE
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%SENSEX%'     THEN 'SENSEX'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%BANKNIFTY%'  THEN 'BANKNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%FINNIFTY%'   THEN 'FINNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%MIDCPNIFTY%' THEN 'MIDCPNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%NIFTY%'      THEN 'NIFTY'
            ELSE 'Others'
        END AS custom_symbols,

        CASE
            WHEN DATE(order_date_time + interval '5 hours 30 minutes') = DATE(GETDATE() + interval '5 hours 30 minutes')
            THEN 'D0'
            WHEN DATE(order_date_time + interval '5 hours 30 minutes') = (SELECT dt FROM d1_date)
            THEN 'D' || DATEDIFF('day', (SELECT dt FROM d1_date), DATE(GETDATE() + interval '5 hours 30 minutes'))::VARCHAR
            WHEN DATE(order_date_time + interval '5 hours 30 minutes') = (SELECT dt FROM d7_date)
            THEN 'D' || DATEDIFF('day', (SELECT dt FROM d7_date), DATE(GETDATE() + interval '5 hours 30 minutes'))::VARCHAR
        END AS period

    FROM base_orders
),


aggregated_users AS (
    SELECT
        period,

        COUNT(DISTINCT client_id)                                                           AS total_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product != 'F'          THEN client_id END) AS eq_users,
        COUNT(DISTINCT CASE WHEN segment = 'D'                             THEN client_id END) AS fo_users,
        COUNT(DISTINCT CASE WHEN product  = 'F'                            THEN client_id END) AS mtf_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V') THEN client_id END) AS int_users,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND exchange = 'NSE'        THEN client_id END) AS nse_fo_users,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND exchange = 'BSE'        THEN client_id END) AS bse_fo_users,
        COUNT(DISTINCT CASE WHEN instrument = 'OPTSTK'                     THEN client_id END) AS optstk_users,
        COUNT(DISTINCT CASE WHEN instrument = 'FUTSTK'                     THEN client_id END) AS futstk_users,
        COUNT(DISTINCT CASE WHEN instrument = 'OPTIDX'                     THEN client_id END) AS optidx_users,
        COUNT(DISTINCT CASE WHEN instrument = 'FUTIDX'                     THEN client_id END) AS futidx_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND order_type = 'B' THEN client_id END) AS eq_buy_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND order_type = 'S' THEN client_id END) AS eq_sell_users,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND order_type = 'B'        THEN client_id END) AS fo_buy_users,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND order_type = 'S'        THEN client_id END) AS fo_sell_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V') AND order_type = 'B' THEN client_id END) AS int_buy_users,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V') AND order_type = 'S' THEN client_id END) AS int_sell_users,
        COUNT(DISTINCT CASE WHEN product_name IN ('MTF','F') AND order_type = 'B'  THEN client_id END) AS mtf_buy_users,
        COUNT(DISTINCT CASE WHEN product_name IN ('MTF','F') AND order_type = 'S'  THEN client_id END) AS mtf_sell_users

    FROM enriched_orders
    WHERE period IS NOT NULL
    GROUP BY 1
)




SELECT
    au.period || ' ' || CASE
        WHEN au.period = 'D0'
        THEN TO_CHAR(GETDATE() + interval '5 hours 30 minutes', 'YYYY-MM-DD')
        WHEN au.period LIKE 'D1%' OR au.period LIKE 'D2%' OR au.period LIKE 'D3%'
          OR au.period LIKE 'D4%' OR au.period LIKE 'D5%'
        THEN TO_CHAR((SELECT dt FROM d1_date), 'YYYY-MM-DD')
        ELSE TO_CHAR((SELECT dt FROM d7_date), 'YYYY-MM-DD')
    END AS period,

    au.total_users,
    au.eq_users,
    au.fo_users,
    au.mtf_users,
    au.int_users,
    au.nse_fo_users,
    au.bse_fo_users,
    au.optstk_users,
    au.futstk_users,
    au.optidx_users,
    au.futidx_users,
    au.eq_buy_users,
    au.eq_sell_users,
    au.fo_buy_users,
    au.fo_sell_users,
    au.int_buy_users,
    au.int_sell_users,
    au.mtf_buy_users,
    au.mtf_sell_users

FROM aggregated_users au

ORDER BY
    CASE
        WHEN au.period = 'D0' THEN 0
        WHEN au.period = 'D' || DATEDIFF('day', (SELECT dt FROM d1_date), DATE(GETDATE() + interval '5 hours 30 minutes'))::VARCHAR THEN 1
        ELSE 2
    END;
