-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-User_Wise_Onboarding
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-User_Wise_Onboarding
-- fetched_at: 2026-06-30 04:47:14
--
unload(
  'select user_id,login_date,opt_in_date,ir_initiation_date,all_docs_submitted,all_docs_verfied,ir_ready,
esign_date,funds_add_date,first_trade_date,source
from analytics_team.user_wise_onboarding'
) to 's3://pml-datain-ocl-s3/User_Wise_Onboarding/User_Wise_Onboarding.csv' CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' CSV HEADER PARALLEL OFF ALLOWOVERWRITE
