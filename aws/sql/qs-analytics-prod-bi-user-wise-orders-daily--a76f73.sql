-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_orders_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_orders_daily
-- fetched_at: 2026-06-30 04:30:14
--
truncate table analytics_team.user_wise_orders_daily;

insert into analytics_team.user_wise_orders_daily 
(select client_id as user_id,date(good_till_days_date) as order_date,
count(distinct(case when traded_qty>0 then exch_order_no end)) as total_orders,
count(distinct(case when segment='E' and traded_qty>0 then exch_order_no end)) as Eq_orders,
count(distinct(case when segment='D' and traded_qty>0 then exch_order_no end)) as FO_orders,
count(distinct(case when segment='E' and product in ('I','B','V') and traded_qty>0 then exch_order_no end)) as Int_orders,
count(distinct case when product_name = 'MTF' and traded_qty>0 then exch_order_no end) as MTF_orders,
date(getdate()) as updated_at
from eq_summary.order_summary
where date(order_date)>='2020-01-01' and traded_qty>0 
group by 1,2
order by 1, 2 desc)
