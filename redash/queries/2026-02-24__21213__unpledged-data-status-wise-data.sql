-- Redash query export
-- id: 21213
-- name: unpledged data status wise data
-- created_at: 2026-02-24T04:15:47.467Z
-- updated_at: 2026-02-24T04:15:47.467Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select *
from (
    select *,
           row_number() over (partition by status order by created_time desc) as rn
    from eq_fo_margin_pledge.UNPLEDGE_ISIN_TRANSACTION
) t
where rn <= 5
order by status, created_time desc;
