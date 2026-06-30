-- Redash query export
-- id: 21443
-- name: Web Monthly Orders & users
-- created_at: 2026-03-17T09:21:54.856Z
-- updated_at: 2026-03-17T09:53:46.102Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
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
        F.total_traded_users,
        F.fno_users,
        F.intraday_users,
        F.delivery_users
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
on B.trade_date=C.trade_date
left join
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS delivery_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and segment = 'E' and product not in('I','B','V') and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) D
on C.trade_date=D.trade_date

left join
(Select 
distinct DATE_TRUNC('month', date(good_till_days_date)) as trade_date, count(distinct order_no) AS fo_intraday_orders
from eq_summary.order_summary 
where date(good_till_days_date)>='2022-03-01'  and traded_qty>0 and segment = 'D' and product IN ('I','B','V') and lower(platform_name) like '%web%'
group by trade_date
order by trade_date) E
on C.trade_date=E.trade_date


left join (SELECT
DATE_TRUNC('month', date(good_till_days_date)) AS trade_date,
COUNT(DISTINCT client_id) AS total_traded_users,
COUNT(DISTINCT CASE WHEN segment = 'D' THEN client_id END) AS fno_users,
COUNT(DISTINCT CASE WHEN segment = 'E' AND product IN ('I','B','V') THEN client_id END) AS intraday_users,
COUNT(DISTINCT CASE WHEN segment = 'E' AND product NOT IN ('I','B','V') THEN client_id END) AS delivery_users
FROM eq_summary.order_summary
WHERE date(good_till_days_date) >= '2022-03-01'
AND traded_qty > 0
AND lower(platform_name) LIKE '%web%'
GROUP BY 1
) F
on A.trade_date = F.trade_date


order by A.trade_date DESC
