-- Redash query export
-- id: 21406
-- name: Bkg Plan Product Wise 1.2
-- created_at: 2026-03-13T10:14:30.652Z
-- updated_at: 2026-03-13T10:15:11.275Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: start_date, end_date
select 
plan_id,
cash_brokerage,
int_brokerage,
t5_brokerage,
mtf_brokerage,
fno_brokerage,
total_brokerage,
cash_orders,
int_orders,
t5_orders,
mtf_orders,
fno_orders,
total_orders,
cash_brokerage/(case when isNull(cash_orders,0) = 0 then 1 else cash_orders end )as  cash_abpo,
int_brokerage/(case when isNull(int_orders,0) = 0 then 1 else int_orders end )as int_abpo ,
t5_brokerage/(case when isNull(t5_orders,0) = 0 then 1 else t5_orders end )as t5_abpo , 
mtf_brokerage/(case when isNull(mtf_orders,0) = 0 then 1 else mtf_orders end )as mtf_abpo ,
fno_brokerage/(case when isNull(fno_orders,0) = 0 then 1 else fno_orders end )as fno_abpo , 
total_brokerage/(case when isNull(total_orders,0) = 0 then 1 else total_orders end )as total_abpo

from

(select plan_id, 
sum(isNull(eq_orders,0) - isNull(t5_orders,0)) as Cash_orders , 
sum(int_orders) as int_orders,
sum(t5_orders)as t5_orders ,
sum(mtf_orders) as  mtf_orders,
sum(fo_orders) as fno_orders,
sum (total_orders) as total_orders ,

sum(isNull(eq_brokerage,0) - isNull(int_brokerage,0) - isNull(t5_brokerage,0)) as Cash_brokerage , 
sum(int_brokerage) as int_brokerage,
sum(t5_brokerage)as t5_brokerage ,
sum(mtf_brokerage) as  mtf_brokerage,
sum(fno_brokerage) as fno_brokerage,
sum (total_brokerage) as total_brokerage

from  dbo.vw_cls_trade a
left join analytics_team.user_wise_brokerage_daily_v2 b
on a.ucc = b.ucc
left join analytics_team.user_wise_orders_daily_v2 c
on a.ucc = c.ucc
where b.order_date between '{{ start_date }}' and '{{ end_date }}' and c.order_date between '{{ start_date }}' and '{{ end_date }}'
group by 1
)
order by plan_id
