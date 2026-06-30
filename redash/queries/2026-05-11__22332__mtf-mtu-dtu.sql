-- Redash query export
-- id: 22332
-- name: MTF MTU DTU
-- created_at: 2026-05-08T20:48:55.798Z
-- updated_at: 2026-05-11T04:44:17.570Z
-- tags: (none)
-- categories: mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH live_mtf_users AS (
    SELECT DISTINCT eq_client_id::varchar AS user_id
    FROM eq_mo_oms.eq_orders
    WHERE eq_total_traded_qty > 0
      AND eq_msg_code = 2222
      AND eq_product_id = 'F'
      AND eq_cf_flag != '-1'
      AND eq_good_till_date::date = CURRENT_DATE
),

traded_users AS (
    SELECT DISTINCT user_id
    FROM analytics_team.user_wise_orders_daily_v2
    WHERE DATE_TRUNC('month', order_date) = DATE_TRUNC('month', CURRENT_DATE)
      AND mtf_orders > 0
),

combined_users AS (
    SELECT user_id FROM live_mtf_users
    UNION
    SELECT user_id FROM traded_users
)

SELECT 
    (SELECT COUNT(*) FROM live_mtf_users) AS live_mtf_count,
    (SELECT COUNT(*) FROM combined_users)   AS monthly_mtf_count
 --   (SELECT COUNT(*) FROM combined_users) AS total_distinct_mtf_users;
