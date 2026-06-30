-- Redash query export
-- id: 22306
-- name: funded amt & interest details for mentioned month
-- created_at: 2026-05-07T16:10:44.814Z
-- updated_at: 2026-05-07T16:16:21.406Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH months AS (
    SELECT DATE '2026-03-01' AS month_tag
    UNION ALL
    SELECT DATE '2026-04-01'
    UNION ALL
    SELECT DATE '2025-12-01'
),

funded AS (
SELECT
u.equity_ucc AS ucc,
DATE_TRUNC('month', sub.npt_archived_date)::DATE AS month_tag,
SUM(ABS(sub.NPT_NET_val)) AS funded_amount
FROM eq_mo_oms.net_position_table_archive sub
LEFT JOIN mf_paytmmoney.user_onboarding_details u
ON sub.NPT_client_id::VARCHAR = u.user_id::VARCHAR
WHERE sub.NPT_NET_QTY > 0
  AND sub.NPT_Prod_id = 'F'
 AND DATE_TRUNC('month', sub.npt_archived_date)::DATE IN (
SELECT month_tag FROM months
 )GROUP BY 1,2
),

interest AS (
SELECT ucc,
DATE_TRUNC('month', order_date)::DATE AS month_tag,
SUM(mtf_interest) AS mtf_interest
FROM analytics_team.user_wise_brokerage_daily_v2
WHERE DATE_TRUNC('month', order_date)::DATE IN (SELECT month_tag FROM months)
GROUP BY 1,2
)

SELECT
f.ucc,
f.month_tag,
f.funded_amount,
COALESCE(i.mtf_interest,0) AS mtf_interest
FROM funded f
LEFT JOIN interest i
ON f.ucc = i.ucc
AND f.month_tag = i.month_tag
ORDER BY f.month_tag DESC, f.ucc;
