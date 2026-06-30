-- Redash query export
-- id: 23334
-- name: new_brok_daily_v2_logic_prt
-- created_at: 2026-06-22T23:18:45.939Z
-- updated_at: 2026-06-22T23:18:45.939Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
create table analytics_team.new_brok_daily_v2_logic_prt as

with orders_daily as (
    select
        a.client_id::bigint                          as user_id,
        u.equity_ucc::varchar                        as ucc,
        a.traded_date::date                          as order_date,
        sum(a.brokerage)                             as total_brokerage,
        sum(case when a.main_product = 'FNO' then a.brokerage else 0 end)                                     as fno_brokerage,
        sum(case when a.main_product = 'Equity' and a.sub_product not in ('MTF') then a.brokerage else 0 end) as eq_brokerage,
        sum(case when a.sub_product = 'MTF' then a.brokerage else 0 end)                                      as mtf_brokerage,
        sum(case when a.etf_flag = 1 then a.brokerage else 0 end)                                             as etf_brokerage,
        sum(case when a.sub_product = 'Intraday' then a.brokerage else 0 end)                                 as int_brokerage,
        sum(case when a.sub_product = 'T5' then a.brokerage else 0 end)                                       as t5_brokerage
    from analytics_team.pml_product_orders_brokerage_table_daily a
    join mf_paytmmoney.user_onboarding_details u
        on a.client_id = u.user_id::varchar
    group by 1, 2, 3
),

mtf_interest_daily as (
    select
        b.user_id::bigint                as user_id,
        i.ucc::varchar                   as ucc,
        date(i.dpc_date)::date           as order_date,
        sum(i.interest_charges)          as mtf_interest
    from dbo.staging_accrual_charges_mtf_history i
    join mf_paytmmoney.user_onboarding_details b   -- inner join: only mapped users
        on i.ucc = b.equity_ucc
    group by 1, 2, 3
),

combined as (
    -- brokerage rows
    select
        user_id, ucc, order_date,
        total_brokerage, fno_brokerage, eq_brokerage, mtf_brokerage,
        0::numeric as mtf_interest,
        etf_brokerage, int_brokerage, t5_brokerage
    from orders_daily

    union all

    -- interest-only rows (zeros for brokerage cols)
    select
        user_id, ucc, order_date,
        0, 0, 0, 0,
        mtf_interest,
        0, 0, 0
    from mtf_interest_daily
)

select
    user_id,
    ucc,
    order_date,
    sum(total_brokerage)  as total_brokerage,
    sum(fno_brokerage)    as fno_brokerage,
    sum(eq_brokerage)     as eq_brokerage,
    sum(mtf_brokerage)    as mtf_brokerage,
    sum(mtf_interest)     as mtf_interest,
    sum(etf_brokerage)    as etf_brokerage,
    sum(int_brokerage)    as int_brokerage,
    sum(t5_brokerage)     as t5_brokerage
from combined
group by 1, 2, 3;
