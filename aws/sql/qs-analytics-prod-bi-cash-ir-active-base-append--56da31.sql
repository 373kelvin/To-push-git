-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-cash_ir_active_base-append
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-cash_ir_active_base-append
-- fetched_at: 2026-06-30 05:00:27
--
insert into analytics_team.cash_ir_active_base
select distinct user_id
from   mf_paytmmoney.ir_users
where  user_id not in (select user_id from analytics_team.cash_ir_active_base)
and    readiness_date is not null
and    financial_product = 'EQUITY'
and    sub_product       = 'CASH'
and    status            = 'ACTIVE'
