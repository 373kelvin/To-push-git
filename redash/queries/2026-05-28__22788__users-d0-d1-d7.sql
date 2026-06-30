-- Redash query export
-- id: 22788
-- name: users D0 D1 D7
-- created_at: 2026-05-28T10:37:08.842Z
-- updated_at: 2026-05-28T10:37:08.842Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW analytics_team.vw_user_summary_d0_d1_d7 AS

WITH base_orders AS (

    -------------------------------------------------------------------
    -- D1 + D7 Historical Orders
    -------------------------------------------------------------------
    SELECT
        client_id::VARCHAR AS client_id,
        order_date_time,
        segment::VARCHAR AS segment,
        product_name::VARCHAR AS product_name,
        exch_order_no::VARCHAR AS exch_order_no,
        exchange,
        txn_type::VARCHAR AS order_type,
        instrument::VARCHAR AS instrument,
        product::VARCHAR AS product,
        custom_symbol::VARCHAR AS custom_symbol,
        avg_traded_price,
        traded_qty,
        exch_instrument_type
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND (
            (
                order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '1 day'
                AND order_date_time <  GETDATE() + interval '5 hours 30 minutes' - interval '1 day'
            )
            OR
            (
                order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '7 day'
                AND order_date_time <  GETDATE() + interval '5 hours 30 minutes' - interval '7 day'
            )
      )

    UNION ALL

    -------------------------------------------------------------------
    -- D0 OMNE EQ Orders
    -------------------------------------------------------------------
    SELECT
        eq_client_id::VARCHAR,
        eq_good_till_date AS order_date_time,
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
      AND eq_good_till_date >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes')
      AND eq_good_till_date <  GETDATE() + interval '5 hours 30 minutes'

    UNION ALL

    -------------------------------------------------------------------
    -- D0 OMNE DRV Orders
    -------------------------------------------------------------------
    SELECT
        drv_client_id::VARCHAR,
        drv_good_till_date AS order_date_time,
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
      AND drv_good_till_date >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes')
      AND drv_good_till_date <  GETDATE() + interval '5 hours 30 minutes'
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
        exch_instrument_type,

        CASE
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%SENSEX%'    THEN 'SENSEX'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%BANKNIFTY%' THEN 'BANKNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%FINNIFTY%'  THEN 'FINNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%MIDCPNIFTY%'THEN 'MIDCPNIFTY'
            WHEN instrument LIKE '%OPT%' AND custom_symbol LIKE '%NIFTY%'     THEN 'NIFTY'
            ELSE 'Others'
        END AS custom_symbols,

        CASE
            WHEN order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes')
             AND order_date_time <  GETDATE() + interval '5 hours 30 minutes'
            THEN 'D0'

            WHEN order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '1 day'
             AND order_date_time <  GETDATE() + interval '5 hours 30 minutes' - interval '1 day'
            THEN 'D1'

            WHEN order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '7 day'
             AND order_date_time <  GETDATE() + interval '5 hours 30 minutes' - interval '7 day'
            THEN 'D7'
        END AS period

    FROM base_orders
),

aggregated_users AS (

    SELECT
        period,

        COUNT(DISTINCT client_id) AS total_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product NOT IN ('F')
            THEN client_id
        END) AS eq_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
            THEN client_id
        END) AS fo_users,

        COUNT(DISTINCT CASE
            WHEN product IN ('F')
            THEN client_id
        END) AS mtf_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
            THEN client_id
        END) AS int_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'NSE'
            THEN client_id
        END) AS nse_fo_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND exchange = 'BSE'
            THEN client_id
        END) AS bse_fo_users,

        COUNT(DISTINCT CASE
            WHEN instrument = 'OPTSTK'
            THEN client_id
        END) AS optstk_users,

        COUNT(DISTINCT CASE
            WHEN instrument = 'FUTSTK'
            THEN client_id
        END) AS futstk_users,

        COUNT(DISTINCT CASE
            WHEN instrument = 'OPTIDX'
            THEN client_id
        END) AS optidx_users,

        COUNT(DISTINCT CASE
            WHEN instrument = 'FUTIDX'
            THEN client_id
        END) AS futidx_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND order_type = 'B'
            THEN client_id
        END) AS eq_buy_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND order_type = 'S'
            THEN client_id
        END) AS eq_sell_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND order_type = 'B'
            THEN client_id
        END) AS fo_buy_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'D'
             AND order_type = 'S'
            THEN client_id
        END) AS fo_sell_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
             AND order_type = 'B'
            THEN client_id
        END) AS int_buy_users,

        COUNT(DISTINCT CASE
            WHEN segment = 'E'
             AND product_name NOT IN ('MTF', 'F')
             AND product IN ('I', 'B', 'V')
             AND order_type = 'S'
            THEN client_id
        END) AS int_sell_users,

        COUNT(DISTINCT CASE
            WHEN product_name IN ('MTF', 'F')
             AND order_type = 'B'
            THEN client_id
        END) AS mtf_buy_users,

        COUNT(DISTINCT CASE
            WHEN product_name IN ('MTF', 'F')
             AND order_type = 'S'
            THEN client_id
        END) AS mtf_sell_users

    FROM enriched_orders
    WHERE period IS NOT NULL
    GROUP BY 1
),

mf_users_cte AS (

    SELECT
        CASE
            WHEN transaction_date >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes')
             AND transaction_date <  GETDATE() + interval '5 hours 30 minutes'
            THEN 'D0'

            WHEN transaction_date >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '1 day'
             AND transaction_date <  GETDATE() + interval '5 hours 30 minutes' - interval '1 day'
            THEN 'D1'

            WHEN transaction_date >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '7 day'
             AND transaction_date <  GETDATE() + interval '5 hours 30 minutes' - interval '7 day'
            THEN 'D7'
        END AS period,

        COUNT(DISTINCT CASE
            WHEN pm_investment_type = 'SIP'
            THEN pm_user_id
        END) AS sip_users,

        COUNT(DISTINCT CASE
            WHEN pm_investment_type = 'LUMPSUM'
            THEN pm_user_id
        END) AS lumpsum_users,

        COUNT(DISTINCT pm_user_id) AS mf_users

    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND transaction_date IS NOT NULL

    GROUP BY 1
)

SELECT
    CASE
        WHEN au.period = 'D0' THEN 'D0 ' || (GETDATE() + interval '5 hours 30 minutes')
        WHEN au.period = 'D1' THEN 'D1 ' || (GETDATE() + interval '5 hours 30 minutes' - interval '1 day')
        WHEN au.period = 'D7' THEN 'D7 ' || (GETDATE() + interval '5 hours 30 minutes' - interval '7 days')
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
    au.mtf_sell_users,
    COALESCE(mf.mf_users,      0) AS mf_users,
    COALESCE(mf.sip_users,     0) AS sip_users,
    COALESCE(mf.lumpsum_users, 0) AS lumpsum_users

FROM aggregated_users au
LEFT JOIN mf_users_cte mf
    ON au.period = mf.period

ORDER BY
    CASE
        WHEN au.period LIKE 'D0%' THEN 1
        WHEN au.period LIKE 'D1%' THEN 2
        WHEN au.period LIKE 'D7%' THEN 3
    END;
