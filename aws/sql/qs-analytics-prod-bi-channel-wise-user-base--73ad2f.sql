-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Channel_wise_user_base
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Channel_wise_user_base
-- fetched_at: 2026-06-30 03:52:39
--
unload(
  'SELECT user_id,referred_by,channel,event_time,flag  FROM analytics_team.channel_wise_user_base'
) to 's3://pml-datain-ocl-s3/Channel_Wise_User_Base/Channel_Wise_User_Base.csv' CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' CSV HEADER PARALLEL OFF ALLOWOVERWRITE
