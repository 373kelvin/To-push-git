-- Redash query export
-- id: 22195
-- name: DoD -Dormant and Rekyc Done , traded after rekyc(Open Funnel)
-- created_at: 2026-04-28T12:45:50.574Z
-- updated_at: 2026-04-28T13:06:12.940Z
-- tags: (none)
-- categories: funnel, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
select a.dates, dormant_users, rekyc_done, count(distinct o.client_id) as traded_after_rekyc

from 
(select 
    date(rekyc_step_taken) as dates, 
    count(distinct user_id) as rekyc_done
from
(
    select a.user_id, a.updated_at as rekyc_step_taken, state
    from mf_kyc.kyc_account_modification_request a
    where request_type= 'REKYC' and state ='SUCCESS'
)
group by 1
order by 1 desc) a

left join 

(select deactivated_date, count(distinct user_id) as dormant_users
from (select distinct date(created_at) as deactivated_date, user_id
from mf_paytmmoney.bo_request_queue
where request_type='DEACTIVATE' 
)
group by 1
order by 1 desc) b
on a.dates=b.deactivated_date

left join

(select user_id, date(updated_at) as rekyc_date
from mf_kyc.kyc_account_modification_request
where request_type='REKYC' and state='SUCCESS')  r
on a.dates = r.rekyc_date

left join (
    select 
        o.client_id,
        min(o.good_till_days_date::date) as first_trade_after_rekyc
    from eq_summary.order_summary o
    join (
        select user_id, date(updated_at) as rekyc_date
        from mf_kyc.kyc_account_modification_request
        where request_type='REKYC' and state='SUCCESS'
    ) k on o.client_id = k.user_id
    and o.good_till_days_date::date >= k.rekyc_date
    and o.traded_qty > 0
    group by 1
) o
    on r.user_id = o.client_id
    and o.first_trade_after_rekyc = a.dates
    
group by 1, 2, 3
order by 1 desc;
