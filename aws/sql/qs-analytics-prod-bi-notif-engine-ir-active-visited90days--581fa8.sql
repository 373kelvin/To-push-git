-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-notif_engine_ir_active_visited90days
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-notif_engine_ir_active_visited90days
-- fetched_at: 2026-06-30 04:20:53
--
truncate table analytics_team.notification_engine_ir_active_visited90days; 

insert into analytics_team.notification_engine_ir_active_visited90days(
with cte_ir as 
(
select distinct user_id
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product       = 'CASH'
and    status            = 'ACTIVE'
and    readiness_date is not null
),

main_app_users as
(
select user_id
from   pf_analytics.user_activity_track
where  created_at::date >= (current_date - 90)
and    JSON_EXTRACT_PATH_TEXT(enc_x_user_agent, 'platform') in ('android', 'ios')
and    user_id in (select user_id from cte_ir)
union
select user_id
from   mf_communication.communication_user_device_mapping
where  active = 1
and    user_id in (select user_id from cte_ir)
),

visited_base as 
(select user_id, max(date(created_at)) as lvd from pf_analytics.user_activity_track group by 1
having date(lvd)>date(getdate()-90))


(select a.user_id from cte_ir a 
join main_app_users b on a.user_id=b.user_id
join visited_base c on a.user_id=c.user_id))
