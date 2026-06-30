-- Redash query export
-- id: 22580
-- name: New Query
-- created_at: 2026-05-19T17:53:57.221Z
-- updated_at: 2026-05-19T17:53:57.221Z
-- tags: (none)
-- categories: onboarding, mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with dau as (
    select distinct user_id::varchar as user_id
    from pf_analytics.user_activity_track
    where created_at::date = current_date::date

    union

    select distinct eq_client_id::varchar
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
      and eq_cf_flag != '-1'
      and eq_msg_code = '2222'
      and eq_good_till_date::date = current_date::date

    union

    select distinct drv_client_id::varchar
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
      and drv_cf_flag != '-1'
      and drv_msg_code = '2222'
      and drv_good_till_date::date = current_date::date

    union

    select distinct pm_user_id::varchar
    from mf_transaction.mf_transaction
    where pm_transaction_type = 'PURCHASE'
      and pm_payment_status = 'PAYMENTDONE'
      and transaction_date is not null
      and transaction_date::date = current_date::date
),

signup as (
    select user_id::varchar as user_id,
           min(created_at)::date as signup_date
    from mf_paytmmoney.user_profiles
    group by 1
)

select
    d.user_id,

    -- signup
    s.signup_date::date,

    -- onboarding milestones
    o.esign_date::date,
    o.funds_add_date::date,
    o.ir_ready,
    o.fo_ir_ready,

    -- trading behaviour
    b.first_trade_date::date,
    b.last_trade_date::date,
    b.eq_last_trade_date::date,
    b.fo_last_trade_date::date,
    b.last_mf_transacted::date,
    b.user_type,
    b.last_funds_added_amt,

    -- AUM
    (coalesce(b.eq_aum, 0) + coalesce(b.mf_aum, 0) + coalesce(b.nps_aum, 0)) as total_aum

from dau d

left join signup s
    on d.user_id = s.user_id

left join analytics_team.user_wise_onboarding o
    on d.user_id = o.user_id::varchar

left join analytics_team.ever_traded_users_behavoiour4 b
    on d.user_id = b.user_id::varchar
