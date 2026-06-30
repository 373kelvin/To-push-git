-- Redash query export
-- id: 21009
-- name: FNO active NOT traded
-- created_at: 2026-02-10T07:15:02.614Z
-- updated_at: 2026-02-10T08:23:55.968Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select  user_id , 'FNO active NOT traded' as "cohort" from mf_paytmmoney.ir_users a
left join eq_summary.order_summary b 
on a.user_id = b.client_id
and segment = 'D'
and traded_qty>0 
where sub_product = 'FO'
and readiness_date is not Null
and b.client_id is null
