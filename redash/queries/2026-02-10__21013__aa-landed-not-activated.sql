-- Redash query export
-- id: 21013
-- name: AA landed not activated
-- created_at: 2026-02-10T08:13:13.595Z
-- updated_at: 2026-02-10T08:26:30.913Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select  user_id ,'AA landed but not traded' as "cohort" from pf_analytics.user_activity_track a
left join eq_summary.order_summary b 
on a.user_id = b.client_id
and traded_qty > 0
where b.client_id is null
