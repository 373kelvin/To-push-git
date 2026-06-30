-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_dpc_charges_history
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_dpc_charges_history
-- fetched_at: 2026-06-30 04:28:11
--
insert into analytics_team.user_dpc_charges_history(
select party_code, dpc_date, dpc_charges
from dbo.staging_accrual_charges
where dpc_date = current_date - interval '1 day')
