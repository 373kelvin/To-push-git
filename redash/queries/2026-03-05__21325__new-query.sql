-- Redash query export
-- id: 21325
-- name: New Query
-- created_at: 2026-03-05T13:10:11.466Z
-- updated_at: 2026-03-05T13:10:11.466Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
WITH

current_month_value AS (
    SELECT TO_CHAR(GETDATE(), 'yyyy-mm') AS month
),

last_month_value AS (
    SELECT TO_CHAR(ADD_MONTHS(GETDATE(), -1), 'yyyy-mm') AS month
),

trading_data AS (
    SELECT
        CASE
            WHEN user_type = 'Business_react' THEN 'react'
            WHEN user_type = 'Dormant'        THEN 'dormant'
            WHEN user_type = 'repeat'         THEN 'repeat'
            ELSE user_type
        END AS user_type,
        COUNT(DISTINCT trading_day) AS cm_trading_days,
        SUM(cm_traded) AS cm_traded_till_date,
        SUM(lm_traded) AS lm_traded_till_date
    FROM ebu_daily_mis_CM_LM_Comparision_view_m6_bifctn
    GROUP BY 1
),

base_user_counts AS (
    SELECT
        ebu_base_type  AS user_type,
        COUNT(DISTINCT CASE 
            WHEN months = (SELECT month FROM current_month_value) 
            THEN user_id 
        END) AS cm_base_count,
        COUNT(DISTINCT CASE 
            WHEN months = (SELECT month FROM last_month_value) 
            THEN user_id 
        END) AS lm_base_count
    FROM analytics_team.ebu_base_mom_v4
    WHERE months >= TO_CHAR(ADD_MONTHS(DATE_TRUNC('month', GETDATE()), -1), 'yyyy-mm')
    GROUP BY 1
),

raw_visits AS (
    SELECT
        v4.ebu_base_type AS user_type,
        v4.months  AS month,
        COUNT(DISTINCT CASE
            WHEN act.activity_date >= DATE((SELECT month FROM current_month_value) || '-01')
             AND act.activity_date <= LAST_DAY(TO_DATE((SELECT month FROM current_month_value), 'yyyy-mm'))
            THEN act.user_id
        END)                                AS cm_visitors,
        COUNT(DISTINCT CASE
            WHEN act.activity_date >= DATE((SELECT month FROM last_month_value) || '-01')
             AND act.activity_date <= LAST_DAY(TO_DATE((SELECT month FROM last_month_value), 'yyyy-mm'))
            THEN act.user_id
        END)AS lm_visitors
    FROM (

        SELECT
            user_id::VARCHAR AS user_id,
            DATE(created_at) AS activity_date
        FROM pf_analytics.user_activity_track

        UNION ALL

        SELECT
            client_id::VARCHAR  AS user_id,
            DATE(good_till_days_date) AS activity_date
        FROM eq_summary.order_summary
        WHERE traded_qty > 0
    ) act
    JOIN analytics_team.ebu_base_mom_v4 v4
      ON act.user_id = v4.user_id::VARCHAR
    WHERE v4.months >= TO_CHAR(ADD_MONTHS(DATE_TRUNC('month', GETDATE()), -1), 'yyyy-mm')
      AND act.activity_date >= DATE((SELECT month FROM last_month_value) || '-01')
      AND act.activity_date <= LAST_DAY(TO_DATE((SELECT month FROM current_month_value), 'yyyy-mm'))
    GROUP BY 1, 2
),

visit_counts AS (
    SELECT
        user_type,
        SUM(CASE 
            WHEN month = (SELECT month FROM current_month_value) 
            THEN cm_visitors 
            ELSE 0 
        END) AS cm_visit_count,
        SUM(CASE 
            WHEN month = (SELECT month FROM last_month_value) 
            THEN lm_visitors 
            ELSE 0 
        END) AS lm_visit_count
    FROM raw_visits
    GROUP BY 1
)

SELECT
    (SELECT month FROM current_month_value) AS month,
    b.user_type,
    b.cm_base_count AS cm_base,
    t.cm_trading_days,
    COALESCE(v.cm_visit_count, 0) AS cm_users_visited,
    COALESCE(t.cm_traded_till_date, 0) AS cm_traded,
    b.lm_base_count AS lm_base,
    COALESCE(v.lm_visit_count, 0)   AS lm_users_visited,
    COALESCE(t.lm_traded_till_date, 0) AS lm_traded
FROM base_user_counts       b
LEFT JOIN trading_data t   
ON b.user_type = t.user_type
LEFT JOIN visit_counts v   
ON b.user_type = v.user_type
ORDER BY b.user_type;
