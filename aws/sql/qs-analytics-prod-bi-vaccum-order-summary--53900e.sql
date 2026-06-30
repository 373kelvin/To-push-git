-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-vaccum_order_summary
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-vaccum_order_summary
-- fetched_at: 2026-06-30 04:31:43
--
vacuum eq_summary.order_summary;
