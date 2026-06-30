-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-MF_IR_users
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-MF_IR_users
-- fetched_at: 2026-06-30 04:50:31
--
unload(
    'select current_date as day_id, count(distinct(customer_id))
from mf_paytmmoney.user_readiness_status
where is_investment_ready = 2 group by 1'
)to 's3://pml-datain-ocl-s3/MF_IR_users/' CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' CSV HEADER PARALLEL OFF ALLOWOVERWRITE PARTITION BY (day_id)
