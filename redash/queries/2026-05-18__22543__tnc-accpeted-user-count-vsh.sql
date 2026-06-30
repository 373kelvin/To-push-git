-- Redash query export
-- id: 22543
-- name: TNC Accpeted user count (VSH )
-- created_at: 2026-05-18T15:14:14.895Z
-- updated_at: 2026-05-18T15:14:32.509Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
SELECT 
    COUNT(DISTINCT user_id) AS users
FROM mf_paytmmoney.user_tnc_accept
WHERE tnc_id = 33
  and created_at::date BETWEEN '{{start_date}}' AND '{{end_date}}';
  
  
  
  --select max (created_at) from mf_paytmmoney.user_tnc_accept
