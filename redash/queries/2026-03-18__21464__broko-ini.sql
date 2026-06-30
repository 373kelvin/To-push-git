-- Redash query export
-- id: 21464
-- name: broko ini
-- created_at: 2026-03-18T06:31:05.116Z
-- updated_at: 2026-03-18T06:31:05.116Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    e.user_id,
    u.ir_ini_date,
    e.months,
    e.last_trade_date_asof,
    e.ebu_base_type
FROM analytics_team.ebu_base_mom_v4 e
INNER JOIN (
    SELECT 
        user_id,
        ir_initiation_date::date AS ir_ini_date
    FROM analytics_team.user_wise_onboarding
    WHERE ir_initiation_date >= '2025-09-01 00:00:00'
) u ON e.user_id = u.user_id
ORDER BY e.user_id, e.months
LIMIT 100;
