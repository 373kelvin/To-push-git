-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-finance-Premium_Channels_split-Step-9
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-finance-Premium_Channels_split-Step-9
-- fetched_at: 2026-06-30 04:13:30
--
-- Premium + Channels split

insert into analytics_team.finance_cohorts_info

select    to_char(dt, 'YYYY-MM') as transaction_month
        , channel
        , 'Premium' as eq_fo_flag
        ,   isnull(max(days), 0) as trading_days
        ,   0 as avg_retention
        
        , isnull(count(distinct client_id     ), 0) as tot_users
        , isnull(count(distinct user_intra_fno), 0) as intra_fno_users
        
        , isnull(sum(orders          ), 0) as tot_orders
        , isnull(sum(orders_intra_fno), 0) as intra_fno_orders
        
        , (tot_orders       * 1.0) / nullif(tot_users      , 0) as avg_orders_per_user
        , (intra_fno_orders * 1.0) / nullif(intra_fno_users, 0) as avg_intra_fno_orders_per_user
        
        , (tot_orders       * 1.0) / nullif(trading_days   , 0) as daily_avg_orders
        , (sum(case when flag_ftd_month = 1 then orders end) * 1.0) / nullif(count(distinct case when flag_ftd_month = 1 then client_id end), 0) as new_user_avg_orders
        
        , isnull(sum(total_brokerage), 0) as tot_brokerage
        , (tot_brokerage    * 1.0) / nullif(tot_users, 0) as avg_brokerage_per_user

from      
(
select    a.client_id, isnull(f.channel, 'NA') as channel, a.dt, a.mnth, a.orders, isnull(a.orders_intra_fno, 0) as orders_intra_fno
        , case when orders_intra_fno > 0 then a.client_id end as user_intra_fno
        , case when b.client_id is not null then 1 else 0 end as flag_ftd_month
        , c.days
        , nullif(d.fno_brokerage, 0) as total_brokerage
from     (select   cast(client_id as varchar) as client_id
                 , good_till_date::date as dt
                 , to_char(dt, 'yyyy-mm') as mnth
                 , count(distinct exch_order_no) as orders
                 , count(distinct case when segment = 'D' or product in ('I','B','V') then exch_order_no end) as orders_intra_fno
          from     eq_summary.trade_summary
          where    client_id in (select  user_id
                                 from    analytics_team.final_category_bucket
                                 where   bucket = 'A')
          group by 1, 2                                       ) as  a
                                                                left join
         (select   cast(user_id as varchar) as client_id
                 , min(date(order_date)   ) as ftd
                 , to_char(ftd, 'yyyy-mm' ) as ftd_mnth
          from     analytics_team.user_wise_orders_daily
          where    total_orders > 0
          group by 1                                          ) as  b
                                                                on  a.client_id = b.client_id
                                                                and a.mnth      = b.ftd_mnth
                                                                left join
         (select   to_char(order_date, 'yyyy-mm') as mnth
                 , count(distinct case when order_date::date <> '2024-11-01' then order_date::date end) as days
          from     analytics_team.user_wise_orders_daily
          group by 1                                          ) as  c
                                                                on  a.mnth      = c.mnth
                                                                left join
          analytics_team.user_wise_brokerage_daily              as  d
                                                                on  a.client_id = d.user_id
                                                                and a.dt        = d.order_date
                                                                left join
         (select distinct user_id, case when channel in ('Paytm', 'P4B', 'Social') then 'Paytm' else channel end as channel
          from   analytics_team.user_level_channel_new_attribution ) as  f
                                                                     on  a.client_id = f.user_id
)
group by 1, 2
