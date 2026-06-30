-- Redash query export
-- id: 22579
-- name: DAU user Level Data
-- created_at: 2026-05-19T17:31:14.562Z
-- updated_at: 2026-05-19T17:31:45.401Z
-- tags: (none)
-- categories: onboarding, mf
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with dau as (
    select distinct user_id::varchar as user_id
    from pf_analytics.user_activity_track
    where created_at::date = current_date::date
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
    o.ir_ready::date,
    o.fo_ir_ready::date,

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
