-- Redash query export
-- id: 23261
-- name: New Query
-- created_at: 2026-06-19T11:04:58.831Z
-- updated_at: 2026-06-19T11:04:58.831Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT a.user_id as pml_user_id , readiness_date , last_visit
FROM (
    SELECT user_id , max(created_at) as last_visit
    FROM pf_analytics.user_activity_track
    WHERE created_at >= CURRENT_DATE - INTERVAL '1 year'
    group by 1 
) a
LEFT JOIN (
    SELECT
        user_id::varchar AS user_id,
        MIN(readiness_date::date) AS readiness_date
    FROM mf_paytmmoney.ir_users
    WHERE financial_product = 'EQUITY'
      AND sub_product = 'CASH'
    GROUP BY 1
) r
ON a.user_id::varchar = r.user_id
WHERE r.readiness_date IS NOT NULL
