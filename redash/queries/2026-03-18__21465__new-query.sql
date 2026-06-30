-- Redash query export
-- id: 21465
-- name: New Query
-- created_at: 2026-03-18T06:55:43.322Z
-- updated_at: 2026-03-18T06:55:43.322Z
-- tags: (none)
-- categories: onboarding
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    user_id,
    ir_ini_date,
     ir_ready_date,
    months,
    last_trade_date_asof,
    ebu_base_type
FROM (
    SELECT 
        e.user_id,
        u.ir_ini_date,
        u.ir_ready_date
        e.months,
        e.last_trade_date_asof,
        e.ebu_base_type,
        ROW_NUMBER() OVER (PARTITION BY e.user_id ORDER BY e.months desc) AS rn
    FROM analytics_team.ebu_base_mom_v4 e
    INNER JOIN (
        SELECT 
            user_id,
            ir_initiation_date::date AS ir_ini_date,
            ir_ready::date AS ir_ready_date
        FROM analytics_team.user_wise_onboarding
        WHERE ir_initiation_date >= '2025-09-01 00:00:00'
    ) u ON e.user_id = u.user_id
) ranked
WHERE rn = 1
ORDER BY user_id
LIMIT 100;
