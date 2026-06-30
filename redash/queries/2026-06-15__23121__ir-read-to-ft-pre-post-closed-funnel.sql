-- Redash query export
-- id: 23121
-- name: IR read to ft pre post closed funnel
-- created_at: 2026-06-15T10:21:49.315Z
-- updated_at: 2026-06-15T12:35:45.364Z
-- tags: (none)
-- categories: funnel, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH live_orders AS (
    SELECT
        eq_client_id::varchar AS user_id,
        eq_order_no::varchar AS order_no,
        eq_good_till_date::date AS ft_date,
        eq_good_till_date AS order_creation_time
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_cf_flag != '-1'
      AND eq_msg_code = '2222'

    UNION ALL

    SELECT
        drv_client_id::varchar AS user_id,
        drv_order_no::varchar AS order_no,
        drv_good_till_date::date AS ft_date,
        drv_good_till_date AS order_creation_time
    FROM eq_mo_oms.drv_orders
    WHERE drv_total_traded_qty > 0
      AND drv_cf_flag != '-1'
      AND drv_msg_code = '2222'
),

historical_orders AS (
    SELECT
        client_id::varchar AS user_id,
        order_no::varchar AS order_no,
        good_till_days_date::date AS ft_date,
        order_creation_time
    FROM eq_summary.order_summary
    WHERE traded_qty > 0
      AND good_till_days_date::date < current_date
),

all_orders AS (
    SELECT * FROM live_orders
    UNION ALL
    SELECT * FROM historical_orders
),

ir AS (
    SELECT
        CAST(user_id AS varchar) AS user_id,
        DATE(readiness_date) AS ir_ready_date
    FROM mf_paytmmoney.ir_users
   where financial_product = 'EQUITY'
   and sub_product = 'CASH'
    
    
),

first_trade AS (
    SELECT
        user_id,
        ft_date,
        order_creation_time,
        order_no,
        pre_post
    FROM (
        SELECT
            a.user_id,
            a.ft_date,
            a.order_creation_time,
            a.order_no,
            CASE
                WHEN b.oms_order_no IS NOT NULL THEN 'pre'
                ELSE 'post'
            END AS pre_post,
            ROW_NUMBER() OVER (
                PARTITION BY a.user_id
                ORDER BY a.ft_date ASC, a.order_creation_time ASC
            ) AS rn
        FROM all_orders a
        LEFT JOIN eq_fo_charter.hold_orders b
            ON a.order_no = b.oms_order_no
    ) t
    WHERE rn = 1
   -- and ft_date = '2026-06-15'
),

base as (
    select
        ir.ir_ready_date,
        ir.user_id,
        ft.ft_date,
        ft.pre_post
    from ir
    left join first_trade ft
        on ir.user_id = ft.user_id
        and ft.ft_date = ir.ir_ready_date
        and ft.ft_date >= '2025-10-01'   
)

SELECT
    ir_ready_date,
    COUNT(DISTINCT user_id) AS ir_users,
    COUNT(DISTINCT CASE WHEN ft_date IS NOT NULL THEN user_id END) AS ft_total,
    COUNT(DISTINCT CASE WHEN pre_post = 'pre' THEN user_id END) AS ft_pre,
    COUNT(DISTINCT CASE WHEN pre_post = 'post' THEN user_id END) AS ft_post
FROM base
GROUP BY 1
ORDER BY 1 desc;
