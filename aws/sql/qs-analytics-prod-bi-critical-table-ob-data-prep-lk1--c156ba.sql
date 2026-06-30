-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-CRITICAL_TABLE_ob_data_prep_LK1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-CRITICAL_TABLE_ob_data_prep_LK1
-- fetched_at: 2026-06-30 04:35:53
--
CALL analytics_team.sp_refresh_lk1('AWS SCHEDULED');
