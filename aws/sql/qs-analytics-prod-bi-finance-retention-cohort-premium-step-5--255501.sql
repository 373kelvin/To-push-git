-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-finance_retention_cohort-Premium-Step-5
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-finance_retention_cohort-Premium-Step-5
-- fetched_at: 2026-06-30 04:13:42
--
insert into analytics_team.finance_retention_cohorts_info

select     'Premium' as eq_fo_flag
         , isnull(f.channel, 'Organic') as channel
         , a.trade_mnth
         , b.ftd_mnth
         , count(distinct a.client_id) as users
         , sum(orders) as orders
         , sum(total_brokerage) as brokerage

from     ( select   client_id
                  , to_char(good_till_date::date, 'yyyy-mm') as trade_mnth
                  , count(distinct exch_order_no) as orders
           from     eq_summary.trade_summary
           where    client_id in (select  user_id
                                  from    analytics_team.final_category_bucket
                                  where   bucket = 'A')
           group by 1, 2                                                    ) as  a
                                                                              left join
         ( select distinct user_id, case when channel in ('Paytm', 'P4B', 'Social') then 'Paytm' else channel end as channel
           from   analytics_team.user_level_channel_new_attribution         ) as  f
                                                                              on  a.client_id = f.user_id
                                                                              left join
         ( select   cast(user_id as varchar) as client_id
                  , min(date(order_date)   ) as ftd
                  , to_char(ftd, 'yyyy-mm' ) as ftd_mnth
           from     analytics_team.user_wise_orders_daily
           where    total_orders > 0
           group by 1                                                       ) as  b
                                                                              on  a.client_id = b.client_id
                                                                              left join
         ( select   cast(user_id as varchar) as user_id
                  , to_char(date(order_date), 'yyyy-mm') as month
                  , sum(brokerage) as total_brokerage
           from     analytics_team.user_wise_brokerage_daily
           group by 1, 2                                                    ) as  c
                                                                              on  a.client_id  = c.user_id
                                                                              and a.trade_mnth = c.month

group by   1, 2, 3, 4
