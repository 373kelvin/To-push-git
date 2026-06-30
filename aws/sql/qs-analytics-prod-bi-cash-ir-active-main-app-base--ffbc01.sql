-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-cash_ir_active_main_app_base
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-cash_ir_active_main_app_base
-- fetched_at: 2026-06-30 05:01:25
--
truncate table analytics_team.cash_ir_active_main_app_base;
insert into analytics_team.cash_ir_active_main_app_base

with cte_ir as (
select distinct user_id
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product       = 'CASH'
and    status            = 'ACTIVE'
and    readiness_date is not null
)

select a.user_id, b.enc_first_name, b.enc_last_name, current_date as updated_at
from   (
select distinct user_id
from   (
select user_id
from   pf_analytics.user_activity_track
where  created_at::date >= (current_date - 90)
and    JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') in ('android', 'ios')
and    user_id in (select user_id from cte_ir)
union all
select user_id
from   mf_communication.communication_user_device_mapping
where  active = 1
and    user_id in (select user_id from cte_ir)
)) as a
   left join
(select distinct user_id, enc_first_name, enc_last_name
 from   mf_kyc.kyc_user_details) as b
 on a.user_id = b.user_id;
