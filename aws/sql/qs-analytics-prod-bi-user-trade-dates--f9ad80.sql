-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_trade_dates
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_trade_dates
-- fetched_at: 2026-06-30 04:29:03
--
truncate table analytics_team.user_trade_dates;
insert into
  analytics_team.user_trade_dates (
    select
      a.user_id,
      first_trade_date,
      last_trade_date,
      eq_first_trade_date,
      eq_last_trade_date,
      fo_first_trade_date,
      fo_last_trade_date,
      int_first_trade_date,
      int_last_trade_date,
      first_mf_transacted,
      last_mf_transacted
    from
      (
        select
          client_id as user_id,
          min(good_till_days_date) as first_trade_date,
          max(good_till_days_date) as last_trade_date,
          min(
            case
              when segment = 'E' then good_till_days_date
            end
          ) as eq_first_trade_date,
          max(
            case
              when segment = 'E' then good_till_days_date
            end
          ) as eq_last_trade_date,
          min(
            case
              when segment = 'D' then good_till_days_date
            end
          ) as fo_first_trade_date,
          max(
            case
              when segment = 'D' then good_till_days_date
            end
          ) as fo_last_trade_date,
          min(
            case
              when segment = 'E'
              and product in('I', 'B', 'V') then good_till_days_date
            end
          ) as int_first_trade_date,
          max(
            case
              when segment = 'E'
              and product in('I', 'B', 'V') then good_till_days_date
            end
          ) as int_last_trade_date,
          min(
            case
              when segment = 'E'
              and product = 'F' then good_till_days_date
            end
          ) as mtf_first_trade_date,
          max(
            case
              when segment = 'E'
              and product = 'F' then good_till_days_date
            end
          ) as mtf_last_trade_date,
          min(
            case
              when segment = 'E'
              and product = 'T' then good_till_days_date
            end
          ) as Tplus5_first_trade_date,
          max(
            case
              when segment = 'E'
              and product = 'T' then good_till_days_date
            end
          ) as Tplus5_last_trade_date
        from
          eq_summary.order_summary
        where
          traded_qty > 0
        group by
          1
      ) a
      left join (
        select
          pm_user_id as user_id,
          min(transaction_date) as first_mf_transacted,
          max(transaction_date) as last_mf_transacted
        from
          mf_transaction.mf_transaction
        where
          pm_transaction_type = 'PURCHASE'
          and pm_transaction_status = 'SUCCESS'
        group by
          1
      ) b on a.user_id = b.user_id
  )
