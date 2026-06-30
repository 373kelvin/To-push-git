-- Redash query export
-- id: 23111
-- name: analytics_team.table_order_summary_d0_d1_d7 (dt. 15 jun)
-- created_at: 2026-06-14T22:27:52.487Z
-- updated_at: 2026-06-17T15:58:06.468Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create table analytics_team.table_order_summary_d0_d1_d7_v2 AS



with trade_dates AS (
    SELECT
        DATEADD(minute, 330, GETDATE()) AS ist_now,
        MAX(order_date::DATE) AS prev_trading_day,
        (
            SELECT MAX(order_date::DATE)
            FROM analytics_team.user_wise_orders_daily_v2
            WHERE order_date::DATE < CURRENT_DATE - INTERVAL '6 day'
        ) AS last_week_trading_day,
        MAX(order_date::DATE)::TIMESTAMP
            + (DATEADD(minute, 330, GETDATE()) - DATEADD(minute, 330, GETDATE())::DATE::TIMESTAMP)
            AS prev_trading_day_ts,
        (
            SELECT MAX(order_date::DATE)
            FROM analytics_team.user_wise_orders_daily_v2
            WHERE order_date::DATE < CURRENT_DATE - INTERVAL '6 day'
        )::TIMESTAMP
            + (DATEADD(minute, 330, GETDATE()) - DATEADD(minute, 330, GETDATE())::DATE::TIMESTAMP)
            AS last_week_trading_day_ts
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE order_date::DATE < CURRENT_DATE
),

base_orders AS (

    -- D1
    SELECT
        client_id::VARCHAR AS client_id,
        order_date_time,
        segment::VARCHAR,
        product_name::VARCHAR,
        exch_order_no::VARCHAR,
        exchange,
        txn_type::VARCHAR AS order_type,
        instrument::VARCHAR,
        product::VARCHAR,
        custom_symbol::VARCHAR,
        avg_traded_price,
        traded_qty,
        exch_instrument_type
    FROM eq_summary.order_summary
    CROSS JOIN trade_dates td
    WHERE traded_qty > 0
      AND order_date_time >= td.prev_trading_day::TIMESTAMP
      AND order_date_time <= td.prev_trading_day_ts

    UNION ALL

    -- D7
    SELECT
        client_id::VARCHAR,
        order_date_time,
        segment::VARCHAR,
        product_name::VARCHAR,
        exch_order_no::VARCHAR,
        exchange,
        txn_type::VARCHAR AS order_type,
        instrument::VARCHAR,
        product::VARCHAR,
        custom_symbol::VARCHAR,
        avg_traded_price,
        traded_qty,
        exch_instrument_type
    FROM eq_summary.order_summary
    CROSS JOIN trade_dates td
    WHERE traded_qty > 0
      AND order_date_time >= td.last_week_trading_day::TIMESTAMP
      AND order_date_time <= td.last_week_trading_day_ts

    UNION ALL

    -- D0 OMNE EQ
    SELECT
        eq_client_id::VARCHAR,
        eq_internal_entry_date AS order_date_time,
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
    CROSS JOIN trade_dates td
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_internal_entry_date >= td.ist_now::DATE::TIMESTAMP
      AND eq_internal_entry_date <= td.ist_now

    UNION ALL

    -- D0 OMNE DRV
    SELECT
        drv_client_id::VARCHAR,
        drv_internal_entry_date AS order_date_time,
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
    CROSS JOIN trade_dates td
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
      AND drv_internal_entry_date >= td.ist_now::DATE::TIMESTAMP
      AND drv_internal_entry_date <= td.ist_now
),

enriched_orders AS (

    SELECT
        client_id,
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
            WHEN instrument LIKE '%OPT%'
             AND custom_symbol LIKE '%SENSEX%'
                THEN 'SENSEX'

            WHEN instrument LIKE '%OPT%'
             AND custom_symbol LIKE '%BANKNIFTY%'
                THEN 'BANKNIFTY'

            WHEN instrument LIKE '%OPT%'
             AND custom_symbol LIKE '%FINNIFTY%'
                THEN 'FINNIFTY'

            WHEN instrument LIKE '%OPT%'
             AND custom_symbol LIKE '%MIDCPNIFTY%'
                THEN 'MIDCPNIFTY'

            WHEN instrument LIKE '%OPT%'
             AND custom_symbol LIKE '%NIFTY%'
                THEN 'NIFTY'

            ELSE 'Others'
        END AS custom_symbols

    FROM base_orders
),

