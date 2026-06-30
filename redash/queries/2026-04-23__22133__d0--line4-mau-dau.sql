-- Redash query export
-- id: 22133
-- name: D0- line4 MAU DAU
-- created_at: 2026-04-23T17:12:07.988Z
-- updated_at: 2026-04-23T17:57:54.332Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH ir_base AS (
    SELECT 
        user_id::varchar AS user_id,
        MIN(readiness_date) AS ir_ready
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
    GROUP BY 1
),

orders AS (
    SELECT DISTINCT user_id
    FROM analytics_team.order_summary_with_live_view_dod
),

activity AS (
    SELECT 
        user_id,
        DATE(created_at) AS activity_date,
        TO_CHAR(DATE(created_at), 'yyyy-mm') AS activity_month
    FROM pf_analytics.user_activity_track
)

SELECT
    COUNT(DISTINCT CASE 
        WHEN o.user_id IS NULL 
         AND a.activity_month = TO_CHAR(DATE(GETDATE()), 'yyyy-mm')
        THEN b.user_id 
    END) AS "MAU_IR_NOT_TRADED",

    COUNT(DISTINCT CASE 
        WHEN o.user_id IS NULL 
         AND a.activity_date = DATE(GETDATE())
        THEN b.user_id 
    END) AS "DAU_IR_NOT_TRADED"

FROM ir_base b
LEFT JOIN orders o 
    ON b.user_id = o.user_id
LEFT JOIN activity a 
    ON b.user_id = a.user_id;
