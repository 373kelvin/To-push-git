-- Redash query export
-- id: 22269
-- name: LTD bucket wise user count from base
-- created_at: 2026-05-07T04:28:14.858Z
-- updated_at: 2026-05-07T04:28:28.309Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
WITH base AS (
    SELECT
        a.user_id,
        CURRENT_DATE::date - a.last_trade_date::date AS LTD
    FROM analytics_team.ever_traded_users_behavoiour4 a
),

ltd_bucket AS (
    SELECT
        user_id,
        CASE 
            WHEN LTD <= 7 THEN '<=7 days'
            WHEN LTD BETWEEN 8 AND 15 THEN '7-15 days'
            WHEN LTD BETWEEN 16 AND 30 THEN '16-30 days'
            WHEN LTD BETWEEN 31 AND 60 THEN '30-60 days'
            WHEN LTD BETWEEN 61 AND 180 THEN '60-180 days'
            WHEN LTD BETWEEN 181 AND 360 THEN '180-360 days'
            WHEN LTD BETWEEN 361 AND 730 THEN '360-720 days'
            ELSE '>720 days'
        END AS ltd_bucket
    FROM base
)

SELECT
    ltd_bucket,
    COUNT(DISTINCT user_id) AS distinct_users
FROM ltd_bucket
GROUP BY 1
ORDER BY 1;
