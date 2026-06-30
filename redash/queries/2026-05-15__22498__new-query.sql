-- Redash query export
-- id: 22498
-- name: New Query
-- created_at: 2026-05-15T06:18:34.605Z
-- updated_at: 2026-05-15T06:18:34.605Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--truncate table analytics_team.user_wise_brokerage_daily_v2;
--insert into analytics_team.user_wise_brokerage_daily_v2 (
    with cte_brokerage as (
      select
        cast(user_id as bigint) as user_id,
        ucc,
        dt as order_date,
        sum(total_revenue) as total_revenue,
        sum(total_brokerage) as total_brokerage,
        sum(fno_brokerage) as fno_brokerage,
        sum(eq_brokerage) as eq_brokerage,
        sum(mtf_brokerage) as mtf_brokerage,
        sum(mtf_interest) as mtf_interest,
        sum(etf_brokerage) as etf_brokerage,
        sum(int_brokerage) as int_brokerage,
        sum(t5_brokerage) as t5_brokerage
      from
        (
          select
            dt,
            ucc,
            sum(brokerage) as total_revenue,
            sum(
              case
                when flag in ('eq', 'fno', 'mtf') then brokerage
              end
            ) as total_brokerage,
            sum(
              case
                when flag = 'fno' then brokerage
              end
            ) as fno_brokerage,
            sum(
              case
                when flag = 'eq' then brokerage
              end
            ) as eq_brokerage,
            sum(
              case
                when flag = 'mtf' then brokerage
              end
            ) as mtf_brokerage,
            sum(
              case
                when flag = 'mtfi' then brokerage
              end
            ) as mtf_interest,
            sum(
              case
                when flag = 'etf' then brokerage
              end
            ) as etf_brokerage,
            sum(
              case
                when flag = 'int' then brokerage
              end
            ) as int_brokerage,
            sum(
              case
                when flag = 't5' then brokerage
              end
            ) as t5_brokerage
          from
            (
              select
                date(trade_time) as dt,
                ucc,
                sum(BROKERAGE) as brokerage,
                'fno' as flag
              from
                dbo.vw_cls_trade_fno
              group by
                1,
                2
              union all
                (
                  select
                    date(trade_time) as dt,
                    ucc,
                    sum(BROKERAGE) as brokerage,
                    'eq' as flag
                  from
                    dbo.vw_cls_trade vct
                    join (
                      select
                        distinct equity_ucc,
                        exch_order_no
                      from
                        eq_summary.order_summary os
                        join mf_paytmmoney.user_onboarding_details uod on os.client_id :: varchar = uod.user_id :: varchar
                      where
                        traded_qty > 0
                        and product_name != 'MTF'
                    ) os on vct.exchange_order_no = os.exch_order_no
                    and vct.ucc = os.equity_ucc
                  group by
                    1,
                    2
                )
              union all
                (
                  select
                    date(trade_time) as dt,
                    ucc,
                    sum(BROKERAGE) as brokerage,
                    'mtf' as flag
                  from
                    dbo.vw_cls_trade vct
                    join (
                      select
                        distinct equity_ucc,
                        exch_order_no
                      from
                        eq_summary.order_summary os
                        join mf_paytmmoney.user_onboarding_details uod on os.client_id :: varchar = uod.user_id :: varchar
                      where
                        traded_qty > 0
                        and product_name = 'MTF'
                    ) os on vct.exchange_order_no = os.exch_order_no
                    and vct.ucc = os.equity_ucc
                  group by
                    1,
                    2
                )
              union all
                (
                  select
                    date(trade_time) as dt,
                    ucc,
                    sum(BROKERAGE) as brokerage,
                    'etf' as flag
                  from
                    dbo.vw_cls_trade vct
                    join (
                      select
                        distinct equity_ucc,
                        exch_order_no
                      from
                        eq_summary.order_summary os
                        join mf_paytmmoney.user_onboarding_details uod on os.client_id :: varchar = uod.user_id :: varchar
                      where
                        traded_qty > 0
                        and exch_instrument_type = 'ETF'
                    ) os on vct.exchange_order_no = os.exch_order_no
                    and vct.ucc = os.equity_ucc
                  group by
                    1,
                    2
                )
              union all
                (
                  select
                    date(trade_time) as dt,
                    ucc,
                    sum(BROKERAGE) as brokerage,
                    'int' as flag
                  from
                    dbo.vw_cls_trade vct
                    join (
                      select
                        distinct equity_ucc,
                        exch_order_no
                      from
                        eq_summary.order_summary os
                        join mf_paytmmoney.user_onboarding_details uod on os.client_id :: varchar = uod.user_id :: varchar
                      where
                        traded_qty > 0
                        and segment = 'E'
                        and product in ('I', 'B', 'V')
                    ) os on vct.exchange_order_no = os.exch_order_no
                    and vct.ucc = os.equity_ucc
                  group by
                    1,
                    2
                )
              union all
                (
                  select
                    date(trade_time) as dt,
                    ucc,
                    sum(BROKERAGE) as brokerage,
                    't5' as flag
                  from
                    dbo.vw_cls_trade vct
                    join (
                      select
                        distinct equity_ucc,
                        exch_order_no
                      from
                        eq_summary.order_summary os
                        join mf_paytmmoney.user_onboarding_details uod on os.client_id :: varchar = uod.user_id :: varchar
                      where
                        traded_qty > 0
                        and product = 'T'
                    ) os on vct.exchange_order_no = os.exch_order_no
                    and vct.ucc = os.equity_ucc
                  group by
                    1,
                    2
                )
              union all
              select
                date(dpc_date) as dt,
                ucc,
                sum(interest_charges) as brokerage,
                'mtfi' as flag
              from
                dbo.staging_accrual_charges_mtf_history
              group by
                1,
                2
            ) as base
          group by
            1,
            2
        ) as a
        left join (
          select
            user_id,
            equity_ucc
          from
            mf_paytmmoney.user_onboarding_details
        ) as b on a.ucc = b.equity_ucc
      group by
        1,
        2,
        3
    )
    select
      *
    from
      cte_brokerage
      
      where user_id = 295434473
      and order_date between '2026-03-01' and '2026-03-31'
 -- )
