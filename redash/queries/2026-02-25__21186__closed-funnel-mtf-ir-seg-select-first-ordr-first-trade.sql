-- Redash query export
-- id: 21186
-- name: CLOSED Funnel mtf ir , seg_select , first_ordr, First_trade
-- created_at: 2026-02-20T12:39:48.867Z
-- updated_at: 2026-02-25T11:36:14.111Z
-- tags: (none)
-- categories: funnel, mtf, eq_trading, payments
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with segment_cte as (
    select 
        user_id,
        to_char(min(created_at), 'yyyy-mm') as month
    from mf_paytmmoney.user_onboarding_journey
    where sub_product = 'MTF'
      and onboarding_step = 'SEGMENT_SELECTED'
    group by 1
),

ir_cte as (
    select 
        user_id,
        to_char(readiness_date, 'yyyy-mm') as month
    from mf_paytmmoney.ir_users
    where sub_product = 'MTF'
      and readiness_date is not null
),


-- funds_cte as (
--     select 
--         customer_id as user_id,
--         to_char(payment_time, 'yyyy-mm') as month
--     from eq_fms.fms_txn
-- ),


order_cte as (
    select 
        client_id as user_id,
        to_char(min(order_creation_time), 'yyyy-mm') as month
    from eq_summary.order_summary
    where product = 'F'
    group by 1
),

trade_cte as (
    select 
        client_id as user_id,
        to_char(min(good_till_days_date), 'yyyy-mm') as month
    from eq_summary.order_summary
    where product = 'F'
      and traded_qty > 0
    group by 1
)

select 
    a.month,

    count(distinct a.user_id) as segment_selected,

    count(distinct case when b.user_id is not null then a.user_id end) as mtf_ir,

    count(distinct case when d.user_id is not null then a.user_id end) as mtf_first_order_placed,

    count(distinct case when e.user_id is not null then a.user_id end) as mtf_first_traded

from segment_cte a

left join ir_cte b 
    on a.user_id = b.user_id 
   and a.month = b.month

left join order_cte d 
    on a.user_id = d.user_id 
   and a.month = d.month

left join trade_cte e 
    on a.user_id = e.user_id 
   and a.month = e.month

group by 1
order by 1 desc;
