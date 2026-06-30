-- Redash query export
-- id: 21014
-- name: New Query
-- created_at: 2026-02-10T08:20:55.478Z
-- updated_at: 2026-02-10T08:20:55.478Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select  user_id from pf_analytics.user_activity_track a
left join eq_summary.order_summary b 
on a.user_id = b.client_id
and traded_qty > 0
where b.client_id is null
