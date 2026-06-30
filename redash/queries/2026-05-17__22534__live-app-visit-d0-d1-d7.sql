-- Redash query export
-- id: 22534
-- name: LIVE APP VISIT D0 D1 D7
-- created_at: 2026-05-17T17:38:10.166Z
-- updated_at: 2026-05-17T17:38:10.166Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    period as LIVE_USER_VISIT,
    COUNT(DISTINCT user_id) AS user_count
FROM (

    SELECT 'D0 ' || GETDATE() + INTERVAL '5 hours 30 minutes' AS period, user_id
    FROM pf_analytics.user_activity_track
    WHERE created_at >= date_trunc('day', GETDATE() + INTERVAL '5 hours 30 minutes')
      AND created_at <  GETDATE() + INTERVAL '5 hours 30 minutes'

    UNION ALL

    SELECT 'D1 ' || GETDATE() + INTERVAL '5 hours 30 minutes' - INTERVAL '1 day' AS period, user_id
    FROM pf_analytics.user_activity_track
    WHERE created_at >= date_trunc('day', GETDATE() + INTERVAL '5 hours 30 minutes') - INTERVAL '1 day'
      AND created_at <  GETDATE() + INTERVAL '5 hours 30 minutes' - INTERVAL '1 day'

    UNION ALL

    SELECT 'D7 ' || GETDATE() + INTERVAL '5 hours 30 minutes' - INTERVAL '7 days' AS period, user_id
    FROM pf_analytics.user_activity_track
    WHERE created_at >= date_trunc('day', GETDATE() + INTERVAL '5 hours 30 minutes') - INTERVAL '7 days'
      AND created_at <  GETDATE() + INTERVAL '5 hours 30 minutes' - INTERVAL '7 days'

) sub
GROUP BY period
ORDER BY
    CASE
        WHEN period LIKE 'D0%' THEN 1
        WHEN period LIKE 'D1%' THEN 2
        WHEN period LIKE 'D7%' THEN 3
    END;
