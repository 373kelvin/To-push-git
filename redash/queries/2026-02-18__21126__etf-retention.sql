-- Redash query export
-- id: 21126
-- name: ETF RETENTION
-- created_at: 2026-02-18T09:49:26.187Z
-- updated_at: 2026-02-18T10:06:52.319Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with base as (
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

select 
    to_char(first_month, 'yyyy-mm') as first_month,
    to_char(trade_month, 'yyyy-mm') as trade_month,
    count(distinct user_id) as users,
    count(distinct exch_order_no) as etf_orders,
    sum(coalesce(brokerage,0)) as etf_brokerage
from base
group by 1,2
order by 1,2;
