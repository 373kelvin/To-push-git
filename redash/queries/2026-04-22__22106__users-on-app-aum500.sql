-- Redash query export
-- id: 22106
-- name: users on app , aum>500
-- created_at: 2026-04-22T09:04:52.641Z
-- updated_at: 2026-04-22T09:05:07.651Z
-- tags: (none)
-- categories: onboarding, mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select count(*) from (

with base_users as (
    select distinct a.user_id
    from analytics_team.user_wise_onboarding a
    join mf_communication.communication_user_device_mapping b
        on a.user_id = b.user_id
    where a.ir_ready is not null
      and b.active in (0,1)
),

visiting_users as (
    select distinct user_id
    from pf_analytics.user_activity_track
),

aum as (
    select 
        user_id,
        total_aum
    from analytics_team.rms_client_security_limit_2
)

select 
    b.user_id,
    total_aum

from base_users b
join visiting_users v
    on b.user_id = v.user_id
left join aum a
    on b.user_id = a.user_id

where a.total_aum > 500
)
