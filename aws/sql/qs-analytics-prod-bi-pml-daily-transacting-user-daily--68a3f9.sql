-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-PML_Daily_Transacting_User_Daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-PML_Daily_Transacting_User_Daily
-- fetched_at: 2026-06-30 04:45:09
--
unload ($$select transaction_date,user_Id from
(select user_id, transaction_date from
(select user_id, transaction_date from
((select cast(user_id as integer) as user_id,date(transaction_date) as transaction_date
from
nps_transaction.nps_master_transaction a
where transaction_status in ('UPLOADED','SUCCESS','AMOUNTCREDITED')
and date(transaction_date)>='2021-04-01'
group by user_id,date(transaction_date)
)
union
(select cast(pm_user_id as integer)as user_id, date(transaction_date) as mf_transaction_date
from mf_transaction.mf_transaction
where date(transaction_date) >= '2021-04-01' and pm_transaction_status in ('UPLOADED','SUCCESS','AMOUNTCREDITED')
group by user_id,mf_transaction_date)
union
(select cast (client_id as integer) as user_id, date (good_till_days_date) as equity_trade_date
from eq_summary.ORDER_SUMMARY where traded_qty>0 and date(good_till_days_date)>='2021-04-01'
group by user_id, equity_trade_date)))a
group by user_id, transaction_date)a
group by transaction_date, user_id
order by transaction_date desc,user_id$$) to 's3://pml-datain-ocl-s3/PML_Users' CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' CSV HEADER allowoverwrite parallel off PARTITION BY (transaction_date);;
