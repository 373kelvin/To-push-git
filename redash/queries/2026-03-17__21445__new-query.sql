-- Redash query export
-- id: 21445
-- name: New Query
-- created_at: 2026-03-17T09:56:35.227Z
-- updated_at: 2026-03-17T09:56:37.245Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
Select distinct to_char(A.trade_date,'Month-YY') as Month, 
        A.total_orders,
        A.total_orders/trading_days as Avg_daily,
        B.FnO_orders,
        B.FnO_orders/trading_days as FO_Avg_daily, 
        
        E.fo_intraday_orders,
        E.fo_intraday_orders/trading_days as fo_intraday_Avg_daily,
        
        C.intraday_orders, 
        C.intraday_orders/trading_days as Intraday_Avg_Daily, 
        D.delivery_orders, 
        D.delivery_orders/trading_days as Delivery_Daily_Avg, 
        trading_days,
        T.total_users,
        F.fno_users,
        G.intraday_users,
        H.delivery_users
from
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS total_orders,count(distinct DATE_TRUNC('day', date(good_till_days_date))) as trading_days
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) A
left join 
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS FnO_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and Segment='D' and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) B
on A.trade_date=B.trade_date
left join
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS intraday_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and segment = 'E' and product in('I','B','V') and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) C
on A.trade_date=C.trade_date
left join
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS delivery_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and segment = 'E' and product not in('I','B','V') and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) D
on A.trade_date=D.trade_date

left join
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS fo_intraday_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and segment = 'D' and product IN ('I','B','V') and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) E
on A.trade_date=E.trade_date


left join 
(Select 
DATE_TRUNC('month', date(good_till_days_date)) as trade_date, 
count(distinct client_id) AS total_users
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  
and traded_qty > 0 
and lower(platform_name) like '%web%'
group by 1
) T
on A.trade_date = T.trade_date


left join 
(Select 
DATE_TRUNC('month', date(good_till_days_date)) as trade_date, 
count(distinct client_id) AS fno_users
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  
and traded_qty > 0 
and segment = 'D'
and lower(platform_name) like '%web%'
group by 1
) F
on A.trade_date = F.trade_date



left join 
(Select 
DATE_TRUNC('month', date(good_till_days_date)) as trade_date, 
count(distinct client_id) AS intraday_users
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  
and traded_qty > 0 
and segment = 'E'
and product in ('I','B','V')
and lower(platform_name) like '%web%'
group by 1
) G
on A.trade_date = G.trade_date



left join 
(Select 
DATE_TRUNC('month', date(good_till_days_date)) as trade_date, 
count(distinct client_id) AS delivery_users
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  
and traded_qty > 0 
and segment = 'E'
and product NOT in ('I','B','V')
and lower(platform_name) like '%web%'
group by 1
) H 
on A.trade_date = H.trade_date


order by A.trade_date DESC
