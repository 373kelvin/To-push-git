-- Redash query export
-- id: 22381
-- name: New Query
-- created_at: 2026-05-11T15:46:52.276Z
-- updated_at: 2026-05-11T15:46:52.276Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
with cutoff as (
    select
          current_timestamp + interval '5 hours 30 minutes'                             as run_ts
        , (current_timestamp + interval '5 hours 30 minutes')::date                     as d0
        , ((current_timestamp + interval '5 hours 30 minutes')::date - 1)::date         as d1
        , ((current_timestamp + interval '5 hours 30 minutes')::date - 7)::date         as d7

        , current_timestamp + interval '5 hours 30 minutes' - interval '1 hour'         as hour_start_ts
        , current_timestamp + interval '5 hours 30 minutes'                             as hour_end_ts

        , to_char(
            current_timestamp + interval '5 hours 30 minutes' - interval '1 hour',
            'HH24:MI:SS'
          ) as cutoff_start_time

        , to_char(
            current_timestamp + interval '5 hours 30 minutes',
            'HH24:MI:SS'
          ) as cutoff_end_time
),

user_onboarding_journey_cte as (
    select
          cast(user_id as varchar) as user_id
        , min(case when onboarding_step = 'PRODUCT_OPTED_IN'
                   then created_at end)                                         as optin_ts
        , min(case when onboarding_step = 'E_SIGN'
                        and sub_product = 'CASH'
                        and status = 'VERIFIED'
                   then created_at end)                                         as esign_ts
    from mf_paytmmoney.user_onboarding_journey
    where financial_product = 'EQUITY'
      and onboarding_step in ('PRODUCT_OPTED_IN', 'E_SIGN')
    group by 1
),

ir_cte as (
    select
          cast(user_id as varchar) as user_id
        , min(case when sub_product = 'CASH' then readiness_date end)           as ir_ts
        , min(case when sub_product = 'FO'   then readiness_date end)           as fo_ir_ts
        , min(case when sub_product = 'MTF'  then readiness_date end)           as mtf_ir_ts
    from mf_paytmmoney.ir_users
    where financial_product = 'EQUITY'
    group by 1
),

first_trade_cte as (
    select
          cast(client_id as varchar) as user_id
        , min(good_till_days_date)                                               as ft_ts
        , min(case when segment = 'D' then good_till_days_date end)             as fo_ft_ts
        , min(case when segment = 'E' and product = 'F'
                   then good_till_days_date end)                                 as mtf_ft_ts
    from eq_summary.order_summary
    where traded_qty > 0
    group by 1
),

fno_proof_cte as (
    select
          cast(user_id as varchar) as user_id
        , min(created_at)                                                        as fno_proof_ts
    from mf_paytmmoney.user_onboarding_journey
    where financial_product = 'EQUITY'
      and onboarding_step = 'PROOF_OF_INCOME'
      and status = 'VERIFIED'
    group by 1
),

first_mf_cte as (
    select
          cast(pm_user_id as varchar) as user_id
        , min(transaction_date)                                                  as mf_txn_ts
        , min(case when pm_investment_type = 'SIP'     then trade_date end)     as sip_ts
        , min(case when pm_investment_type = 'LUMPSUM' then trade_date end)     as lumpsum_ts
    from mf_transaction.mf_transaction
    where pm_transaction_type  = 'PURCHASE'
      and pm_payment_status    = 'PAYMENTDONE'
      and transaction_date     is not null
    group by 1
),

base as (
    select
          ob.user_id
        , ob.optin_ts
        , ob.esign_ts
        , ir.ir_ts
        , ir.fo_ir_ts
        , ir.mtf_ir_ts
        , ft.ft_ts
        , ft.fo_ft_ts
        , ft.mtf_ft_ts
        , mf.mf_txn_ts
        , mf.sip_ts
        , mf.lumpsum_ts
    from user_onboarding_journey_cte ob
    left join ir_cte          ir on ob.user_id = ir.user_id
    left join first_trade_cte ft on ob.user_id = ft.user_id
    left join fno_proof_cte   fp on ob.user_id = fp.user_id
    left join first_mf_cte    mf on ob.user_id = mf.user_id
    where ob.optin_ts is not null
),

