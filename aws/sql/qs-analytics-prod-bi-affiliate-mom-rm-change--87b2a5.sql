-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-affiliate_mom_rm_change
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-affiliate_mom_rm_change
-- fetched_at: 2026-06-30 04:48:11
--
insert into  analytics_team.affiliate_mom_rm_change
(select affiliate_code,date(created_at) as month,lower(rm_email_id) as email_id,
date(getdate()) as updated_at
from pm_affiliate.affiliate_details
where date(created_at)=date(getdate()) and rm_email_id  not like '%gmail.com%' and is_active=1 and rm_email_id not like '%niranjan%' and rm_email_id not like '%yogitha%')
