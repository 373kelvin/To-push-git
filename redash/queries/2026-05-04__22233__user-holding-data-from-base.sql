-- Redash query export
-- id: 22233
-- name: user holding data from base
-- created_at: 2026-05-04T05:20:39.908Z
-- updated_at: 2026-05-04T05:49:31.887Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select a.user_id, ucc ,isin ,holding_quantity, cost_price, close_price ,a.updated_at,
DENSE_RANK() OVER (
        ORDER BY a.user_id
    ) AS user_rank

from analytics_team.rms_client_security_limit_master a
join analytics_team.ever_traded_users_behavoiour4 b 
on a.user_id = b.user_id  

--QUALIFY user_rank BETWEEN 1 AND 500000
--QUALIFY user_rank BETWEEN 500001 AND 1000000
--QUALIFY user_rank  >1000000
