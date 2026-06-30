-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-verified_user_count
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-verified_user_count
-- fetched_at: 2026-06-30 04:55:40
--
unload
('select current_date as day_id, count(distinct user_id) AS verified_user from mf_paytmmoney.ir_users where
financial_product=''EQUITY'' and sub_product=''CASH'' and status=''ACTIVE'' group by 1')
to 's3://pml-datain-ocl-s3/user_id/'
CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' 
CSV HEADER PARALLEL OFF ALLOWOVERWRITE PARTITION BY (day_id)
