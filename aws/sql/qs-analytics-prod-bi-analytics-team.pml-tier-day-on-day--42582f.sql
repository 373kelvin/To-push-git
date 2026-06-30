-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics_team.pml_tier_day_on_day
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics_team.pml_tier_day_on_day
-- fetched_at: 2026-06-30 04:57:35
--
insert into analytics_team.pml_tier_day_on_day
(select  distinct 
        user_id::bigint             as user_id
      , left(pml_tier_name, 1)::int as tier
      , (current_date - 1)::date    as created_at
from    (

select  user_id
--diamond
      , case when isnull(final_ppc, 0)                 >= 2
             and  isnull(total_aum, 0)                 >  200000
             and  isnull(days_since_last_visit, 99999) <= 15
             and  isnull(last30d_brokerage, 0)         >  600
             and  isnull(last_30d_orders, 0)           >= 30
             and  isnull(flag_invested, 0)              = 1
            then  '1. Diamond'

-- Platinum
            when  isnull(days_since_last_visit, 99999) <= 30
             and  isnull(last_30d_orders, 0)           >= 100
             and  isnull(flag_invested, 0)              = 1
            then  '2. Platinum'

-- Gold
            when  isnull(final_ppc, 0)                       >= 2
             and  isnull(total_aum)                    >  10000
             and  isnull(days_since_last_visit, 99999) <= 30
             and  isnull(last30d_brokerage, 0)         >  100
             and  isnull(last_30d_orders, 0)           >= 2
             and  isnull(flag_invested, 0)              = 1
            then  '3. Gold'
            
-- Silver
            when  isnull(last_30d_orders, 0)           >= 1
             and  isnull(flag_invested, 0)              = 1
            then  '4. Silver'

-- Bronze
            when  isnull(days_since_last_visit, 99999) <= 90
             and  isnull(flag_invested, 0)              = 1
            then  '5. Bronze'
            
-- Rusty
            when  isnull(days_since_last_visit, 99999)  > 90 
            and   isnull(days_since_last_visit, 99999) <> '99999'
            and   isnull(flag_invested, 0)              = 1
            then '6. Rusty'
            
-- Never invested
            when  isnull(flag_invested, 0) = 0
            then  '7. IR, Never invested'
            
            else 'NA'
            end  as pml_tier_name

from   analytics_team.pml_tier_user_level_details
where  update_date::date = (current_date::date)
))
