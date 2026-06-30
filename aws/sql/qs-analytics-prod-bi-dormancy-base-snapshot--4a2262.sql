-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-dormancy_base_snapshot
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-dormancy_base_snapshot
-- fetched_at: 2026-06-30 05:02:53
--
truncate table analytics_team.dormancy_base_snapshot;

insert into analytics_team.dormancy_base_snapshot
select current_date as base_dt, count(distinct user_id) as cnt
from   (
select user_id, status 
from  ( select  user_id, status, row_number() over(partition by user_id order by updated_at desc) as rnk 
        from   (select user_id, status, updated_at
                from   mf_paytmmoney.ir_users
                where  financial_product = 'EQUITY'
                and    sub_product = 'CASH'
               )
      )
where    rnk = 1
) as base
where    lower(status) like '%dormant_revoked%';
