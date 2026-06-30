-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-refresh_finance_cohorts_info_devansh
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-refresh_finance_cohorts_info_devansh
-- fetched_at: 2026-06-30 04:24:18
--
truncate table analytics_team.finance_cohorts_info;
insert into analytics_team.finance_cohorts_info(
select * from analytics_team.finance_cohorts_info_v2);

truncate table analytics_team.finance_retention_cohorts_info;
insert into analytics_team.finance_retention_cohorts_info(
select * from analytics_team.finance_retention_cohorts_info_v2);
