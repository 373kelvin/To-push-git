-- Redash query export
-- id: 21259
-- name: Delivery to MTF CLOSE funnel MOM
-- created_at: 2026-02-27T10:01:56.899Z
-- updated_at: 2026-02-27T11:44:51.687Z
-- tags: (none)
-- categories: funnel, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: exch, symb
with delivery_trade as (

    select 
        client_id,
        symbol,
        good_till_days_date,
        exch_order_time
        
    from eq_summary.order_summary
    where exchange in ({{exch}})
      and product in ('M','C','H')
      and txn_type = 'B'
      and traded_qty > 0
      and good_till_days_date >= '2026-02-09'
      and ('{{symb}}' = 'ALL' or symbol = '{{symb}}') 
      

),

mtf_orders_placed as (

    select 
        a.client_id,
        a.symbol,
        a.good_till_days_date , 
        traded_qty 
    from delivery_trade a
    join eq_summary.order_summary b
        on a.client_id = b.client_id
        and a.symbol = b.symbol
        and a.good_till_days_date = b.good_till_days_date
        and b.exch_order_time > a.exch_order_time
    where b.product = 'F'
      and b.txn_type = 'B'
    
)

select 
    to_char(date_trunc('month', a.good_till_days_date), 'YYYY-MM') as trade_month,
    count(distinct a.client_id) as Delivery_users,
    count(distinct b.client_id) as MTF_orders_placed_user,
    count(distinct case when traded_qty > 0 then b.client_id end ) as MTF_order_successfully_traded_user
    
from delivery_trade a
left join mtf_orders_placed b 
    on a.client_id = b.client_id
    and a.symbol = b.symbol
    and a.good_till_days_date = b.good_till_days_date

group by date_trunc('month', a.good_till_days_date)
order by trade_month desc;
