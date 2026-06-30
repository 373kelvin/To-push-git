-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Demo1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Demo1
-- fetched_at: 2026-06-30 04:36:37
--
truncate analytics_team.demo1;
insert into analytics_team.demo1
(select * from analytics_team.final_category_bucket_MF limit 10);
