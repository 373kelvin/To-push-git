-- Redash query export
-- id: 21203
-- name: Brokerage for Cash , Int , t5 , Mtf , Fno , total
-- created_at: 2026-02-23T12:12:36.107Z
-- updated_at: 2026-02-24T04:28:34.547Z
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
sum(isNull(eq_brokerage,0) - isNull(int_brokerage,0) - isNull(t5_brokerage,0)) as Cash_brokerage , 
sum(int_brokerage) as int_brokerage,
sum(t5_brokerage)as t5_brokerage ,
sum(mtf_brokerage) as  mtf_brokerage,
sum(fno_brokerage) as fno_brokerage,
sum (total_brokerage) as total_brokerage

from plan_id_cte a
left join analytics_team.user_wise_brokerage_daily_v2 b
on a.ucc = b.ucc
group by 1
limit 100;
