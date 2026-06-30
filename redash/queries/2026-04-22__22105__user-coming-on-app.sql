-- Redash query export
-- id: 22105
-- name: user coming on app
-- created_at: 2026-04-22T09:03:05.980Z
-- updated_at: 2026-04-22T09:03:05.980Z
-- tags: (none)
-- categories: onboarding
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select count(distinct a.user_id)
from analytics_team.user_wise_onboarding a
join mf_communication.communication_user_device_mapping b
on a.user_id = b.user_id
join pf_analytics.user_activity_track c
on a.user_id = c.user_id
where a.ir_ready is not null
and b.active in (0,1)
