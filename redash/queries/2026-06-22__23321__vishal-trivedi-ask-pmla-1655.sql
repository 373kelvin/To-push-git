-- Redash query export
-- id: 23321
-- name: VISHAL TRIVEDI ASK PMLA 1655
-- created_at: 2026-06-22T08:39:58.611Z
-- updated_at: 2026-06-22T08:40:21.129Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select a.user_id, equity_ucc as ucc , enc_equity_bo_id 
from analytics_team.vishal_22_jun_boid_user_ids a
left join mf_paytmmoney.user_onboarding_details b 
on a.user_id = b.user_id
