-- Redash query export
-- id: 22113
-- name: IR active , pml app user , visit , product focused
-- created_at: 2026-04-22T12:28:42.023Z
-- updated_at: 2026-05-29T07:29:23.092Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with base_users as (
    -- IR active + app installed
    select distinct a.user_id, (case when b.user_id is not null then 1 else 0 end) as pml_app
    from mf_paytmmoney.ir_users a
    left join (select distinct user_id from mf_communication.communication_user_device_mapping where active = 1) b
       on a.user_id = b.user_id
    where a.status = 'ACTIVE' and financial_product = 'EQUITY'
      AND sub_product = 'CASH'
  --    and b.active = 1
),

visiting_users as (
    -- last 3 months activity
    select distinct user_id
    from pf_analytics.user_activity_track
    where created_at::date >= current_date - interval '90 days'
),

eq_aum as (
    select 
        user_id,
        total_aum as eq_aum
    from analytics_team.rms_client_security_limit_2 where eq_aum>1000
),

mf_aum as (
    select 
        user_id, 
        sum(total_allocated_units * nav) as mf_aum
    from (
        select isin, user_id, total_allocated_units
        from mf_portfolio.portfolio_schemeview  
        where total_allocated_units > 0 
    ) a
    left join (
        select isin, nav 
        from mf_portfolio.portfolio_latest_nav_info
    ) b 
    on a.isin = b.isin
    group by 1
    having mf_aum>1000
),

final_base as (
    select 
        b.user_id,
        pml_app,
        case when v.user_id is not null then 1 else 0 end as is_visitor,
        coalesce(e.eq_aum,0) as eq_aum,
        coalesce(m.mf_aum,0) as mf_aum
    from base_users b
    left join visiting_users v on b.user_id = v.user_id
    left join eq_aum e on b.user_id = e.user_id
    left join mf_aum m on b.user_id = m.user_id
)

select 

    -- Q1: Active IR users with app
    count(distinct user_id) as total_ir_active_users,
    count(distinct case when pml_app=1 then user_id end) as pml_app_users, 

    -- Q2: Visiting users (last 3 months)
    count(distinct case when is_visitor = 1 then user_id end) as visiting_users_3m,

    -- Q3: Segmentation
    count(distinct case 
        when is_visitor = 1 
         and eq_aum > 500 and (mf_aum <= 500  or mf_aum is null)
        then user_id end) as equity_focused,

    count(distinct case 
        when is_visitor = 1 
         and mf_aum > 500 and (eq_aum <= 500 or eq_aum is null)
        then user_id end) as mf_focused,

    count(distinct case 
        when is_visitor = 1 
         and mf_aum > 500 and eq_aum > 500 
        then user_id end) as both_users

from final_base
