-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_activity_summary
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_activity_summary
-- fetched_at: 2026-06-30 04:27:45
--
drop table analytics_team.user_activity_summary;
select * into analytics_team.user_activity_summary from(
with
ftd_cte as(
(select client_id::varchar as user_id,
case when segment = 'D' then 'F&O'
     when segment = 'E' and product != 'F' then 'EQ'
     when segment = 'E' and product = 'F' then 'MTF'
end as seg,
date(min(good_till_days_date)) as first_trade_date,
date(max(good_till_days_date)) as last_trade_date,
count(distinct(date(good_till_days_date))) as active_days,
count(distinct exch_order_no) as lifetime_orders
from eq_summary.order_summary os
where traded_qty > 0
group by 1,2)

union all

(select customer_id::varchar as user_id, 'IPO' as seg,
date(min(created_at)) as first_trade_date,
date(max(created_at)) as last_trade_date,
count(distinct(date(created_at))) as active_days,
count(distinct application_id) as lifetime_orders
from ipo_data.ipo_application
where application_status = 'ALLOTMENT_SUCCESSFUL'
group by 1,2)

union all

(select pm_user_id::varchar as user_id, 'MF' as seg,
date(min(trade_date)) as first_trade_date,
date(max(trade_date)) as last_trade_date,
count(distinct(date(trade_date))) as active_days,
count(distinct pm_transaction_id) as lifetime_orders
from mf_transaction.mf_transaction
where pm_transaction_status = 'SUCCESS' and pm_payment_status = 'PAYMENTDONE'
group by 1,2)),

bkg_cte as(
select user_id::varchar, 'F&O' as seg, sum(fno_brokerage) as lifetime_brokerage
from analytics_team.user_wise_brokerage_daily_v2
group by 1

union all

select user_id::varchar, 'EQ' as seg, sum(eq_brokerage) as lifetime_brokerage
from analytics_team.user_wise_brokerage_daily_v2
group by 1

union all

select user_id::varchar, 'MTF' as seg, sum(mtf_brokerage + mtf_interest) as lifetime_brokerage
from analytics_team.user_wise_brokerage_daily_v2
group by 1

union all
select customer_id::varchar as user_id, 'IPO' as seg, count(distinct application_id) * 30.00 as lifetime_brokerage
from ipo_data.ipo_application
group by 1),

app_visited_cte as(
select user_id::varchar, date(max(created_at)) as last_app_visited_date
from pf_analytics.user_activity_track
group by 1),

plan_id_cte as
(select customer_id::varchar as user_id, class_profile_code as plan_id from
(select customer_id, plan_id,
row_number() over(partition by customer_id order by plan_created_date desc, plan_end_date desc, plan_start_date desc) as rn
from subscription.customer_plan
where plan_id in (select id from subscription.subscription_plan where product_type in ('ALL', 'EQ'))) a
left join
subscription.subscription_plan sp on a.plan_id = sp.id
where rn = 1)

select a.*, lifetime_brokerage, last_app_visited_date, plan_id
from ftd_cte a
left join bkg_cte b on a.user_id = b.user_id and a.seg = b.seg
left join app_visited_cte c on a.user_id = c.user_id
left join plan_id_cte d on a.user_id = d.user_id)
