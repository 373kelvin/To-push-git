-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-in_funnel_main_app_base
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-in_funnel_main_app_base
-- fetched_at: 2026-06-30 04:14:27
--
truncate table analytics_team.in_funnel_main_app_base;
insert into analytics_team.in_funnel_main_app_base

select  aa.user_id, b.enc_first_name, b.enc_last_name, current_date as updated_at

from    (
select    a.user_id
from    ( select distinct user_id
          from   mf_paytmmoney.user_profiles
          where  created_at::date >= (current_date - 90)
          and    JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') in ('android', 'ios')
        ) as a
          left join
        ( select distinct user_id
          from   mf_paytmmoney.ir_users
          where  financial_product = 'EQUITY'
          and    sub_product       = 'CASH'
          and    status            = 'ACTIVE'
          and    readiness_date is not null
        ) as b
          on a.user_id = b.user_id
where   b.user_id is null
 ) as aa
   left join
( select distinct user_id, enc_first_name, enc_last_name
  from   mf_kyc.kyc_user_details ) as b
  on aa.user_id = b.user_id;
