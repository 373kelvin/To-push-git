-- Redash query export
-- id: 22104
-- name: User on APP active base
-- created_at: 2026-04-22T09:02:02.750Z
-- updated_at: 2026-04-22T09:02:02.750Z
-- tags: (none)
-- categories: onboarding
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select count(distinct user_id ) from (select a.user_id, ir_ready 
from 
(select user_id, ir_ready 
from analytics_team.user_wise_onboarding
where ir_ready is not null) a

join
(
select distinct user_id
from mf_communication.communication_user_device_mapping
where active in (0,1)
) b
on a.user_id = b.user_id)
