-- Redash query export
-- id: 22753
-- name: TE # 2 -analytics_team.te_migration_mtf_fno [1k]
-- created_at: 2026-05-26T09:52:11.264Z
-- updated_at: 2026-05-26T11:50:41.733Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create table analytics_team.te_migration_mtf_fno as 
SELECT DISTINCT client_id::varchar AS mtu_user
FROM eq_summary.order_summary
WHERE traded_qty > 0
  AND good_till_days_date::date >= DATE_TRUNC('month', CURRENT_DATE)
  AND (segment = 'D'
  or product in ('F'))
 limit 1000
