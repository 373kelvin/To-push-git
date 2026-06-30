-- Redash query export
-- id: 22097
-- name: Return user
-- created_at: 2026-04-21T17:08:41.967Z
-- updated_at: 2026-04-21T17:13:50.990Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select 
cast(d.user_id as varchar) as user_id,
d.deactivated_date,
min(date(o.good_till_days_date)) as first_trade_after_deact

from (select distinct cast(user_id as varchar) as user_id,
     date(created_at) as deactivated_date
     from mf_paytmmoney.bo_request_queue
     where request_type = 'DEACTIVATE'
) d

join eq_summary.order_summary o
on cast(o.client_id as varchar) = d.user_id
and date(o.good_till_days_date) > d.deactivated_date
group by 1,2
limit 1000
