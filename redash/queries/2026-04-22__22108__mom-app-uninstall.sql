-- Redash query export
-- id: 22108
-- name: MOM app uninstall
-- created_at: 2026-04-22T09:08:00.960Z
-- updated_at: 2026-04-22T12:05:54.440Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
DATE_TRUNC('month', updated_at)::date AS uninstall_month,
COUNT(DISTINCT user_id) AS uninstalls
FROM mf_communication.communication_user_device_mapping
WHERE active = 2
GROUP BY 1
ORDER BY 1
