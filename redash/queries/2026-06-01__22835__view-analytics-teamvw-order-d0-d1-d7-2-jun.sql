-- Redash query export
-- id: 22835
-- name: VIEW analytics_team.vw_order_d0_d1_d7 (2 jun)
-- created_at: 2026-06-01T12:11:38.355Z
-- updated_at: 2026-06-01T21:27:56.445Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH
trading_dates AS (
    SELECT DISTINCT
        DATE(order_date_time + interval '5 hours 30 minutes') AS tdate
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND order_date_time >= GETDATE() + interval '5 hours 30 minutes' - interval '15 days'
      AND order_date_time <  DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')
),
d1_date AS (
    SELECT MAX(tdate) AS dt
    FROM trading_dates
    WHERE tdate < DATE(GETDATE() + interval '5 hours 30 minutes')
),
d7_date AS (
    SELECT MAX(tdate) AS dt
    FROM trading_dates
    WHERE tdate <= DATE(GETDATE() + interval '5 hours 30 minutes') - 7
),
base_orders AS (
    -------------------------------------------------------------------
    -- D1 + D7 Historical Orders
    -------------------------------------------------------------------
    SELECT
        order_date_time,
        segment::VARCHAR            AS segment,
        product_name::VARCHAR       AS product_name,
        exch_order_no::VARCHAR      AS exch_order_no,
        exchange,
        txn_type::VARCHAR           AS order_type,
        instrument::VARCHAR         AS instrument,
        product::VARCHAR            AS product,
        custom_symbol::VARCHAR      AS custom_symbol,
        avg_traded_price,
        traded_qty,
        exch_instrument_type
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND DATE(order_date_time + interval '5 hours 30 minutes') IN (
            (SELECT dt FROM d1_date),
            (SELECT dt FROM d7_date)
          )
    UNION ALL
    -------------------------------------------------------------------
    -- D0 OMNE EQ Orders
    -------------------------------------------------------------------
    SELECT
        eq_good_till_date           AS order_date_time,
        eq_segment::VARCHAR,
        eq_product_id::VARCHAR,
        eq_exch_order_no::VARCHAR,
        eq_exch_id::VARCHAR,
        eq_buy_sell_ind::VARCHAR,
        eq_instrument_name::VARCHAR,
        eq_product_id::VARCHAR,
        eq_custom_symbol::VARCHAR,
        eq_avg_price,
        eq_total_traded_qty,
        eq_exch_instrument_type
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date >= DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')
      AND eq_good_till_date <  GETDATE() + interval '5 hours 30 minutes'
    UNION ALL
    -------------------------------------------------------------------
    -- D0 OMNE DRV Orders
    -------------------------------------------------------------------
    SELECT
        drv_good_till_date          AS order_date_time,
        drv_segment::VARCHAR,
        drv_product_id::VARCHAR,
        drv_exch_order_no::VARCHAR,
        drv_exch_id::VARCHAR,
        drv_buy_sell_ind::VARCHAR,
        drv_instrument_name::VARCHAR,
        drv_product_id::VARCHAR,
        drv_custom_symbol::VARCHAR,
        drv_avg_price,
        drv_total_traded_qty,
        NULL AS exch_instrument_type
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date >= DATE_TRUNC('day', GETDATE() + interval '5 hours 30 minutes')
      AND drv_good_till_date <  GETDATE() + interval '5 hours 30 minutes'
),
enriched_orders AS (
    SELECT
        order_date_time,
        segment,
        product_name,
        exch_order_no,
        exchange,
        order_type,
        instrument,
        product,
        avg_traded_price,
        traded_qty,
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
aggregated_orders AS (
    SELECT
        period,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F')                                      THEN exch_order_no END) AS eq_orders,
        COUNT(DISTINCT CASE WHEN segment = 'D'                                                                           THEN exch_order_no END) AS fo_orders,
        COUNT(DISTINCT CASE WHEN product_name IN ('MTF','F')                                                             THEN exch_order_no END) AS mtf_orders,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V')          THEN exch_order_no END) AS int_orders,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND exchange = 'NSE'                                                      THEN exch_order_no END) AS nse_fo,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND exchange = 'BSE'                                                      THEN exch_order_no END) AS bse_fo,
        COUNT(DISTINCT CASE WHEN instrument = 'OPTSTK'                                                                   THEN exch_order_no END) AS optstk_fo,
        COUNT(DISTINCT CASE WHEN instrument = 'FUTSTK'                                                                   THEN exch_order_no END) AS futstk_fo,
        COUNT(DISTINCT CASE WHEN instrument = 'OPTIDX'                                                                   THEN exch_order_no END) AS optidx_fo,
        COUNT(DISTINCT CASE WHEN instrument = 'FUTIDX'                                                                   THEN exch_order_no END) AS futidx_fo,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND order_type = 'B'                  THEN exch_order_no END) AS eq_buy_orders,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND order_type = 'S'                  THEN exch_order_no END) AS eq_sell_orders,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND order_type = 'B'                                                      THEN exch_order_no END) AS fo_buy_orders,
        COUNT(DISTINCT CASE WHEN segment = 'D' AND order_type = 'S'                                                      THEN exch_order_no END) AS fo_sell_orders,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V') AND order_type = 'B' THEN exch_order_no END) AS int_buy_orders,
        COUNT(DISTINCT CASE WHEN segment = 'E' AND product_name NOT IN ('MTF','F') AND product IN ('I','B','V') AND order_type = 'S' THEN exch_order_no END) AS int_sell_orders,
        COUNT(DISTINCT CASE WHEN product_name IN ('MTF','F') AND order_type = 'B'                                        THEN exch_order_no END) AS mtf_buy_orders,
        COUNT(DISTINCT CASE WHEN product_name IN ('MTF','F') AND order_type = 'S'                                        THEN exch_order_no END) AS mtf_sell_orders,
        SUM(avg_traded_price * traded_qty) AS turnover
    FROM enriched_orders
    WHERE period IS NOT NULL
    GROUP BY 1
)
SELECT
    ao.period || ' ' || CASE
        WHEN ao.period = 'D0'
        THEN TO_CHAR(GETDATE() + interval '5 hours 30 minutes', 'YYYY-MM-DD')
        WHEN ao.period LIKE 'D1%' OR ao.period LIKE 'D2%' OR ao.period LIKE 'D3%'
          OR ao.period LIKE 'D4%' OR ao.period LIKE 'D5%'
        THEN TO_CHAR((SELECT dt FROM d1_date), 'YYYY-MM-DD')
        ELSE TO_CHAR((SELECT dt FROM d7_date), 'YYYY-MM-DD')
    END AS period,
    ao.eq_orders,
    ao.fo_orders,
    ao.mtf_orders,
    ao.int_orders,
    ao.nse_fo,
    ao.bse_fo,
    ao.optstk_fo,
    ao.futstk_fo,
    ao.optidx_fo,
    ao.futidx_fo,
    ao.eq_buy_orders,
    ao.eq_sell_orders,
    ao.fo_buy_orders,
    ao.fo_sell_orders,
    ao.int_buy_orders,
    ao.int_sell_orders,
    ao.mtf_buy_orders,
    ao.mtf_sell_orders,
    ao.turnover
FROM aggregated_orders ao
ORDER BY
    CASE
        WHEN ao.period = 'D0' THEN 0
        WHEN ao.period = 'D' || DATEDIFF('day', (SELECT dt FROM d1_date), DATE(GETDATE() + interval '5 hours 30 minutes'))::VARCHAR THEN 1
        ELSE 2
    END;
