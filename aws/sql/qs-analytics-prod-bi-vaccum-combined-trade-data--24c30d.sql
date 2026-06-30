-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-vaccum_combined_trade_data
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-vaccum_combined_trade_data
-- fetched_at: 2026-06-30 04:31:36
--
VACUUM DELETE ONLY dbo.tbl_combined_trade_data_fno;
