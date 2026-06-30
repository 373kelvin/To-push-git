-- Redash query export
-- id: 21375
-- name: New Query
-- created_at: 2026-03-11T06:25:44.256Z
-- updated_at: 2026-03-11T06:25:44.256Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
    order_date,
    SUM(total_brokerage) as total_brokerage
FROM analytics_team.vw_finance_daily_mis_without_user_details
GROUP BY 1
ORDER BY order_date DESC
LIMIT 210;
