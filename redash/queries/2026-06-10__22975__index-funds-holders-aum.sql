-- Redash query export
-- id: 22975
-- name: Index funds holders AUM
-- created_at: 2026-06-10T13:10:30.752Z
-- updated_at: 2026-06-10T13:31:04.465Z
-- tags: (none)
-- categories: mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT a.user_id,a.isin_name,
a.total_allocated_units * b.nav AS scheme_aum
FROM mf_portfolio.portfolio_schemeview a
LEFT JOIN mf_portfolio.portfolio_latest_nav_info b
ON a.isin = b.isin
WHERE LOWER(a.isin_name) LIKE '%index%'
AND a.total_allocated_units > 0;
