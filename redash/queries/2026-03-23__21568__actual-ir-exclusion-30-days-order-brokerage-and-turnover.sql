-- Redash query export
-- id: 21568
-- name: Actual IR  exclusion 30 days Order, Brokerage and Turnover
-- created_at: 2026-03-23T11:22:10.093Z
-- updated_at: 2026-03-23T11:22:10.093Z
-- tags: (none)
-- categories: onboarding, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
select a.user_id, ir_ready, ftd, 
-- Orders after first 29 days
sum(case when date(b.order_date)>date(ir_ready)+29 then total_orders end) as total_orders,
sum(case when date(b.order_date)>date(ir_ready)+29 then eq_orders end) as eq_orders,
sum(case when date(b.order_date)>date(ir_ready)+29 then fo_orders end) as fo_orders,
sum(case when date(b.order_date)>date(ir_ready)+29 then int_orders end) as int_orders,
sum(case when date(b.order_date)>date(ir_ready)+29 then mtf_orders end) as mtf_orders,
-- Brokerage after first 29 days
sum(case when date(b.order_date)>date(ir_ready)+29 then total_brokerage end) as total_brokerage,
sum(case when date(b.order_date)>date(ir_ready)+29 then eq_brokerage end) as eq_brokerage,
sum(case when date(b.order_date)>date(ir_ready)+29 then fno_brokerage end) as fno_brokerage,
sum(case when date(b.order_date)>date(ir_ready)+29 then int_brokerage end) as int_brokerage,
sum(case when date(b.order_date)>date(ir_ready)+29 then mtf_brokerage end) as mtf_brokerage,
-- Turnover after first 29 days
sum(case when date(b.order_date)>date(ir_ready)+29 then total_TO end) as total_TO,
sum(case when date(b.order_date)>date(ir_ready)+29 then Eq_TO end) as Eq_TO,
sum(case when date(b.order_date)>date(ir_ready)+29 then FO_TO end) as FO_TO,
sum(case when date(b.order_date)>date(ir_ready)+29 then Int_TO end) as Int_TO,
sum(case when date(b.order_date)>date(ir_ready)+29 then MTF_TO end) as MTF_TO
from 
(select user_id, date(ir_ready) as ir_ready, date(first_trade_date) as ftd 
 from analytics_team.user_wise_onboarding
 where date(ir_ready)>='2025-09-01' and first_trade_date is not null) a
left join 
(select user_id, date(order_date) as order_date,
sum(total_orders) as total_orders,
sum(eq_orders) as eq_orders,
sum(fo_orders) as fo_orders,
sum(int_orders) as int_orders, 
sum(mtf_orders) as mtf_orders
from analytics_team.user_wise_orders_daily_v2
group by 1,2) b
on a.user_id = b.user_id
left join 
(select user_id, date(order_date) as order_date, 
isnull(sum(total_brokerage),0) as total_brokerage,
isnull(sum(fno_brokerage),0) as fno_brokerage,
isnull(sum(eq_brokerage),0) - isnull(sum(int_brokerage),0) as eq_brokerage,
isnull(sum(int_brokerage),0) as int_brokerage,
isnull(sum(mtf_brokerage),0) as mtf_brokerage 
from analytics_team.user_wise_brokerage_daily_v2 
group by 1,2) c
on b.user_id::varchar = c.user_id::varchar and date(b.order_date) = date(c.order_date)
left join 
(select client_id::varchar as user_id, date(good_till_days_date) as order_date,
sum(case when traded_qty>0 then avg_traded_price*traded_qty end) as total_TO,
sum(case when segment='E' and product not in ('I','B','V','F') and traded_qty>0 then avg_traded_price*traded_qty end) as Eq_TO,
sum(case when segment='D' and traded_qty>0 then avg_traded_price*traded_qty end) as FO_TO,
sum(case when segment='E' and product in ('I','B','V') and traded_qty>0 then avg_traded_price*traded_qty end) as Int_TO,
sum(case when product_name = 'MTF' and traded_qty>0 then avg_traded_price*traded_qty end) as MTF_TO
from eq_summary.order_summary 
where date(good_till_days_date)>='2025-09-01' and traded_qty>0
group by 1,2) d
on b.user_id::varchar = d.user_id::varchar and date(b.order_date) = date(d.order_date)
where date(ftd) > date(ir_ready)+29
group by 1,2,3
