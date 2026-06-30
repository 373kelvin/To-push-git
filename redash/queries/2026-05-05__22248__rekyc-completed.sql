-- Redash query export
-- id: 22248
-- name: rekyc completed
-- created_at: 2026-05-05T03:30:36.762Z
-- updated_at: 2026-05-05T03:30:36.762Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
(
        select user_id, date(updated_at) as rekyc_date
        from mf_kyc.kyc_account_modification_request
        where request_type='REKYC' and state='SUCCESS'
        and updated_at::date between '2026-04-01' and '2026-04-30'
    )
