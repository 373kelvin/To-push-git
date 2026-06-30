-- Redash query export
-- id: 22586
-- name: New Query
-- created_at: 2026-05-20T04:40:27.363Z
-- updated_at: 2026-05-20T04:44:24.037Z
-- tags: (none)
-- categories: uncategorized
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
),

live_trade_dates_raw as (
    select user_id::varchar         as user_id,
           first_trade_date::date   as first_trade_date,
           last_trade_date::date    as last_trade_date,
           eq_last_trade_date::date as eq_last_trade_date,
           fo_last_trade_date::date as fo_last_trade_date,
           last_mf_transacted::date as last_mf_transacted
    from analytics_team.user_trade_dates

    union all

    select eq_client_id::varchar    as user_id,
           eq_good_till_date::date,
           eq_good_till_date::date,
           eq_good_till_date::date,
           null,
           null
    from eq_mo_oms.eq_orders
    where eq_total_traded_qty > 0
      and eq_cf_flag != '-1'
      and eq_msg_code = '2222'
      and eq_good_till_date::date = current_date::date

    union all

    select drv_client_id::varchar   as user_id,
           drv_good_till_date::date,
           drv_good_till_date::date,
           null,
           drv_good_till_date::date,
           null
    from eq_mo_oms.drv_orders
    where drv_total_traded_qty > 0
      and drv_cf_flag != '-1'
      and drv_msg_code = '2222'
      and drv_good_till_date::date = current_date::date
),

trade_dates as (
    select user_id,
           min(first_trade_date)    as first_trade_date,
           max(last_trade_date)     as last_trade_date,
           max(eq_last_trade_date)  as eq_last_trade_date,
           max(fo_last_trade_date)  as fo_last_trade_date,
           max(last_mf_transacted)  as last_mf_transacted
    from live_trade_dates_raw
    group by 1
),

ebu as (
    select client_id::varchar as user_id,
           case
               when to_char(ftd, 'yyyy-mm') in (
                        to_char(add_months(current_date, -1), 'yyyy-mm'),
                        to_char(add_months(current_date, -2), 'yyyy-mm')
                    )                                                                             then 'm1_m2'
               when to_char(ltd, 'yyyy-mm') =  to_char(add_months(current_date,  -1), 'yyyy-mm') then 'repeat'
               when to_char(ltd, 'yyyy-mm') <= to_char(add_months(current_date,  -2), 'yyyy-mm')
                and to_char(ltd, 'yyyy-mm') >= to_char(add_months(current_date, -12), 'yyyy-mm') then 'Business_react'
               when to_char(ltd, 'yyyy-mm') <  to_char(add_months(current_date, -12), 'yyyy-mm') then 'Dormant'
           end as user_type
    from (
        select client_id::varchar                as client_id,
               min(good_till_days_date::date)    as ftd,
               max(good_till_days_date::date)    as ltd
        from eq_summary.order_summary
        where traded_qty > 0
        group by 1
    )
),

eq_aum as (
    select user_id::varchar as user_id,
           sum(total_aum)   as eq_aum
    from analytics_team.rms_client_security_limit_2
    group by 1
),

mf_aum as (
    select a.user_id::varchar                      as user_id,
           sum(a.total_allocated_units * b.nav)    as mf_aum
    from (
        select isin, cast(user_id as varchar) as user_id,
               total_allocated_units
        from mf_portfolio.portfolio_schemeview
        where total_allocated_units > 0
    ) a
    left join (
        select isin, nav from mf_portfolio.portfolio_latest_nav_info
    ) b on a.isin = b.isin
    group by 1
),

nps as (
    select cast(user_id as varchar)   as user_id,
           sum(total_current_value)   as nps_aum
    from nps_portfolio.nps_schemeview
    group by 1
),

fms_txn as (
    select cast(user_id as varchar)   as user_id,
           last_funds_added_amt
    from (
        select cast(customer_id as varchar)                                              as user_id,
               amount                                                                    as last_funds_added_amt,
               row_number() over (partition by customer_id order by created_at desc)    as rnk
        from eq_fms.fms_txn
        where fms_txn_type   = 'C'
          and payment_status = 'S'
    )
    where rnk = 1
),

base as (
    select
        d.user_id,
        s.signup_date::date                                                                as signup_date,
        o.esign_date::date                                                                 as esign_date,
        o.funds_add_date::date                                                             as funds_add_date,
        o.ir_ready,
        o.fo_ir_ready,
        t.first_trade_date::date                                                           as first_trade_date,
        t.last_trade_date::date                                                            as last_trade_date,
        t.eq_last_trade_date::date                                                         as eq_last_trade_date,
        t.fo_last_trade_date::date                                                         as fo_last_trade_date,
        t.last_mf_transacted::date                                                         as last_mf_transacted,
        e.user_type,
        ft.last_funds_added_amt,
        (coalesce(eq.eq_aum, 0) + coalesce(mf.mf_aum, 0) + coalesce(n.nps_aum, 0))      as total_aum
    from dau d
    left join signup s                              on d.user_id = s.user_id
    left join analytics_team.user_wise_onboarding o on d.user_id = o.user_id::varchar
    left join trade_dates t                         on d.user_id = t.user_id
    left join ebu e                                 on d.user_id = e.user_id
    left join eq_aum eq                             on d.user_id = eq.user_id
    left join mf_aum mf                             on d.user_id = mf.user_id
    left join nps n                                 on d.user_id = n.user_id
    left join fms_txn ft                            on d.user_id = ft.user_id
)

-- ── summary rows (top) ──────────────────────────────────────────────────────
select 1 as sort_order, 'Total DAU'        as metric, count(distinct user_id)                                               as user_count, null as user_id, null::date as signup_date, null::date as esign_date, null::date as funds_add_date, null as ir_ready, null as fo_ir_ready, null::date as first_trade_date, null::date as last_trade_date, null::date as eq_last_trade_date, null::date as fo_last_trade_date, null::date as last_mf_transacted, null as user_type, null::numeric as last_funds_added_amt, null::numeric as total_aum from base
union all
select 2, 'Signed Up DAU',   count(distinct case when signup_date  is not null then user_id end), null, null, null, null, null, null, null, null, null, null, null, null, null, null from base
union all
select 3, 'Esign DAU',       count(distinct case when esign_date   is not null then user_id end), null, null, null, null, null, null, null, null, null, null, null, null, null, null from base
union all
select 4, 'IR Ready DAU',    count(distinct case when ir_ready     is not null then user_id end), null, null, null, null, null, null, null, null, null, null, null, null, null, null from base
union all
select 5, 'Never Traded DAU',count(distinct case when first_trade_date is null  then user_id end), null, null, null, null, null, null, null, null, null, null, null, null, null, null from base

union all

-- ── user-level detail rows (below) ──────────────────────────────────────────
select 6, null, null, user_id, signup_date, esign_date, funds_add_date, ir_ready, fo_ir_ready, first_trade_date, last_trade_date, eq_last_trade_date, fo_last_trade_date, last_mf_transacted, user_type, last_funds_added_amt, total_aum
from base

order by sort_order
