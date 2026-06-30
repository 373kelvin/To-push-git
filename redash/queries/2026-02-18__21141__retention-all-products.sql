-- Redash query export
-- id: 21141
-- name: retention all products
-- created_at: 2026-02-18T12:02:10.636Z
-- updated_at: 2026-02-18T12:26:17.821Z
-- tags: (none)
-- categories: retention, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- ETF
with etf_base as (
    select 
        o.client_id::varchar as user_id,
        date_trunc('month', o.good_till_days_date) as trade_month,
        min(date_trunc('month', o.good_till_days_date)) 
            over (partition by o.client_id) as first_month,
        o.exch_order_no,
        t.brokerage
    from eq_summary.order_summary o
    
    left join mf_paytmmoney.user_onboarding_details u
        on o.client_id = u.user_id
        
    left join dbo.vw_cls_trade t
        on o.exch_order_no = t.exchange_order_no
       and u.equity_ucc = t.ucc

    where o.exch_instrument_type = 'ETF'
      and o.traded_qty > 0
      
)



-- EQ
(select 'EQ' as product ,first_month,b.trade_month, count(distinct a.user_id) as users, sum(eq_orders1) as orders, sum(eq_brokerage1) as brokerage from 
(select client_id::varchar as user_id, to_char(min(good_till_days_date), 'yyyy-mm') as first_month
from eq_summary.order_summary
where segment = 'E' and product_name != 'MTF' and traded_qty > 0
group by 1
) a
left join
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(eq_orders + int_orders) as eq_orders1   from analytics_team.user_wise_orders_daily_v2 
group by 1,2
having eq_orders1>0) b
on a.user_id = b.user_id
left join 
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(eq_brokerage) as eq_brokerage1   from analytics_team.user_wise_brokerage_daily_v2 
group by 1,2
having eq_brokerage1>0) c
on b.user_id = c.user_id and b.trade_month=c.trade_month
group by 2,3)

UNION ALL

-- FNO
(select 'FNO' as product ,first_month,b.trade_month, count(distinct a.user_id) as users, sum(fo_orders1) as fo_orders, sum(fno_brokerage1) as fno_brokerage from 
(select client_id::varchar as user_id, to_char(min(good_till_days_date), 'yyyy-mm') as first_month
from eq_summary.order_summary
where segment = 'D' and traded_qty > 0
group by 1
) a
left join
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(fo_orders) as fo_orders1   from analytics_team.user_wise_orders_daily_v2 
group by 1,2
having fo_orders1>0) b
on a.user_id = b.user_id
left join 
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(fno_brokerage) as fno_brokerage1   from analytics_team.user_wise_brokerage_daily_v2 
group by 1,2
having fno_brokerage1>0) c
on b.user_id = c.user_id and b.trade_month=c.trade_month
group by 2,3)

UNION ALL

-- MTF
(select 'MTF' as product ,first_month,b.trade_month, count(distinct a.user_id) as users, sum(mtf_orders1) as mtf_orders, sum(mtf_brokerage1) as mtf_brokerage from 
(select client_id::varchar as user_id, to_char(min(good_till_days_date), 'yyyy-mm') as first_month
from eq_summary.order_summary
where product_name = 'MTF' and traded_qty > 0
group by 1
) a
left join
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(mtf_orders) as mtf_orders1   from analytics_team.user_wise_orders_daily_v2 
group by 1,2
having mtf_orders1>0) b
on a.user_id = b.user_id
left join 
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(mtf_brokerage) as mtf_brokerage1   from analytics_team.user_wise_brokerage_daily_v2 
group by 1,2
having mtf_brokerage1>0) c
on b.user_id = c.user_id and b.trade_month=c.trade_month
where b.trade_month is not null
group by 2,3)

UNION ALL




(select 
    'ETF' as product,
    to_char(first_month, 'yyyy-mm') as first_month,
    to_char(trade_month, 'yyyy-mm') as trade_month,
    count(distinct user_id) as users,
    count(distinct exch_order_no) as orders,
    sum(coalesce(brokerage,0)) as brokerage
from etf_base
group by 2,3)

UNION ALL

(
select 'ALL' as product, first_month,b.trade_month, count(distinct a.user_id) as users, sum(eq_orders1) as eq_orders, sum(eq_brokerage1) as eq_brokerage from 
(select client_id::varchar as user_id, to_char(min(good_till_days_date), 'yyyy-mm') as first_month
from eq_summary.order_summary
where traded_qty > 0
group by 1
) a
left join
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(total_orders) as eq_orders1   from analytics_team.user_wise_orders_daily_v2 
group by 1,2
having eq_orders1>0) b
on a.user_id = b.user_id
left join 
(select user_id, to_char(date(order_date),'yyyy-mm') as trade_month, sum(total_brokerage) as eq_brokerage1   from analytics_team.user_wise_brokerage_daily_v2 
group by 1,2
having eq_brokerage1>0) c
on b.user_id = c.user_id and b.trade_month=c.trade_month
group by 2,3
)
