-- Redash query export
-- id: 21080
-- name: user Retention analysis
-- created_at: 2026-02-14T13:08:41.292Z
-- updated_at: 2026-02-14T13:29:33.165Z
-- tags: (none)
-- categories: retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with first_trade_cte as (select client_id , to_char(date(min(good_till_days_date)),'yyyy-mm')as first_trade_month 
from eq_summary.order_summary 
where segment = 'D'
and traded_qty > 0

group by client_id ) ,


trade_months_cte as (select distinct client_id , to_char(good_till_days_date,'yyyy-mm') as trade_month
from eq_summary.order_summary
where segment = 'D'
and traded_qty > 0

)

select  first_trade_month , trade_month , count(distinct a.client_id )
from first_trade_cte a
left join trade_months_cte b
on a.client_id = b.client_id 
group by 1,2
order by 1,2
