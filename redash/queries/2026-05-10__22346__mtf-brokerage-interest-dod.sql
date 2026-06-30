-- Redash query export
-- id: 22346
-- name: MTF Brokerage , Interest DOD
-- created_at: 2026-05-10T20:31:43.828Z
-- updated_at: 2026-05-10T20:38:11.166Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    date(order_date) AS trade_date,
    SUM(mtf_interest) AS total_interest,
    SUM(mtf_brokerage)AS total_brokerage,
    isNull(SUM(mtf_interest),0) + isNull(SUM(mtf_brokerage),0) AS total_revenue
FROM analytics_team.user_wise_brokerage_daily_v2
WHERE to_char(date(order_date),'yyyy-mm') = to_char(current_date,'yyyy-mm')
  AND (mtf_interest > 0 OR mtf_brokerage > 0)
GROUP BY 1
ORDER BY 1 desc ;
