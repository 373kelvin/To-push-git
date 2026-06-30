-- Redash query export
-- id: 22889
-- name: Month on Month EQ AUM Users with channel tot_aum>100
-- created_at: 2026-06-04T17:51:22.220Z
-- updated_at: 2026-06-04T17:51:22.220Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select to_char(date(updated_at),'yyyy-mm') as months, 
channel,
    
    
count(distinct a.user_id)  --and doubtful=0
from analytics_team.rms_client_security_limit_history a
left join analytics_team.user_level_channel_new_attribution b
on a.user_id = b.user_id
where total_aum>=100
and channel is not null 
group by 1,2
