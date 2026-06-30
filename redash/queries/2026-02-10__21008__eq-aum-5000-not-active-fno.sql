-- Redash query export
-- id: 21008
-- name: EQ AUM> 5000 not active Fno
-- created_at: 2026-02-10T07:14:06.695Z
-- updated_at: 2026-02-10T08:07:30.282Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select a.user_id from analytics_team.ever_traded_users_behavoiour4 a
left join mf_paytmmoney.ir_users b
on a.user_id = b.user_id 
and b.sub_product = 'FO'
where b.readiness_date is null
