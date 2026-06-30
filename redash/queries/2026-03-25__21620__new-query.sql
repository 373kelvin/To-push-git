-- Redash query export
-- id: 21620
-- name: New Query
-- created_at: 2026-03-25T10:21:23.500Z
-- updated_at: 2026-03-25T10:21:23.500Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE VIEW analytics_team.prt_future_trading_days_rnk AS
SELECT
      DATE(trade_dt)                                   AS trade_dt
    , TO_CHAR(trade_dt, 'yyyy-mm')                     AS mnth
    , ROW_NUMBER() OVER (
        PARTITION BY TO_CHAR(trade_dt, 'yyyy-mm')
        ORDER BY trade_dt
      )                                                AS rnk
FROM (
    SELECT DATEADD(DAY, num, '2026-04-01'::DATE) AS trade_dt
    FROM (
        SELECT ROW_NUMBER() OVER (ORDER BY 1) - 1 AS num
        FROM stl_scan
        LIMIT 1200
    ) seq
    WHERE DATEADD(DAY, num, '2026-04-01'::DATE) < '2029-04-01'::DATE
      AND EXTRACT(DOW FROM DATEADD(DAY, num, '2026-04-01'::DATE)) NOT IN (0, 6)
) dates
ORDER BY 1, 2;
