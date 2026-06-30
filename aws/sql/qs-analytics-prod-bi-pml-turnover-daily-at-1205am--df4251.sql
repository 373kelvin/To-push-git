-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-PML_Turnover_Daily_at_1205AM
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-PML_Turnover_Daily_at_1205AM
-- fetched_at: 2026-06-30 04:45:37
--
unload ($$select * from
((select date1 as day_id, aum as value, product from
(select to_char(logging_date,'YYYY-MM-DD') as date1,sum( aum ) as aum,'MF_AUM' as Product
from etl_jobs.portfolio_schemeview_timeseries_usrid_log_date
where user_id not like '-%'
group by date1,Product
order by date1 desc)
where date1 = current_date-2
limit 1)
union
(select * from
(select to_char(good_till_date,'YYYY-MM-DD') as good_till_date,
sum(trade_value) as Total_Value, 'Equity_Traded_Volume' as Product
from eq_summary.TRADE_SUMMARY
group by to_char(good_till_date,'YYYY-MM-DD')
order by good_till_date desc)
where good_till_date = current_date-2
limit 1))$$) to 's3://pml-datain-ocl-s3/PML_Turnover' CREDENTIALS 'aws_access_key_id=REDACTED;aws_secret_access_key=REDACTED' CSV HEADER allowoverwrite parallel off PARTITION BY (day_id);;
