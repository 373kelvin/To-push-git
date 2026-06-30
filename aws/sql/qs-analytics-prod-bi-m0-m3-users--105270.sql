-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-m0_m3_users
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-m0_m3_users
-- fetched_at: 2026-06-30 04:15:25
--
-- create table analytics_team.m0_m3_users as 

truncate table analytics_team.m0_m3_users;

insert into analytics_team.m0_m3_users


select  distinct a.user_id,
        c.enc_first_name,
        c.enc_last_name
from 
(select distinct user_id::varchar
from 
(select distinct user_id::varchar from
(select client_id as user_id,
        min(good_till_days_date) as ftd,
        count(distinct case when date(good_till_days_date)>=getdate()-30 then exch_order_no end) as orders
from eq_summary.order_summary
where traded_qty > 0 
-- and status='Traded' 
and exch_order_no!='0'
group by 1
having ftd>=to_char(dateadd(month,-6, getdate()),'yyyy-mm-01') and orders<=10))
--------sample user_id------------------------------
union all
(select '1145819782' as user_id)
union all
(select '6665343' as user_id)
union all
(select '1297316242' as user_id)
UNION ALL
(select '8729422' as user_id)
union all
(select '300198917' as user_id)
union all
(select '306620596' as user_id)
union all
(select '239810848' as user_id)
union all
(select '572606860' as user_id)
) as a
LEFT JOIN
(select user_id,
        enc_first_name,
        enc_last_name
from mf_kyc.kyc_user_details) as c
on a.user_id=c.user_id
