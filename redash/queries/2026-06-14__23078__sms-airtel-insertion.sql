-- Redash query export
-- id: 23078
-- name: SMS airtel insertion
-- created_at: 2026-06-14T01:49:19.976Z
-- updated_at: 2026-06-14T01:49:19.976Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
INSERT INTO analytics_team.sms_recon_data_airtel
SELECT * FROM  analytics_team.sms_recon_data_airtel_stg
