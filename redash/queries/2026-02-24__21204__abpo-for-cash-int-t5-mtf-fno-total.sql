-- Redash query export
-- id: 21204
-- name: ABPO  for Cash , Int , t5 , Mtf , Fno , total
-- created_at: 2026-02-23T12:33:25.489Z
-- updated_at: 2026-02-24T04:32:04.962Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with plan_id_cte as  (select party_code as ucc, plan_id from (select party_code , plan_id,

row_number() over (partition by party_code order by to_date desc , from_date desc ) as rn 

from dbo.client_brokerage_profile
 where to_date like '2049%'

)

where rn=1)


select 
cash_brokerage/(case when isNull(cash_orders,0) = 0 then 1 else cash_orders end )as  cash_abpo,
int_brokerage/(case when isNull(int_orders,0) = 0 then 1 else int_orders end )as int_abpo ,
t5_brokerage/(case when isNull(t5_orders,0) = 0 then 1 else t5_orders end )as t5_abpo , 
mtf_brokerage/(case when isNull(mtf_orders,0) = 0 then 1 else mtf_orders end )as mtf_abpo ,
fno_brokerage/(case when isNull(fno_orders,0) = 0 then 1 else fno_orders end )as fno_abpo , 
total_brokerage/(case when isNull(total_orders,0) = 0 then 1 else total_orders end )as total_abpo

from

(
select plan_id , 
sum(isNull(eq_orders,0) - isNull(t5_orders,0)) as Cash_orders , 
sum(int_orders) as int_orders,
sum(t5_orders)as t5_orders ,
sum(mtf_orders) as  mtf_orders,
sum(fno_orders) as fno_orders,
sum (total_orders) as total_orders ,

sum(isNull(eq_brokerage,0) - isNull(int_brokerage,0) - isNull(t5_brokerage,0)) as Cash_brokerage , 
sum(int_brokerage) as int_brokerage,
sum(t5_brokerage)as t5_brokerage ,
sum(mtf_brokerage) as  mtf_brokerage,
sum(fno_brokerage) as fno_brokerage,
sum (total_brokerage) as total_brokerage





from plan_id_cte a
left join analytics_team.user_wise_brokerage_daily_v2 b
on a.ucc = b.ucc
left join analytics_team.user_wise_orders_daily_v2 c
on a.ucc = c.ucc

)
