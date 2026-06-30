-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Finance_Retention_Query2_Cohort-Step-1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Finance_Retention_Query2_Cohort-Step-1
-- fetched_at: 2026-06-30 04:38:01
--
truncate table analytics_team.finance_retention_cohorts_info_temp_dhanesh;

insert into analytics_team.finance_retention_cohorts_info_temp_dhanesh
select *
from   analytics_team.finance_retention_cohorts_info;

truncate table analytics_team.finance_retention_cohorts_info;
