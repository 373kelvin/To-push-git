-- Redash query export
-- id: 22490
-- name: New Query
-- created_at: 2026-05-15T06:17:09.282Z
-- updated_at: 2026-05-15T06:17:09.282Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    --COUNT(DISTINCT user_id)     AS total_users,
    user_id,
    SUM(total_revenue)          AS total_revenue,
    SUM(total_brokerage)        AS total_brokerage,

    SUM(fno_brokerage)          AS fno_brokerage,
    SUM(eq_brokerage)           AS eq_brokerage,
    SUM(mtf_brokerage)          AS mtf_brokerage,
    SUM(mtf_interest)           AS mtf_interest,
    SUM(etf_brokerage)          AS etf_brokerage,
    SUM(int_brokerage)          AS int_brokerage,
    SUM(t5_brokerage)           AS t5_brokerage

FROM analytics_team.user_wise_brokerage_daily_v2
WHERE order_date BETWEEN '2026-03-01' AND '2026-03-31'
and user_id = 295434473
group by 1
