-- Redash query export
-- id: 21614
-- name: prt_future_trading_days_rnk : VW for past future trading day
-- created_at: 2026-03-25T08:23:22.193Z
-- updated_at: 2026-03-25T10:44:36.375Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE  VIEW analytics_team.prt_future_trading_days_rnk AS

SELECT
calender_date AS trade_date,
month AS mnth,
ROW_NUMBER() OVER ( PARTITION BY month ORDER BY calender_date)  AS rnk
FROM analytics_team.prt_calendar
WHERE is_trading_day = 1
--AND calender_date >= '2026-01-01'::DATE
ORDER BY 1, 2;


----- TO EVER CHECK FOR A MISMATCH -----

-- SELECT
--       a.trade_dt
--     , a.mnth
--     , a.rnk
--     , b.trade_date
--     , b.mnth    AS future_mnth
--     , b.rnk     AS future_rnk
--     , CASE
--         WHEN b.trade_date IS NULL           THEN 'MISSING IN FUTURE TABLE'
--         WHEN a.mnth  != b.mnth              THEN 'MONTH MISMATCH'
--         WHEN a.rnk   != b.rnk               THEN 'RANK MISMATCH'
--         ELSE 'MISMATCH'
--       END AS issue
-- FROM analytics_team.prt_trading_days_rnk a
-- LEFT JOIN analytics_team.prt_future_trading_days_rnk b
--     ON a.trade_dt = b.trade_date
-- WHERE a.trade_dt >= (SELECT MIN(trade_date) FROM analytics_team.prt_future_trading_days_rnk)
--   AND a.trade_dt <= (SELECT MAX(trade_dt)   FROM analytics_team.prt_trading_days_rnk)
--   AND NOT (
--         a.trade_dt = b.trade_date
--     AND a.mnth     = b.mnth
--     AND a.rnk      = b.rnk
--   )
-- ORDER BY a.trade_dt;
