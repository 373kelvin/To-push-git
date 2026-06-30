-- Redash query export
-- id: 21390
-- name: New Query
-- created_at: 2026-03-12T06:25:19.620Z
-- updated_at: 2026-03-12T18:12:46.654Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT * 
FROM mf_paytmmoney.referral_info_aud 
WHERE created_at BETWEEN '2026-03-04 00:00:00' AND '2026-03-05 23:59:59'
