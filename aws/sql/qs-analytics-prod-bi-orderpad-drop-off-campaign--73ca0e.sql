-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-orderpad-drop-off-campaign
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-orderpad-drop-off-campaign
-- fetched_at: 2026-06-30 04:22:42
--
truncate table analytics_team.order_placed_today;

insert  into analytics_team.order_placed_today  
(select a.user_id, (case when b.user_id is not null then 1 else 0 end) as order_placed_check from 
(select distinct user_id from analytics_team.user_trade_dates where date(first_trade_date)  is not null) a
left join
(select distinct client_id as user_id 
from   (

select   distinct eq_client_id as client_id
from     eq_mo_oms.eq_orders
where      eq_good_till_date::date = current_date::date
and  client_id in (select distinct user_id from analytics_team.user_trade_dates where date(first_trade_date)  is not null)

union all

select   distinct drv_client_id as client_id
from     eq_mo_oms.drv_orders
where      drv_good_till_date::date = current_date::date
and  client_id in (select distinct user_id from analytics_team.user_trade_dates where date(first_trade_date)  is not null)

)
) b
on a.user_id=b.user_id)