aggregated_orders AS (

    SELECT
       -- DATE_TRUNC('hour', order_date_time) AS order_date,
       order_date_time::DATE AS order_date,
       
        client_id AS user_id,

        ----------------------------------------------------------------
        -- ORDER COUNTS
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
            THEN exch_order_no
        END) AS eq_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
            THEN exch_order_no
        END) AS fo_orders,

        COUNT(DISTINCT CASE
            WHEN product_name IN ('MTF', 'F')
            THEN exch_order_no
        END) AS mtf_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
            THEN exch_order_no
        END) AS int_orders,

        ----------------------------------------------------------------
        -- EXCHANGE SPLIT
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'NSE'
            THEN exch_order_no
        END) AS nse_fo,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'BSE'
            THEN exch_order_no
        END) AS bse_fo,

        ----------------------------------------------------------------
        -- INSTRUMENT SPLIT
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN instrument = 'OPTSTK'
            THEN exch_order_no
        END) AS optstk_fo,

        COUNT(DISTINCT CASE
            WHEN instrument = 'FUTSTK'
            THEN exch_order_no
        END) AS futstk_fo,

        COUNT(DISTINCT CASE
            WHEN instrument = 'OPTIDX'
            THEN exch_order_no
        END) AS optidx_fo,

        COUNT(DISTINCT CASE
            WHEN instrument = 'FUTIDX'
            THEN exch_order_no
        END) AS futidx_fo,

        ----------------------------------------------------------------
        -- EQ BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND order_type = 'B'
            THEN exch_order_no
        END) AS eq_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND order_type = 'S'
            THEN exch_order_no
        END) AS eq_sell_orders,

        ----------------------------------------------------------------
        -- FO BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS fo_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS fo_sell_orders,

        ----------------------------------------------------------------
        -- INTRADAY BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
             AND order_type = 'B'
            THEN exch_order_no
        END) AS int_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
             AND order_type = 'S'
            THEN exch_order_no
        END) AS int_sell_orders,

        ----------------------------------------------------------------
        -- MTF BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN product_name IN ('MTF', 'F')
             AND order_type = 'B'
            THEN exch_order_no
        END) AS mtf_buy_orders,

        COUNT(DISTINCT CASE
            WHEN product_name IN ('MTF', 'F')
             AND order_type = 'S'
            THEN exch_order_no
        END) AS mtf_sell_orders,

        ----------------------------------------------------------------
        -- NSE FO BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'NSE'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS nse_fo_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'NSE'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS nse_fo_sell_orders,

        ----------------------------------------------------------------
        -- BSE FO BUY/SELL
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'BSE'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS bse_fo_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'BSE'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS bse_fo_sell_orders,

        ----------------------------------------------------------------
        -- SENSEX
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'SENSEX'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS sensex_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'SENSEX'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS sensex_sell_orders,

        ----------------------------------------------------------------
        -- BANKNIFTY
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'BANKNIFTY'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS banknifty_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'BANKNIFTY'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS banknifty_sell_orders,

        ----------------------------------------------------------------
        -- FINNIFTY
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'FINNIFTY'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS finnifty_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'FINNIFTY'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS finnifty_sell_orders,

        ----------------------------------------------------------------
        -- MIDCPNIFTY
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'MIDCPNIFTY'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS midcpnifty_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'MIDCPNIFTY'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS midcpnifty_sell_orders,

        ----------------------------------------------------------------
        -- NIFTY
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'NIFTY'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS nifty_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'NIFTY'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS nifty_sell_orders,

        ----------------------------------------------------------------
        -- OTHERS
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'Others'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS others_eq_fo_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND custom_symbols = 'Others'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS others_eq_fo_sell_orders,

        ----------------------------------------------------------------
        -- ETF
        ----------------------------------------------------------------
        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND exch_instrument_type = 'ETF'
             AND order_type = 'B'
            THEN exch_order_no
        END) AS etf_buy_orders,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND exch_instrument_type = 'ETF'
             AND order_type = 'S'
            THEN exch_order_no
        END) AS etf_sell_orders,

        ----------------------------------------------------------------
        -- TURNOVER
        ----------------------------------------------------------------
        
        MAX(order_date_time) AS last_order_time,
        SUM(avg_traded_price * traded_qty) AS turnover

    FROM enriched_orders
    GROUP BY 1, 2
),

-- sip_data AS (

--     SELECT
--         DATE(dates) AS sip_date,
--         SUM(active_sips) AS active_sip,
--         SUM(new_sips) AS newsips,
--         SUM(total_deleted_sips) AS deleted_sip
--     FROM analytics_team.mf_active_sip_report
--     GROUP BY 1
-- ),

mf_data AS (
    SELECT
        pm_user_id::VARCHAR AS user_id,
        transaction_date::DATE AS txn_date,
        COUNT(CASE WHEN pm_investment_type = 'SIP'     THEN 1 END) AS sip_done,
        COUNT(CASE WHEN pm_investment_type = 'LUMPSUM' THEN 1 END) AS lumpsum_done,
        COUNT(1) AS mf_txns
    FROM mf_transaction.mf_transaction
    CROSS JOIN trade_dates td
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND transaction_date IS NOT NULL
      AND (
            (transaction_date >= td.ist_now::DATE::TIMESTAMP        AND transaction_date < td.ist_now)
         OR (transaction_date >= td.prev_trading_day::TIMESTAMP      AND transaction_date < td.prev_trading_day_ts)
         OR (transaction_date >= td.last_week_trading_day::TIMESTAMP AND transaction_date < td.last_week_trading_day_ts)
      )
    GROUP BY 1, 2
)

SELECT
    ao.*,

    DENSE_RANK() OVER (
        ORDER BY DATE(ao.order_date) DESC
    ) AS rnk,
    
    mf.sip_done,
    mf.lumpsum_done,
    mf.mf_txns

    -- sd.active_sip,
    -- sd.newsips,
    -- sd.deleted_sip

FROM aggregated_orders ao
--LEFT JOIN sip_data sd  ON DATE(ao.order_date) = sd.sip_date
LEFT JOIN mf_data mf 
    ON ao.user_id = mf.user_id 
    AND DATE(ao.order_date) = mf.txn_date
