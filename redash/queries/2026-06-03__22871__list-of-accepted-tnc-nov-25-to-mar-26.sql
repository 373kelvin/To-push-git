-- Redash query export
-- id: 22871
-- name: LIST of accepted tnc ( NOV 25 to MAR 26 )
-- created_at: 2026-06-03T14:07:52.164Z
-- updated_at: 2026-06-03T14:10:34.752Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select distinct user_id from  mf_paytmmoney.user_tnc_accept 
where created_at::date between '2025-11-01' and '2026-03-31'

--select max (created_at) from  mf_paytmmoney.user_tnc_accept limit 10
