-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-onboarding_funnel_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-onboarding_funnel_monthly
-- fetched_at: 2026-06-30 04:48:04
--
BEGIN;

TRUNCATE TABLE analytics_silver.mf_silver_user_isin_aum;

INSERT INTO analytics_silver.mf_silver_user_isin_aum
(
date,
user_id,
isin,
mf_asset_under_management,
mf_invested_amount,
unrealized_pnl,
unrealized_return_pct,
updated_at
)
SELECT
(CURRENT_DATE - 1)::DATE AS date,
p.user_id::VARCHAR AS user_id,
UPPER(TRIM(p.isin)) AS isin,
ROUND((p.total_allocated_units * n.nav)::NUMERIC(38,4), 4) AS mf_asset_under_management,
ROUND(COALESCE(p.total_invested_amount, 0)::NUMERIC(38,4), 4) AS mf_invested_amount,
ROUND(
(
(p.total_allocated_units * n.nav)
- COALESCE(p.total_invested_amount, 0)
)::NUMERIC(38,4),
4
) AS unrealized_pnl,
ROUND(
CASE
WHEN COALESCE(p.total_invested_amount, 0) = 0 THEN NULL
ELSE (
(
(p.total_allocated_units * n.nav)
- COALESCE(p.total_invested_amount, 0)
) * 100.0
) / p.total_invested_amount
END::NUMERIC(38,4),
4
) AS unrealized_return_pct,
CURRENT_TIMESTAMP AS updated_at
FROM mf_portfolio.portfolio_schemeview p
INNER JOIN mf_portfolio.portfolio_latest_nav_info n
ON UPPER(TRIM(p.isin)) = UPPER(TRIM(n.isin))
WHERE COALESCE(p.total_allocated_units, 0) > 0
AND n.nav IS NOT NULL
AND n.nav > 0
AND p.user_id IS NOT NULL
AND p.isin IS NOT NULL;

COMMIT;
