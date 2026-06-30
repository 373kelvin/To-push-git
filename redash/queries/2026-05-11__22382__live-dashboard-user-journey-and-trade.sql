-- Redash query export
-- id: 22382
-- name: Live dashboard  user journey and trade
-- created_at: 2026-05-11T15:49:04.551Z
-- updated_at: 2026-05-11T18:12:15.561Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with cutoff as (
    select 'D0' as day,
           current_timestamp + interval '5 hours 30 minutes' as end_ts,
           date_trunc('day', current_timestamp + interval '5 hours 30 minutes') as start_ts
    union all
    select 'D1',
           current_timestamp + interval '5 hours 30 minutes' - interval '1 day',
           date_trunc('day', current_timestamp + interval '5 hours 30 minutes' - interval '1 day')
    union all
    select 'D7',
           current_timestamp + interval '5 hours 30 minutes' - interval '7 days',
           date_trunc('day', current_timestamp + interval '5 hours 30 minutes' - interval '7 days')
),

signup_cte as (
    select c.day,
           c.end_ts as run_ts,
           count(distinct a.user_id) as signups
    from cutoff c
    join mf_paytmmoney.user_profiles a
      on a.created_at between c.start_ts and c.end_ts
    group by 1,2
),

esign_cte as (
    select c.day,
           count(distinct b.user_id) as esigns
    from cutoff c
    join mf_paytmmoney.user_onboarding_journey b
      on b.financial_product = 'EQUITY'
     and b.onboarding_step = 'E_SIGN'
     and b.sub_product = 'CASH'
     and b.status = 'VERIFIED'
     and b.created_at between c.start_ts and c.end_ts
    group by 1
),

ir_cte as (
    select c.day,
           count(distinct case when b.sub_product = 'CASH' then b.user_id end) as ir,
           count(distinct case when b.sub_product = 'FO' then b.user_id end) as fno_ir,
           count(distinct case when b.sub_product = 'MTF' then b.user_id end) as mtf_ir
    from cutoff c
    join mf_paytmmoney.ir_users b
      on b.financial_product = 'EQUITY'
     and b.readiness_date between c.start_ts and c.end_ts
    group by 1
),

first_trade_cte as (
    select cast(b.client_id as varchar) as user_id,
           min(date(b.good_till_days_date)) as first_trade_date,
           min(case when b.segment = 'E' then date(b.good_till_days_date) end) as eq_first_trade_date,
           min(case when b.segment = 'D' then date(b.good_till_days_date) end) as fo_first_trade_date,
           min(case when b.segment = 'E' and ( b.product = 'F'or b.product_name ='MTF' ) 
                    then date(b.good_till_days_date) end) as mtf_first_trade_date
    from eq_summary.order_summary b
    where b.traded_qty > 0
    group by 1
),

first_trade_bucket as (
    select c.day,
           count(distinct d.user_id) as first_trade_done,
           count(distinct case when d.mtf_first_trade_date is not null then d.user_id end) as mtf_first_trade_done,
           count(distinct case when d.fo_first_trade_date is not null then d.user_id end) as fno_first_trade_done
    from cutoff c
    left join first_trade_cte d
      on d.first_trade_date between c.start_ts and c.end_ts
    group by 1
),

mf_cte as (
    select c.day,
           count(distinct b.pm_user_id) as mf_txn,
           count(distinct case when b.pm_investment_type = 'SIP' then b.pm_user_id end) as mf_sip_users,
           count(distinct case when b.pm_investment_type = 'LUMPSUM' then b.pm_user_id end) as lumpsum_users
    from cutoff c
    join mf_transaction.mf_transaction b
      on b.pm_transaction_type = 'PURCHASE'
     and b.pm_payment_status = 'PAYMENTDONE'
     and b.transaction_date is not null
     and b.transaction_date between c.start_ts and c.end_ts
    group by 1
)

select a.day,
       to_char(a.run_ts,'YYYY-MM-DD HH24:MI:SS') as data_as_of,
       a.signups,
       b.esigns,
       c.ir,
       d.first_trade_done,
       c.mtf_ir,
       d.mtf_first_trade_done,
       c.fno_ir,
       d.fno_first_trade_done,
       e.mf_txn,
       e.mf_sip_users,
       e.lumpsum_users
from signup_cte a
left join esign_cte b on a.day = b.day
left join ir_cte c on a.day = c.day
left join first_trade_bucket d on a.day = d.day
left join mf_cte e on a.day = e.day
order by a.day;
