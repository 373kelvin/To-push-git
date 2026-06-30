-- Redash query export
-- id: 23346
-- name: tnc_logs_oct2025.csv
-- created_at: 2026-06-23T08:14:41.015Z
-- updated_at: 2026-06-23T08:18:04.545Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select user_id , min(created_at)::date as accepted_at
from mf_paytmmoney.user_tnc_accept
where created_at::date between '2025-10-01' and '2025-10-30'
and tnc_id in (28,33)
group by 1
