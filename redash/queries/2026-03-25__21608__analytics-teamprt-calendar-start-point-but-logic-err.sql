-- Redash query export
-- id: 21608
-- name: analytics_team.prt_calendar start point ( but logic err)
-- created_at: 2026-03-25T06:47:50.763Z
-- updated_at: 2026-03-25T10:22:44.024Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
CREATE TABLE analytics_team.prt_calendar   AS
SELECT
      DATEADD(DAY, num, '2024-04-01'::DATE)::DATE                     AS calender_date
    , TO_CHAR(DATEADD(DAY, num, '2024-04-01'::DATE)::DATE, 'yyyy-mm') AS month
    , EXTRACT(DOW FROM DATEADD(DAY, num, '2024-04-01'::DATE)::DATE)   AS day_of_week
    , CASE 
        WHEN EXTRACT(DOW FROM DATEADD(DAY, num, '2024-04-01'::DATE)::DATE) IN (0,6) 
        THEN 0 ELSE 1 
      END                                                               AS is_trading_day
FROM (
    SELECT ROW_NUMBER() OVER (ORDER BY 1) - 1 AS num
    FROM stl_scan
    LIMIT 2192
) seq
WHERE DATEADD(DAY, num, '2024-04-01'::DATE)::DATE <= '2030-12-31'::DATE;
