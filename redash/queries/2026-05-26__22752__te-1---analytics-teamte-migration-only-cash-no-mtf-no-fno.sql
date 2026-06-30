-- Redash query export
-- id: 22752
-- name: TE # 1 - analytics_team.te_migration_only_cash_no_mtf_no_fno
-- created_at: 2026-05-26T09:52:07.696Z
-- updated_at: 2026-05-26T11:50:14.887Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create table analytics_team.te_migration_only_cash_no_mtf_no_fno as 

SELECT DISTINCT client_id::varchar AS mtu_user
FROM eq_summary.order_summary
WHERE traded_qty > 0
  AND good_till_days_date::date >= DATE_TRUNC('month', CURRENT_DATE)
  AND segment = 'E'
  AND product <> 'F'
  limit 5000
