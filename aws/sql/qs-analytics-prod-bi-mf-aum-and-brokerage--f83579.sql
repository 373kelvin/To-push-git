-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_aum_and_brokerage
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_aum_and_brokerage
-- fetched_at: 2026-06-30 04:15:58
--
select a.user_id,brokerage,mf_aum,city,country,state,street1 as address,current_month_FO_orders
from
(Select client_id id, count(distinct case when segment='D'  then exch_order_no else 0 end) as current_month_FO_orders, count(distinct exch_order_no) as current_month_orders
from eq_summary.ORDER_SUMMARY  where traded_qty>0  and  segment='D'  and status = 'Traded' and good_till_days_date >= '2023-10-01'
group by 1 )  ff
left join
(select distinct user_id from analytics_team.user_wise_onboarding where first_trade_date is not null ) a on a.user_id=ff.id
LEFT JOIN (select user_id,sum(aum) as mf_aum from etl_jobs.portfolio_schemeview_timeseries_usrid_log_date where logging_date ='2023-08-01' group by user_id) as fi on a.user_id=fi.user_id
left join (select * from (select user_id,city,country,state,street1, ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY updated_at DESC) AS  rnk from mf_kyc.kyc_addresses ) a where rnk =1) as add on add.user_id = a.user_id
join
(select  user_id,sum(brokerage) as brokerage from analytics_team.user_wise_brokerage_daily
where to_char(order_date,'mm-yyyy') = to_char(getdate(),'mm-yyyy')
group by 1) br on br.user_id = a.user_id
group by 1,2,3,4,5,6,7,8;
