-- Redash query export
-- id: 22132
-- name: New Query
-- created_at: 2026-04-23T16:44:13.571Z
-- updated_at: 2026-04-23T16:44:13.571Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH unified_base AS (

    SELECT 
        u.user_id::varchar,

        -- Flags
        MAX(CASE WHEN ir.financial_product = 'EQUITY'
                  AND ir.sub_product = 'CASH'
             THEN 1 ELSE 0 END) AS is_ir_cash,

        MAX(CASE WHEN ir.sub_product = 'MTF'
                  AND ir.status = 'ACTIVE'
             THEN 1 ELSE 0 END) AS is_mtf_active,

        MAX(CASE WHEN ir.readiness_date::date = CURRENT_DATE
             THEN 1 ELSE 0 END) AS is_ir_today,

        -- Activity
        MAX(CASE WHEN date(act.created_at) >= date_trunc('month', CURRENT_DATE)
             THEN 1 ELSE 0 END) AS is_active_mtd,

        -- Trades (Today)
        MAX(CASE WHEN ord.trade_dt = CURRENT_DATE
             THEN 1 ELSE 0 END) AS traded_today,

        -- Trades (MTD)
        MAX(CASE WHEN ord.trade_dt >= date_trunc('month', CURRENT_DATE)
             THEN 1 ELSE 0 END) AS traded_mtd,

        -- MTF traded today
        MAX(CASE WHEN ord.trade_dt = CURRENT_DATE
                  AND ord.product = 'F'
             THEN 1 ELSE 0 END) AS mtf_traded_today

    FROM (SELECT user_id::varchar FROM mf_paytmmoney.ir_users
UNION
SELECT client_id::varchar FROM eq_summary.order_summary
UNION
SELECT user_id::varchar FROM pf_analytics.user_activity_track) u

    LEFT JOIN mf_paytmmoney.ir_users ir
        ON u.user_id = ir.user_id

    LEFT JOIN (
        -- Normalize all trades here
        SELECT 
            client_id::varchar,
            good_till_days_date::date AS trade_dt,
            NULL AS product
        FROM eq_summary.order_summary
        WHERE traded_qty > 0

        UNION ALL

        SELECT 
            eq_client_id::varchar,
            eq_good_till_date::date,
            eq_product_id
        FROM eq_mo_oms.eq_orders
        WHERE eq_total_traded_qty > 0
          AND eq_cf_flag != '-1'
          AND eq_msg_code = '2222'

        UNION ALL

        SELECT 
            drv_client_id::varchar,
            drv_good_till_date::date,
            NULL
        FROM eq_mo_oms.drv_orders
        WHERE drv_total_traded_qty > 0
          AND drv_cf_flag != '-1'
          AND drv_msg_code = '2222'
    ) ord
        ON u.user_id = ord.client_id

    LEFT JOIN pf_analytics.user_activity_track act
        ON u.user_id = act.user_id

    GROUP BY 1
)

SELECT

    -- 🔹 DTU
    COUNT(DISTINCT CASE WHEN traded_today = 1 THEN user_id END) AS todays_dtu,

    -- 🔹 DTU MTF Activated
    COUNT(DISTINCT CASE 
        WHEN traded_today = 1 AND is_mtf_active = 1 
        THEN user_id END) AS todays_dtu_mtf_activated,

    -- 🔹 DTU MTF traded
    COUNT(DISTINCT CASE 
        WHEN mtf_traded_today = 1 
        THEN user_id END) AS todays_dtu_mtf_traded,

    -- 🔹 IR users today
    COUNT(DISTINCT CASE 
        WHEN is_ir_today = 1 
        THEN user_id END) AS ir_users_today,

    -- 🔹 MTU
    COUNT(DISTINCT CASE 
        WHEN traded_mtd = 1 
        THEN user_id END) AS mtu_today,

    -- 🔹 IR NOT TRADED MAU
    COUNT(DISTINCT CASE 
        WHEN is_ir_cash = 1
         AND traded_mtd = 0
         AND is_active_mtd = 1
        THEN user_id END) AS "MAU - IR Not Traded"

FROM unified_base;
