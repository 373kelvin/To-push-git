-- Redash query export
-- id: 23072
-- name: Esign To traded  close funnel
-- created_at: 2026-06-13T11:52:28.724Z
-- updated_at: 2026-06-13T11:53:07.157Z
-- tags: (none)
-- categories: onboarding, funnel, retention, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with cohort as (
    select
        user_id,
        min(created_at::date) as esign_date
    from mf_paytmmoney.user_onboarding_journey
    where financial_product = 'EQUITY'
      and sub_product = 'CASH'
      and onboarding_step = 'E_SIGN'
      and status = 'VERIFIED'
    group by user_id
    having min(created_at::date) >= current_date - 15
),

bo as (
    select user_id, updated_at::date as dt
    from mf_paytmmoney.bo_user_creation_tracker
    where status = 'SUCCESS'
      and updated_at >= current_date - 15
),

funds as (
    select user_id, created_at::date as dt, status
    from mf_paytmmoney.user_fund_addition_status
    where created_at >= current_date - 15
),

orders as (
    select client_id::varchar as user_id, created_time::date as dt, status_code
    from eq_fo_charter.hold_orders
    where created_time >= current_date - 15
)

select
c.esign_date as date_,
count(distinct c.user_id) as esign_users,
count(distinct case when bo.dt = c.esign_date  then c.user_id end)   as add_fund_ready_users,
count(distinct case when f.dt = c.esign_date then c.user_id end)   as funds_initiated_users,
count(distinct case when f.dt = c.esign_date and f.status = 'VERIFIED' then c.user_id end)  as funds_success_users,

count(distinct 
case when f.dt = c.esign_date and f.status in ('FAILED','REJECTED') then c.user_id end
) as funds_failed_users,

count(distinct case when f.dt = c.esign_date and f.status = 'IN_PROGRESS' then c.user_id end) as funds_pending_users,
count(distinct case when o.dt = c.esign_date then c.user_id end) as ordering_users,

count(distinct case when o.dt = c.esign_date and o.status_code = 9 then c.user_id end) as order_success_users,
count(distinct case when o.dt = c.esign_date and o.status_code = 1 then c.user_id end)as pending_order_users,
count(distinct case when o.dt = c.esign_date and o.status_code = 3 then c.user_id end)  as cancelled_order_users,
count(distinct case when o.dt = c.esign_date and o.status_code = 10 then c.user_id end) as rejected_order_users

from cohort c
left join bo 
on c.user_id = bo.user_id

left join funds f 
on c.user_id = f.user_id

left join orders o 
on c.user_id = o.user_id

group by 1
order by 1 desc
limit 15
;
