-- Redash query export
-- id: 22673
-- name: AG : ETF AUM Overall Counter
-- created_at: 2026-05-21T17:34:23.019Z
-- updated_at: 2026-05-21T17:35:30.933Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    COUNT(DISTINCT user_id) AS aum_holders,
    COUNT(DISTINCT isin) AS etf_schemes,
    ROUND(SUM(holding_quantity * close_price) / 10000000, 2) AS total_aum_cr
FROM analytics_team.rms_client_security_limit_master
WHERE isin LIKE 'INF%'
  AND holding_quantity > 0
