-- Redash query export
-- id: 22500
-- name: New Query
-- created_at: 2026-05-15T06:19:43.131Z
-- updated_at: 2026-05-15T06:19:43.131Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select * from mf_paytmmoney.user_onboarding_details
--where user_id = '34697862'
where equity_ucc = 'BY727816'
