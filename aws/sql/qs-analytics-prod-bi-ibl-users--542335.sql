-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-ibl_users
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-ibl_users
-- fetched_at: 2026-06-30 04:14:21
--
truncate table ibl_db.ibl_users;
insert into
  ibl_db.ibl_users
select
  cast(a.user_id as bigint) as user_id,equity_ucc as ucc
from
  mf_paytmmoney.user_onboarding_journey a
  left join mf_paytmmoney.user_onboarding_details b on b.user_id = a.user_id
where
  onboarding_step = 'PRODUCT_OPTED_IN'
  AND
  remarks like '%ibl%';
