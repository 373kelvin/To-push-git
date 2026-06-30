-- Redash query export
-- id: 23421
-- name: Auto-Refresh Test — Hourly Active Users Today
-- created_at: 2026-06-27T22:54:25.076Z
-- updated_at: 2026-06-27T23:19:12.968Z
-- tags: monitoring, pratham, auto-refresh-test
-- categories: monitoring
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Test auto-refresh: distinct active users per hour for current IST date. Refreshes every 2 mins to verify live updates.
SELECT
    count(distinct user_id::varchar) AS activity_count
FROM pf_analytics.user_activity_track
WHERE created_at::date = (GETDATE() + INTERVAL '5 hours 30 minutes')::date;
