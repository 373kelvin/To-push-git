-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-cash_ir_active_base-cleanup
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-cash_ir_active_base-cleanup
-- fetched_at: 2026-06-30 05:00:56
--
truncate table analytics_team.cash_ir_active_base;

insert into analytics_team.cash_ir_active_base
select distinct user_id
from   mf_paytmmoney.ir_users
where  financial_product = 'EQUITY'
and    sub_product       = 'CASH'
and    status            = 'ACTIVE'
and    readiness_date is not null;
