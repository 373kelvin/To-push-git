-- Redash query export
-- id: 21576
-- name: pyhton_check brok orderdata
-- created_at: 2026-03-24T05:54:29.364Z
-- updated_at: 2026-03-24T06:20:20.603Z
-- tags: (none)
-- categories: onboarding, mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: user_ids, user_ids_str
select 
    a.user_id, 
    a.ir_initiation_date, 
    a.ir_ready, 
    b.exch_order_no, 
    date(b.good_till_days_date) as order_date, 
    b.product, 
    b.product_flag, 
    coalesce(d.brokerage, 0) as eq_brokerage, 
    coalesce(e.brokerage, 0) as fno_brokerage, 
    coalesce(d.brokerage, 0) + coalesce(e.brokerage, 0) as total_brokerage 
from 
(select user_id, date(ir_initiation_date) as ir_initiation_date, date(ir_ready) as ir_ready 
 from analytics_team.user_wise_onboarding 
 where user_id in ({{user_ids}})
   and date(ir_ready) >= '2025-09-01') a

join 
(select user_id, equity_ucc 
 from mf_paytmmoney.user_onboarding_details 
 where user_id in ({{user_ids}})) c
on c.user_id = a.user_id

join 
(select client_id, exch_order_no, good_till_days_date, product, segment,
    case 
        when segment = 'D'                                      then 'FNO'
        when segment = 'E' and product in ('I','B','V')         then 'Intraday'
        when segment = 'E' and product not in ('I','B','V','F') then 'Delivery'
        when product_name = 'MTF'                               then 'MTF'
    end as product_flag 
 from eq_summary.order_summary 
 where traded_qty > 0 
   and good_till_days_date is not null 
   and client_id in ({{user_ids_str}})) b
on b.client_id = a.user_id

left join 
(select ucc, exchange_order_no, sum(brokerage) as brokerage 
 from dbo.vw_cls_trade 
 group by 1, 2) d
on d.ucc = c.equity_ucc 
and d.exchange_order_no = b.exch_order_no

left join 
(select ucc, exchange_order_no, sum(brokerage) as brokerage 
 from dbo.vw_cls_trade_fno 
 group by 1, 2) e
on e.ucc = c.equity_ucc 
and e.exchange_order_no = b.exch_order_no

where b.good_till_days_date::date >= a.ir_ready
  and b.good_till_days_date::date <= a.ir_ready + interval '29 days'
order by b.good_till_days_date::date
