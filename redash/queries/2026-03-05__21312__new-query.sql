-- Redash query export
-- id: 21312
-- name: New Query
-- created_at: 2026-03-05T07:12:33.425Z
-- updated_at: 2026-03-05T07:13:29.969Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select a.user_id , date(first_trade_date) as ftd from (select  distinct user_id 
from analytics_team.user_wise_orders_daily_v2
where total_orders>0 
and order_date >= '2026-01-01'
and order_date <= '2026-01-31')

as a left join analytics_team.user_wise_onboarding b 
on a.user_id = b.user_id
--where first_trade_date >= '2026-01-01'
--and first_trade_date >= '2026-01-31'
