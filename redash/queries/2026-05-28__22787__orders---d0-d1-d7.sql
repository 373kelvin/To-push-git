-- Redash query export
-- id: 22787
-- name: Orders - D0 D1 D7
-- created_at: 2026-05-28T09:56:36.523Z
-- updated_at: 2026-05-28T11:17:35.803Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
--CREATE OR REPLACE VIEW analytics_team.vw_order_summary_d0_d1_d7 AS

WITH base_orders AS (

    -------------------------------------------------------------------
    -- D1 + D7 Historical Orders
    -------------------------------------------------------------------
    SELECT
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

            ----------------------------------------------------------------
            -- D1 cutoff
            ----------------------------------------------------------------
            (
                order_date_time >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '1 day'
                AND order_date_time <  GETDATE() + interval '5 hours 30 minutes' - interval '1 day'
            )

            OR

            ----------------------------------------------------------------
            -- D7 cutoff
            ----------------------------------------------------------------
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

aggregated_orders AS (

    SELECT
        period,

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

        SUM(avg_traded_price * traded_qty) AS turnover

    FROM enriched_orders
    WHERE period IS NOT NULL
    GROUP BY 1
),

-- sip_data AS (

--     SELECT
--         CASE
--             WHEN dates::timestamp >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes')
--              AND dates::timestamp <  GETDATE() + interval '5 hours 30 minutes'
--             THEN 'D0'

--             WHEN dates::timestamp >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '1 day'
--              AND dates::timestamp <  GETDATE() + interval '5 hours 30 minutes' - interval '1 day'
--             THEN 'D1'

--             WHEN dates::timestamp >= date_trunc('day', GETDATE() + interval '5 hours 30 minutes') - interval '7 day'
--              AND dates::timestamp <  GETDATE() + interval '5 hours 30 minutes' - interval '7 day'
--             THEN 'D7'
--         END AS period,

--         SUM(total_deleted_sips) AS deleted_sip

--     FROM analytics_team.mf_active_sip_report
--     GROUP BY 1
-- ),

mf_orders_cte AS (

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

        COUNT(CASE
            WHEN pm_investment_type = 'SIP'
            THEN 1
        END) AS sip_orders,

        COUNT(CASE
            WHEN pm_investment_type = 'LUMPSUM'
            THEN 1
        END) AS lumpsum_orders,

        COUNT(*) AS mf_orders

    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND transaction_date IS NOT NULL

    GROUP BY 1
)

SELECT
    ao.*,
  --  sd.deleted_sip,
    COALESCE(mf.mf_orders, 0) AS mf_orders,
    COALESCE(mf.sip_orders, 0) AS sip_orders,
    COALESCE(mf.lumpsum_orders, 0) AS lumpsum_orders

FROM aggregated_orders ao

-- LEFT JOIN sip_data sd
--     ON ao.period = sd.period

LEFT JOIN mf_orders_cte mf
    ON ao.period = mf.period

ORDER BY
    CASE
        WHEN ao.period = 'D0' THEN 1
        WHEN ao.period = 'D1' THEN 2
        WHEN ao.period = 'D7' THEN 3
    END;
