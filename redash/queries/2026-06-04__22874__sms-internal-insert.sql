-- Redash query export
-- id: 22874
-- name: SMS internal insert
-- created_at: 2026-06-04T04:51:37.562Z
-- updated_at: 2026-06-04T04:51:37.562Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
INSERT INTO analytics_team.sms_recon_data_internal (
    id,
    msg_uuid,
    created_at,
    status,
    delivery_ref_no,
    delivery_provider,
    process_name,
    message_length
)
SELECT
    id,
    msg_uuid,
    created_at,
    status,
    delivery_ref_no,
    delivery_provider,
    process_name,
    message_length
FROM analytics_team.sms_recon_data_raw;
