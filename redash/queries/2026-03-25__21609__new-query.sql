-- Redash query export
-- id: 21609
-- name: New Query
-- created_at: 2026-03-25T06:47:54.228Z
-- updated_at: 2026-03-25T06:53:04.479Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE  VIEW analytics_team.prt_future_trading_days_rnk AS

SELECT
calender_date AS trade_date,
month AS mnth,
ROW_NUMBER() OVER ( PARTITION BY month ORDER BY calender_date)  AS rnk
FROM analytics_team.prt_calendar
WHERE is_trading_day = 1
AND calender_date >= '2026-04-01'::DATE
ORDER BY 1, 2;
