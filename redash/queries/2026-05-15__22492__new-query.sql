-- Redash query export
-- id: 22492
-- name: New Query
-- created_at: 2026-05-15T06:17:22.028Z
-- updated_at: 2026-05-15T06:17:22.028Z
-- tags: (none)
-- categories: mtf, eq_trading
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--truncate table analytics_team.user_wise_orders_daily_v2;
--insert into
  analytics_team.user_wise_orders_daily_v2 (
    select
      client_id :: varchar as user_id,
      equity_ucc as ucc,
      date(good_till_days_date) as order_date,
      count(
        distinct(
          case
            when traded_qty > 0 then exch_order_no
          end
        )
      ) as total_orders,
      count(
        distinct(
          case
            when segment = 'E'
            and product not in ('I', 'B', 'V', 'F')
            and traded_qty > 0 then exch_order_no
          end
        )
      ) as Eq_orders,
      count(
        distinct(
          case
            when segment = 'D'
            and traded_qty > 0 then exch_order_no
          end
        )
      ) as FO_orders,
      count(
        distinct(
          case
            when segment = 'E'
            and product in ('I', 'B', 'V')
            and traded_qty > 0 then exch_order_no
          end
        )
      ) as Int_orders,
      count(
        distinct case
          when product_name = 'MTF'
          and traded_qty > 0 then exch_order_no
        end
      ) as MTF_orders,
      count(
        distinct case
          when product_name = 'MTF'
          and exch_instrument_type = 'ETF'
          and traded_qty > 0 then exch_order_no
        end
      ) as MTF_ETF_orders,
      count(
        distinct case
          when product = 'T'
          and traded_qty > 0 then exch_order_no
        end
      ) as t5_orders,
      date(getdate()) as updated_at
    from
      eq_summary.order_summary a
      left join mf_paytmmoney.user_onboarding_details b on a.client_id :: varchar = b.user_id :: varchar
    where
      date(order_date) >= '2020-01-01'
      and traded_qty > 0
    group by
      1,
      2,
      3
  )
