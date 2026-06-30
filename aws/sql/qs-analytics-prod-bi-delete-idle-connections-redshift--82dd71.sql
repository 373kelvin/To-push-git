-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Delete_idle_connections_redshift
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Delete_idle_connections_redshift
-- fetched_at: 2026-06-30 04:37:56
--
CALL dba_admin.sp_delete_idle_connections_redshift_latest(900);
