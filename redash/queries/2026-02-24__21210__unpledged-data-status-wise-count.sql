-- Redash query export
-- id: 21210
-- name: UNPLEDGED data  status wise count
-- created_at: 2026-02-24T04:15:14.245Z
-- updated_at: 2026-02-24T04:15:14.245Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select 
    to_char(created_time,'YYYY-MM') as monthly,
    status,
    count(*) as cnt
from eq_fo_margin_pledge.UNPLEDGE_ISIN_TRANSACTION
group by 1,2
order by 1 desc,2;

--select * from eq_fo_margin_pledge.UNPLEDGE_ISIN_TRANSACTION where status in (3,4 )limit 10;
