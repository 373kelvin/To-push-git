-- Redash query export
-- id: 22862
-- name: MTF winback (in processs)
-- created_at: 2026-06-03T08:14:46.251Z
-- updated_at: 2026-06-03T08:19:40.680Z
-- tags: (none)
-- categories: retention, mtf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH mtf_trade_dates AS (
    SELECT
        user_id,
        ucc,
        order_date,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY order_date DESC) AS rn
    FROM 
        analytics_team.user_wise_orders_daily_v2
    WHERE 
        mtf_orders > 0
),

mtf_reactivation AS (
    SELECT
        user_id,
        ucc,
        MAX(CASE WHEN rn = 1 THEN order_date END) AS last_mtf_trade_date,
        MAX(CASE WHEN rn = 2 THEN order_date END) AS second_last_mtf_trade_date
    FROM 
        mtf_trade_dates
    WHERE 
        rn <= 2
    GROUP BY 
        1, 2
),

mtf_summary AS (
    SELECT
        user_id,
        ucc,
        SUM(CASE WHEN mtf_orders > 0 AND order_date >= CURRENT_DATE - 90 THEN mtf_orders ELSE 0 END) AS mtf_orders_last_90d,
        SUM(CASE WHEN mtf_orders > 0 AND order_date >= CURRENT_DATE - 365 THEN mtf_orders ELSE 0 END) AS mtf_orders_last_365d
    FROM 
        analytics_team.user_wise_orders_daily_v2
    GROUP BY 
        1, 2
),

brokerage_summary AS (
    SELECT
        user_id,
        ucc,
        SUM(COALESCE(mtf_brokerage, 0)) AS total_mtf_brokerage,
        SUM(COALESCE(mtf_interest, 0)) AS total_mtf_interest
    FROM 
        analytics_team.user_wise_brokerage_daily_v2
    GROUP BY 
        1, 2
),

visit_summary AS (
    SELECT
        user_id,
        MAX(created_at::date) AS last_visit_date,
        COUNT(DISTINCT CASE WHEN created_at::date >= CURRENT_DATE - 30 THEN created_at::date END) AS visit_days_last_30d
    FROM 
        pf_analytics.user_activity_track
    GROUP BY 
        1
)

SELECT
    m.user_id,
    m.ucc,
    r.last_mtf_trade_date,
    r.second_last_mtf_trade_date,
    DATEDIFF(day, r.second_last_mtf_trade_date, r.last_mtf_trade_date) AS mtf_gap_days,
    CASE 
        WHEN r.second_last_mtf_trade_date IS NOT NULL 
         AND DATEDIFF(day, r.second_last_mtf_trade_date, r.last_mtf_trade_date) >= 90 
        THEN 1 ELSE 0 
    END AS mtf_reactivation_flag,
    m.mtf_orders_last_90d,
    m.mtf_orders_last_365d,
    b.total_mtf_brokerage,
    b.total_mtf_interest,
    v.last_visit_date,
    v.visit_days_last_30d
FROM 
    mtf_summary m
LEFT JOIN 
    mtf_reactivation r ON m.user_id = r.user_id AND m.ucc = r.ucc
LEFT JOIN 
    brokerage_summary b ON m.user_id = b.user_id AND m.ucc = b.ucc
LEFT JOIN 
    visit_summary v ON m.user_id = v.user_id
 where mtf_reactivation_flag = 1
LIMIT 10;
