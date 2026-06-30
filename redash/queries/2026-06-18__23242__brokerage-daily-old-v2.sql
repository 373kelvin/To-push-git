-- Redash query export
-- id: 23242
-- name: Brokerage daily OLD v2
-- created_at: 2026-06-18T19:50:57.303Z
-- updated_at: 2026-06-18T20:15:13.685Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    
    DATE_TRUNC('month', order_date)::date AS month,
    SUM(total_revenue) AS total_revenue,
    SUM(total_brokerage) AS total_brokerage,
    SUM(fno_brokerage) AS fno_brokerage,
    SUM(eq_brokerage) AS eq_brokerage,
    SUM(mtf_brokerage) AS mtf_brokerage,
    SUM(mtf_interest) AS mtf_interest,
    SUM(etf_brokerage) AS etf_brokerage,
    SUM(int_brokerage) AS int_brokerage,
    SUM(t5_brokerage) AS t5_brokerage
FROM analytics_team.user_wise_brokerage_daily_v2
GROUP BY 1
ORDER BY month desc
limit 12
