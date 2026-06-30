-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-testing_SNS001
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-testing_SNS001
-- fetched_at: 2026-06-30 04:27:39
--
truncate  analytics_team.sns_jobs
insert into  analytics_team.sns_jobs
select *, current_date from analytics_team._54 limit 10
