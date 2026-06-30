-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Scyllaunload
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Scyllaunload
-- fetched_at: 2026-06-30 04:46:18
--
unload ('select trunc(event_time) as date,* from scylla.appsflyer_push_events where date=current_date-1')
to 's3://scylladbtos3/bqdata/appsflyer_push_events/'
FORMAT JSON
partition by (date) include
iam_role 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
ALLOWOVERWRITE
PARALLEL OFF
MAXFILESIZE 100 MB ;
