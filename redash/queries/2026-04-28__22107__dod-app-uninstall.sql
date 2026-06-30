-- Redash query export
-- id: 22107
-- name: DOD app uninstall
-- created_at: 2026-04-22T09:05:50.390Z
-- updated_at: 2026-04-28T10:59:45.286Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
DATE(updated_at) AS uninstall_date,
COUNT(DISTINCT user_id) AS uninstalls
FROM mf_communication.communication_user_device_mapping
WHERE active <> 1
GROUP BY DATE(updated_at)
ORDER BY uninstall_date;
