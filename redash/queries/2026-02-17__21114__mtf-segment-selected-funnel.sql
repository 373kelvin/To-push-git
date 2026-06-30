-- Redash query export
-- id: 21114
-- name: MTF segment selected funnel
-- created_at: 2026-02-17T09:18:18.669Z
-- updated_at: 2026-02-17T09:18:53.447Z
-- tags: (none)
-- categories: funnel, mtf, eq_trading, payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with readiness_cte as(
 select a.dt , segment_selected , mtf_ir from 
 (select created_at::date as dt,
       count(distinct user_id ) as segment_selected from mf_paytmmoney.user_onboarding_journey
       where sub_product = 'MTF'
       and onboarding_step = 'SEGMENT_SELECTED'
       group by 1
       ) a 
    left join    
       
 ( select readiness_date::date as dt , 
  count(distinct user_id) as mtf_ir
  from mf_paytmmoney.ir_users
  where sub_product = 'MTF'
  and  readiness_date is not null 
  
  group by 1
  ) b
  
  on a.dt = b.dt 
  
  
) , 




funds_add_cte as (
 select payment_time::date as dt, 
 count(distinct case when payment_time::date = mtf_ir_date then customer_id end ) as funds_added
 from  eq_fms.fms_txn a
 left join (
  select user_id , readiness_date::date as mtf_ir_date
  from mf_paytmmoney.ir_users 
  where sub_product = 'MTF'
 ) b on a.customer_id = b.user_id 
 group by 1 
),


mtf_order_placed_cte as (
select dt , 
count (distinct client_id) as mtf_first_order_placed
from (
select client_id , min(order_creation_time)::date as dt from eq_summary.order_summary
where product = 'F'
group by 1)
group by 1 

),

mtf_traded_cte as (
select dt,
count(distinct client_id) as mtf_first_traded
from (
 select client_id , min(good_till_days_date)::date as dt from eq_summary.order_summary
where product = 'F'
and traded_qty > 0 
group by 1 )
group by 1 
)


select a.dt , segment_selected , mtf_ir, funds_added ,
mtf_first_order_placed,
mtf_first_traded 
from readiness_cte a

left join mtf_order_placed_cte b
on a.dt = b.dt
left join mtf_traded_cte c
on a.dt = c.dt 
left join funds_add_cte d
on a.dt = d.dt
order by 1 desc
