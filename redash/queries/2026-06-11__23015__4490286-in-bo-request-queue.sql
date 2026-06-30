-- Redash query export
-- id: 23015
-- name: 4490286 in bo_request_queue
-- created_at: 2026-06-11T11:19:23.104Z
-- updated_at: 2026-06-11T11:19:23.104Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from mf_paytmmoney.bo_request_queue
where user_id in (4490286)
