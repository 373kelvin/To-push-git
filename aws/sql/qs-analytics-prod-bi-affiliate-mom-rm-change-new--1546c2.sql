-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-affiliate_mom_rm_change_new
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-affiliate_mom_rm_change_new
-- fetched_at: 2026-06-30 04:46:43
--
insert into  analytics_team.affiliate_mom_rm_change_new
(select a.affiliate_code,month,rm_email_id as current_rm,tl_name as current_tl,rm_email_id as onboarded_rm,
tl_name as onb_tl,service_date,onboarded_date,
date(getdate()) as updated_at
from  

(select affiliate_code,date(created_at) as month,lower(rm_email_id) as rm_email_id,
date(created_at) as onboarded_date from pm_affiliate.affiliate_details

where date(created_at)=date(getdate()) and rm_email_id  not like '%gmail.com%' 
and is_active=1 and rm_email_id not like '%niranjan%' and rm_email_id not like '%yogitha%') a
left join
(select email_id, tl_name from analytics_team.rm_tl_details
where to_char(date(month),'yyyy-mm')=to_char(date(getdate()),'yyyy-mm')) b
on a.rm_email_id=b.email_id
left join
(select distinct affiliate_code,min(date(month)) as service_date from analytics_team.affiliate_mom_rm_change
where lower(email_id) in(select lower(email_id) from analytics_team.rm_tl_details 
where to_char(date(month),'yyyy-mm')=to_char(date(getdate()),'yyyy-mm') and tl_name
in('Sourav Sen','Mohd Danish Matiuddin Shaikh') and email_id not like '%neel%' and email_id not like '%@gmail.com%')
group by 1
) c
on a.affiliate_code=c.affiliate_code)
