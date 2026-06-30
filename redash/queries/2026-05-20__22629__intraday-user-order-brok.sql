-- Redash query export
-- id: 22629
-- name: INTRADAY user order brok
-- created_at: 2026-05-20T15:39:58.016Z
-- updated_at: 2026-05-20T15:40:17.743Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
with intraday_base as (
  select
    date_trunc('month', date(trade_time))  as trade_month,
    b.user_id,
    vct.ucc,
    sum(vct.brokerage)                     as intraday_brokerage,
    count(distinct os.exch_order_no)       as intraday_orders
  from
    dbo.vw_cls_trade vct
    join (
      select
        distinct equity_ucc,
        exch_order_no
      from
        eq_summary.order_summary os
        join mf_paytmmoney.user_onboarding_details uod
          on os.client_id::varchar = uod.user_id::varchar
      where
        traded_qty > 0
        and segment = 'E'
        and product in ('I', 'B', 'V')
    ) os
      on  vct.exchange_order_no = os.exch_order_no
      and vct.ucc               = os.equity_ucc
    left join mf_paytmmoney.user_onboarding_details b
      on vct.ucc = b.equity_ucc
  where
    date(trade_time) >= date_trunc('month', dateadd(month, -, current_date))
  group by
    1, 2, 3
),

monthly_agg as (
  select
    trade_month,
    count(distinct user_id)           as intraday_users,
    count(distinct ucc)               as intraday_uccs,
    sum(intraday_orders)              as intraday_orders,
    round(sum(intraday_brokerage), 2) as intraday_brokerage
  from
    intraday_base
  group by
    1
)

select
  trade_month,
  intraday_users,
  intraday_orders,
  intraday_brokerage,



  -- MoM %
  round(
    100.0 * (intraday_users - lag(intraday_users) over (order by trade_month))
    / nullif(lag(intraday_users) over (order by trade_month), 0)
  , 2) as users_mom_pct,

  round(
    100.0 * (intraday_orders - lag(intraday_orders) over (order by trade_month))
    / nullif(lag(intraday_orders) over (order by trade_month), 0)
  , 2) as orders_mom_pct,

  round(
    100.0 * (intraday_brokerage - lag(intraday_brokerage) over (order by trade_month))
    / nullif(lag(intraday_brokerage) over (order by trade_month), 0)
  , 2) as brokerage_mom_pct

from
  monthly_agg
order by
  trade_month
;
