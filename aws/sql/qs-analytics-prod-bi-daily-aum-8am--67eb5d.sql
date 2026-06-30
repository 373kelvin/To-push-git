-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-Daily_AUM_8AM
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-Daily_AUM_8AM
-- fetched_at: 2026-06-30 04:37:27
--
insert into analytics_team.daily_aum 
(select date(getdate()) as created_at,user_id,sum(current_value) as current_value, sum(investment) as investment from 
(select  user_id,oms_isin_code, b.bc_isin_code,qty,bc_group_series_indicator,sm_series,bc_close,qty*bc_close as current_value,qty*cost_price as investment,
current_value-investment as pnl
from 
(select distinct client_id::varchar as user_id, isin_code as oms_isin_code,qty,cost_price from eq_oms.rms_client_security_limit) a
left join
(select bc_isin_code,bc_close,bc_group_series_indicator from dbo.eq_bhav_copy) b
on a.oms_isin_code=b.bc_isin_code
join
(select sm_isin_code,sm_series from eq_oms.security_master where 
SM_STATUS='A' and SM_EXCHANGE='NSE') c
on b.bc_isin_code=c.sm_isin_code and bc_group_series_indicator=sm_series)
group by 1,2)
