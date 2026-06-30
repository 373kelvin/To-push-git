-- Redash query export
-- id: 21258
-- name: Delivery to MTF CLOSE funnel WOW
-- created_at: 2026-02-27T09:59:13.881Z
-- updated_at: 2026-02-27T11:37:50.546Z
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
    DATE_TRUNC('week', a.good_till_days_date)::date AS trade_week ,
    count(distinct a.client_id) as Delivery_users,
    count(distinct b.client_id) as MTF_orders_placed_user,
    count(distinct case when traded_qty > 0 then b.client_id end ) as MTF_order_successfully_traded_user
    
from delivery_trade a
left join mtf_orders_placed b 
    on a.client_id = b.client_id
    and a.symbol = b.symbol
    and a.good_till_days_date = b.good_till_days_date

group by 1
order by 1 desc
