-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-brokerage_daily_sat_and_sun
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-brokerage_daily_sat_and_sun
-- fetched_at: 2026-06-30 04:59:30
--
truncate table analytics_team.user_wise_brokerage_daily;

insert into  analytics_team.user_wise_brokerage_daily
select b.user_id,b.equity_ucc as ucc,order_time,
sum(case when a.brokerage is not null then a.brokerage else 0 end)  as brokerage
from
(
select UCC,date(order_time) as order_time,sum(BROKERAGE) as brokerage
from dbo.vw_cls_trade group by 1,2
union all
select UCC,date(order_time) as order_time,sum(BROKERAGE) as brokerage
from dbo.vw_cls_trade_fno group by 1,2
) a
left join
(select user_id,equity_ucc from mf_paytmmoney.user_onboarding_details
group by 1,2
)b
on a.UCC=b.equity_ucc
group by 1,2,3 ;
