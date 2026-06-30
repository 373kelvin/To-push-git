-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_wise_brokerage_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_wise_brokerage_daily
-- fetched_at: 2026-06-30 04:29:16
--
truncate table analytics_team.user_wise_brokerage_daily;

insert into analytics_team.user_wise_brokerage_daily 

with cte_brokerage as (
select cast(user_id as bigint) as user_id, ucc, dt as order_date, sum(total_brokerage) as brokerage, sum(fno_brokerage) as fno_brokerage,
sum(eq_brokerage) as eq_brokerage
from    
(select dt, ucc
      , sum(brokerage) as total_brokerage
      , sum(case when flag = 'fno' then brokerage end) as fno_brokerage
      , sum(case when flag = 'eq'  then brokerage end) as eq_brokerage
 from   (
          select   date(trade_time) as dt, ucc, sum(BROKERAGE) as brokerage, 'fno' as flag
          from     dbo.vw_cls_trade_fno
          group by 1, 2
          union all
          select   date(trade_time) as dt, ucc, sum(BROKERAGE) as brokerage, 'eq' as flag
          from     dbo.vw_cls_trade
          group by 1, 2
        ) as base
 group by 1, 2
 ) as a
   left join
(select user_id, equity_ucc from  mf_paytmmoney.user_onboarding_details) as b 
                                                                         on a.ucc = b.equity_ucc
group by 1,2,3
)

select * from cte_brokerage
