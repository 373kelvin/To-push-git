-- Redash query export
-- id: 22235
-- name: user Porfolio
-- created_at: 2026-05-04T06:05:18.901Z
-- updated_at: 2026-05-04T07:23:00.743Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select b.user_id, total_invested , 
(COALESCE(total_aum,0) - COALESCE(total_invested,0)) AS portfolio,
b.updated_at
FROM analytics_team.rms_client_security_limit_2 a

right join analytics_team.ever_traded_users_behavoiour4 b
on a.user_id = b.user_id
