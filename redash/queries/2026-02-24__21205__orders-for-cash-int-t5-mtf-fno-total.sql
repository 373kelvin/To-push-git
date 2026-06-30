-- Redash query export
-- id: 21205
-- name: ORDERS for Cash , Int , t5 , Mtf , Fno , total
-- created_at: 2026-02-23T12:33:46.864Z
-- updated_at: 2026-02-24T04:31:32.113Z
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

select plan_id , 
sum(isNull(eq_orders,0) - isNull(t5_orders,0)) as Cash_orders , 
sum(int_orders) as int_orders,
sum(t5_orders)as t5_orders ,
sum(mtf_orders) as  mtf_orders,
sum(fno_orders) as fno_orders,
sum (total_orders) as total_orders

from plan_id_cte a
left join analytics_team.user_wise_orders_daily_v2 b
on a.ucc = b.ucc
group by 1 
limit 100;
