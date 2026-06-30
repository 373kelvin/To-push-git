-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics_team.portfolio_team_pm_base
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics_team.portfolio_team_pm_base
-- fetched_at: 2026-06-30 04:58:33
--
truncate table analytics_team.portfolio_team_pm_base;

insert into analytics_team.portfolio_team_pm_base

with base_data as (
    select client_id, good_till_days_date, traded_qty
    from eq_summary.order_summary
    where traded_qty > 0
),

classified_clients as (
select   client_id
       , 'M0' as user_type
from     base_data
group by 1
having   min(date(good_till_days_date)) >= date(to_char(add_months(date(getdate()),  -1), 'yyyy-mm-01'))
and      min(date(good_till_days_date)) <= date(to_char(add_months(date(getdate()),   0), 'yyyy-mm-01'))-1

union all

select  client_id as user_id
      , case  when to_char(ftd, 'yyyy-mm')  = to_char(add_months(date(getdate()) ,  -2), 'yyyy-mm') 
                or to_char(ftd, 'yyyy-mm')  = to_char(add_months(date(getdate()) ,  -3), 'yyyy-mm') then 'M1_M2'
              when to_char(ltd, 'yyyy-mm')  = to_char(add_months(date(getdate()) ,  -2), 'yyyy-mm') then 'Repeat'
              when to_char(ltd, 'yyyy-mm') <= to_char(add_months(date(getdate()) ,  -3), 'yyyy-mm') 
               and to_char(ltd, 'yyyy-mm') >= to_char(add_months(date(getdate()) , -13), 'yyyy-mm') then 'Business_React'
              when to_char(ltd, 'yyyy-mm') <  to_char(add_months(date(getdate()) , -13), 'yyyy-mm') then 'Dormant'
              end as user_type
from   ( select   client_id::varchar as client_id
                , min(date(good_till_days_date)) as ftd
                , max(date(good_till_days_date)) as ltd
         from     base_data
         where    date(good_till_days_date) < date(to_char(add_months(date(getdate()),  -1), 'yyyy-mm-01'))
         group by 1 )
)
select *,
       current_date as updated_at 
from classified_clients;
