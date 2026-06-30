-- Redash query export
-- id: 22754
-- name: TE 3# req
-- created_at: 2026-05-26T10:05:39.133Z
-- updated_at: 2026-05-26T10:05:52.478Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT DISTINCT client_id::varchar AS mtu_user
FROM eq_summary.order_summary
WHERE traded_qty > 0
  AND good_till_days_date::date >= DATE_TRUNC('month', CURRENT_DATE)
  AND client_id::varchar NOT IN (
    SELECT mtu_user FROM analytics_team.te_migration_only_cash_no_mtf_no_fno
)
AND client_id::varchar NOT IN (
    SELECT mtu_user FROM analytics_team.te_migration_mtf_fno
);
