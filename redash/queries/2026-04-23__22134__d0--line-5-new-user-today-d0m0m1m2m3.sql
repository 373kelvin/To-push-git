-- Redash query export
-- id: 22134
-- name: D0- line 5 NEW USER today , D0,M0,m1,m2,m3+
-- created_at: 2026-04-23T17:30:03.063Z
-- updated_at: 2026-04-23T18:00:02.695Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH today_traders AS (
    SELECT eq_client_id::varchar AS client_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'
      AND eq_good_till_date::date = current_date
    GROUP BY 1

    UNION ALL

    SELECT drv_client_id::varchar AS client_id
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
      AND drv_good_till_date::date = current_date
    GROUP BY 1
),

historical_traders AS (
    SELECT DISTINCT client_id::varchar
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
),

ir_base AS (
    SELECT 
        user_id::varchar AS client_id,
        readiness_date::date AS readiness_date,
        date_trunc('month', readiness_date) AS readiness_month
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
),

final AS (
    SELECT 
        t.client_id,
        h.client_id AS hist_flag,
        i.readiness_date,
        i.readiness_month
    FROM today_traders t
    LEFT JOIN historical_traders h 
        ON t.client_id = h.client_id
    LEFT JOIN ir_base i 
        ON t.client_id = i.client_id
)

SELECT
    -- total new
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
        THEN client_id 
    END) AS new_users_today,

    -- D0 (IR today)
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
         AND readiness_date = current_date
        THEN client_id 
    END) AS new_users_d0,

    -- M0 (this month)
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
         AND readiness_month = date_trunc('month', current_date)
        THEN client_id 
    END) AS new_users_m0,

    -- M1
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
         AND readiness_month = date_trunc('month', current_date - interval '1 month')
        THEN client_id 
    END) AS new_users_m1,

    -- M2
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
         AND readiness_month = date_trunc('month', current_date - interval '2 month')
        THEN client_id 
    END) AS new_users_m2,

    -- M3+
    COUNT(DISTINCT CASE 
        WHEN hist_flag IS NULL 
         AND readiness_month < date_trunc('month', current_date - interval '2 month')
        THEN client_id 
    END) AS new_users_m3_plus

FROM final;