day_tagged as (
    select
          b.*
        , c.run_ts
        , c.d0
        , c.d1
        , c.d7

        , case
              when b.optin_ts::date = c.d0 then 'D0'
              when b.optin_ts::date = c.d1 then 'D1'
              when b.optin_ts::date = c.d7 then 'D7'
          end as day_label

        , case
              when b.optin_ts::date = c.d0 then c.hour_start_ts
              when b.optin_ts::date = c.d1 then (to_char(c.d1, 'YYYY-MM-DD') || ' ' || c.cutoff_start_time)::timestamp
              when b.optin_ts::date = c.d7 then (to_char(c.d7, 'YYYY-MM-DD') || ' ' || c.cutoff_start_time)::timestamp
          end as day_start_ts

        , case
              when b.optin_ts::date = c.d0 then c.hour_end_ts
              when b.optin_ts::date = c.d1 then (to_char(c.d1, 'YYYY-MM-DD') || ' ' || c.cutoff_end_time)::timestamp
              when b.optin_ts::date = c.d7 then (to_char(c.d7, 'YYYY-MM-DD') || ' ' || c.cutoff_end_time)::timestamp
          end as day_cutoff_ts

    from base b
    cross join cutoff c
    where b.optin_ts::date in (c.d0, c.d1, c.d7)
      and b.optin_ts between
          case
              when b.optin_ts::date = c.d0 then c.hour_start_ts
              when b.optin_ts::date = c.d1 then (to_char(c.d1, 'YYYY-MM-DD') || ' ' || c.cutoff_start_time)::timestamp
              when b.optin_ts::date = c.d7 then (to_char(c.d7, 'YYYY-MM-DD') || ' ' || c.cutoff_start_time)::timestamp
          end
          and
          case
              when b.optin_ts::date = c.d0 then c.hour_end_ts
              when b.optin_ts::date = c.d1 then (to_char(c.d1, 'YYYY-MM-DD') || ' ' || c.cutoff_end_time)::timestamp
              when b.optin_ts::date = c.d7 then (to_char(c.d7, 'YYYY-MM-DD') || ' ' || c.cutoff_end_time)::timestamp
          end
)

select
      day_label                                                                           as day
    , date(optin_ts)                                                                      as signup_date
    , to_char(run_ts, 'YYYY-MM-DD HH24:MI:SS')                                           as data_as_of
    , count(distinct user_id)                                                             as signups
    , count(distinct case when esign_ts   <= day_cutoff_ts then user_id end)             as esigns
    , count(distinct case when ir_ts      <= day_cutoff_ts then user_id end)             as ir
    , count(distinct case when ft_ts      <= day_cutoff_ts then user_id end)             as first_trade_done
    , count(distinct case when mtf_ir_ts  <= day_cutoff_ts then user_id end)             as mtf_ir
    , count(distinct case when mtf_ft_ts  <= day_cutoff_ts then user_id end)             as mtf_first_trade_done
    , count(distinct case when fo_ir_ts   <= day_cutoff_ts then user_id end)             as fno_ir
    , count(distinct case when fo_ft_ts   <= day_cutoff_ts then user_id end)             as fno_first_trade_done
    , count(distinct case when mf_txn_ts  <= day_cutoff_ts then user_id end)             as mf_txn
    , count(distinct case when sip_ts     <= day_cutoff_ts then user_id end)             as mf_sip_users
    , count(distinct case when lumpsum_ts <= day_cutoff_ts then user_id end)             as lumpsum_users
from day_tagged
group by day_label, date(optin_ts), run_ts
order by signup_date desc;
