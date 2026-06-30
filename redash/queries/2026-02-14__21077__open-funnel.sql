-- Redash query export
-- id: 21077
-- name: OPEN FUNNEL
-- created_at: 2026-02-14T09:05:11.832Z
-- updated_at: 2026-02-14T09:05:26.842Z
-- tags: (none)
-- categories: onboarding, funnel
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with optin_cte as (select opt_in_date::date as dt,  count (distinct user_id) as OPTins
from analytics_team.user_wise_onboarding
where opt_in_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 ) ,

ir_ini_cte as (  select ir_initiation_date::date as dt,  count (distinct user_id) as IR_ini
from analytics_team.user_wise_onboarding
where ir_initiation_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) ,


all_docs_verified_cte as (  select all_docs_verfied::date as dt,  count (distinct user_id) as doc_verified
from analytics_team.user_wise_onboarding 
where all_docs_verfied between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) ,

 esign_date_cte as (  select esign_date::date as dt,  count (distinct user_id) as e_sign
from analytics_team.user_wise_onboarding
where esign_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) ,

 ir_ready_cte as (  select ir_ready::date as dt,  count (distinct user_id) as ir_ready
from analytics_team.user_wise_onboarding 
where ir_ready between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) ,

funds_add_date_cte as ( select funds_add_date::date as dt,  count (distinct user_id) as funds_add
from analytics_team.user_wise_onboarding 
where funds_add_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) 
,

first_trade_date_cte as  ( select first_trade_date::date as dt,  count (distinct user_id) as first_trade
from analytics_team.user_wise_onboarding 
where funds_add_date between '2025-12-01 00:00:00' and '2025-12-31 23:59:59'
group by 1 
) 





select a.dt  , OPTins , IR_ini , doc_verified , e_sign , funds_add , isNull(first_trade,0) as first_trade
from optin_cte a
left join ir_ini_cte b
on a.dt = b.dt
left join  all_docs_verified_cte c
on a.dt = c.dt
left join  esign_date_cte d
on a.dt = d.dt
left join ir_ready_cte e
on a.dt = e.dt
left join funds_add_date_cte f
on a.dt = f.dt
left join first_trade_date_cte g
on a.dt = g.dt
order by 1
