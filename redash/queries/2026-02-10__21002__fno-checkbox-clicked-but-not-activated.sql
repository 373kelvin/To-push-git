-- Redash query export
-- id: 21002
-- name: FnO Checkbox Clicked but not activated
-- created_at: 2026-02-10T06:02:30.973Z
-- updated_at: 2026-02-10T08:28:49.940Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select a.user_id , 'FnO Checkbox Clicked but not activated' as "cohort" from mf_paytmmoney.user_onboarding_journey a
left join mf_paytmmoney.ir_users b
on a.user_id = b.user_id
and a.sub_product = b.sub_product
where b.readiness_date is Null 
and a.sub_product = 'FO'
and onboarding_step = 'SEGMENT_SELECTED'
